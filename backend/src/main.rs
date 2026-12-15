use std::{env, net::SocketAddr, sync::Arc};

use argon2::{
    password_hash::{rand_core::OsRng, PasswordHash, PasswordHasher, PasswordVerifier, SaltString},
    Argon2,
};
use axum::{
    extract::State,
    http::{header, HeaderMap, StatusCode},
    response::{IntoResponse, Response},
    routing::{get, post},
    Json, Router,
};
use chrono::{Duration as ChronoDuration, Utc};
use jsonwebtoken::{decode, encode, DecodingKey, EncodingKey, Header, Validation};
use libsql::{Builder, Connection, Database};
use serde::{Deserialize, Serialize};
use serde_json::json;
use tower_http::{
    cors::{Any, CorsLayer},
    trace::TraceLayer,
};

mod master_data;
mod dashboard;
mod migrations;
mod monitoring;
mod notifications;
mod reports;
mod production;
#[cfg(test)]
mod production_tests;
#[cfg(test)]
mod reports_tests;
pub(crate) use master_data::routes as master_data_routes;

#[derive(Clone)]
pub(crate) struct AppState {
    pub(crate) db: Arc<Database>,
    pub(crate) jwt_secret: Arc<String>,
    pub(crate) token_minutes: i64,
}
#[derive(Serialize, Deserialize)]
pub(crate) struct Claims {
    sub: String,
    username: String,
    exp: usize,
}
#[derive(Deserialize)]
struct Credentials {
    username: String,
    password: String,
}
#[derive(Deserialize)]
struct PasswordChange {
    current_password: String,
    new_password: String,
}
#[derive(Serialize)]
pub(crate) struct User {
    id: String,
    username: String,
    display_name: String,
    role: String,
}
pub(crate) struct ApiError(pub(crate) StatusCode, pub(crate) &'static str);
impl IntoResponse for ApiError {
    fn into_response(self) -> Response {
        (self.0, Json(json!({"error": self.1}))).into_response()
    }
}
pub(crate) type ApiResult<T> = Result<T, ApiError>;

fn main() -> anyhow_free::Result<()> {
    std::thread::Builder::new()
        .stack_size(8 * 1024 * 1024)
        .spawn(|| {
            tokio::runtime::Builder::new_multi_thread()
                .worker_threads(2)
                .thread_stack_size(8 * 1024 * 1024)
                .enable_all()
                .build()?
                .block_on(run())
        })?
        .join()
        .map_err(|_| "Server thread failed")?
}

async fn run() -> anyhow_free::Result<()> {
    dotenvy::dotenv().ok();
    let url = required("DATABASE_URL")?;
    let token = required("DATABASE_TOKEN")?;
    let jwt_secret = required("JWT_SECRET")?;
    if jwt_secret.len() < 32 {
        return Err(std::io::Error::new(
            std::io::ErrorKind::InvalidInput,
            "JWT_SECRET must be at least 32 characters",
        )
        .into());
    }
    let token_minutes = env::var("ACCESS_TOKEN_MINUTES")
        .unwrap_or_else(|_| "120".into())
        .trim()
        .parse::<i64>()?;
    let db = Arc::new(Builder::new_remote(url, token).build().await?);
    let conn = db.connect()?;
    conn.execute("CREATE TABLE IF NOT EXISTS keikaicraft_users (id TEXT PRIMARY KEY, username TEXT NOT NULL UNIQUE, password_hash TEXT NOT NULL, display_name TEXT NOT NULL, role TEXT NOT NULL DEFAULT 'Pemilik')", ()).await?;
    master_data::migrate(&conn).await?;
    production::migrate(&conn).await?;
    migrations::migrate(&conn).await?;
    let state = AppState {
        db,
        jwt_secret: Arc::new(jwt_secret),
        token_minutes,
    };
    let origins = env::var("CORS_ORIGINS")
        .unwrap_or_default()
        .split(',')
        .map(str::trim)
        .filter(|s| !s.is_empty() && *s != "*")
        .filter_map(|s| s.parse().ok())
        .collect::<Vec<_>>();
    let cors = if origins.is_empty() {
        CorsLayer::new().allow_origin(Any)
    } else {
        CorsLayer::new().allow_origin(origins)
    };
    let app = Router::new()
        .route("/health", get(|| async { Json(json!({"status":"ok"})) }))
        .route("/api/auth/login", post(login))
        .route("/api/auth/me", get(me))
        .route("/api/auth/change-password", post(change_password))
        .route("/api/auth/logout", post(logout))
        .merge(master_data_routes())
        .merge(dashboard::routes())
        .merge(monitoring::routes())
        .merge(notifications::routes())
        .merge(reports::routes())
        .merge(production::routes())
        .layer(cors.allow_methods(Any).allow_headers(Any))
        .layer(TraceLayer::new_for_http())
        .with_state(state);
    let addr: SocketAddr = env::var("HOST")
        .unwrap_or_else(|_| "0.0.0.0:3000".into())
        .parse()?;
    let listener = tokio::net::TcpListener::bind(addr).await?;
    axum::serve(listener, app).await?;
    Ok(())
}

fn required(key: &str) -> Result<String, Box<dyn std::error::Error + Send + Sync>> {
    Ok(env::var(key)?.trim().to_string())
}
pub(crate) fn db_error() -> ApiError {
    ApiError(
        StatusCode::INTERNAL_SERVER_ERROR,
        "Terjadi kesalahan server.",
    )
}

/// Nilai sel apa adanya, aman untuk kolom NULL/REAL/INTEGER.
///
/// `Row::get::<T>` di libsql memicu panic untuk tipe yang tidak cocok
/// (mis. `get::<i64>` pada hasil SUM bertipe REAL), jadi pembacaan endpoint
/// memakai helper ini.
pub(crate) fn cell(row: &libsql::Row, index: i32) -> serde_json::Value {
    match row.get_value(index) {
        Ok(libsql::Value::Integer(n)) => serde_json::json!(n),
        Ok(libsql::Value::Real(n)) => serde_json::json!(n),
        Ok(libsql::Value::Text(t)) => serde_json::json!(t),
        _ => serde_json::Value::Null,
    }
}

pub(crate) fn number_at(row: &libsql::Row, index: i32) -> f64 {
    match row.get_value(index) {
        Ok(libsql::Value::Integer(n)) => n as f64,
        Ok(libsql::Value::Real(n)) => n,
        _ => 0.0,
    }
}

pub(crate) fn int_at(row: &libsql::Row, index: i32) -> i64 {
    number_at(row, index).round() as i64
}

pub(crate) fn text_at(row: &libsql::Row, index: i32) -> String {
    match row.get_value(index) {
        Ok(libsql::Value::Text(t)) => t,
        Ok(libsql::Value::Integer(n)) => n.to_string(),
        Ok(libsql::Value::Real(n)) => n.to_string(),
        _ => String::new(),
    }
}

pub(crate) fn optional_text_at(row: &libsql::Row, index: i32) -> Option<String> {
    match row.get_value(index) {
        Ok(libsql::Value::Text(t)) => Some(t),
        Ok(libsql::Value::Integer(n)) => Some(n.to_string()),
        Ok(libsql::Value::Real(n)) => Some(n.to_string()),
        _ => None,
    }
}
fn unauthorized() -> ApiError {
    ApiError(
        StatusCode::UNAUTHORIZED,
        "Sesi tidak valid. Silakan masuk kembali.",
    )
}
fn invalid_credentials() -> ApiError {
    ApiError(
        StatusCode::UNAUTHORIZED,
        "Username atau password salah. Silakan coba lagi.",
    )
}
pub(crate) async fn connection(state: &AppState) -> ApiResult<Connection> {
    state.db.connect().map_err(|_| db_error())
}
fn issue_token(state: &AppState, id: &str, username: &str) -> ApiResult<String> {
    let exp = (Utc::now() + ChronoDuration::minutes(state.token_minutes)).timestamp() as usize;
    encode(
        &Header::default(),
        &Claims {
            sub: id.into(),
            username: username.into(),
            exp,
        },
        &EncodingKey::from_secret(state.jwt_secret.as_bytes()),
    )
    .map_err(|_| db_error())
}
fn bearer(state: &AppState, headers: &HeaderMap) -> ApiResult<Claims> {
    let token = headers
        .get(header::AUTHORIZATION)
        .and_then(|v| v.to_str().ok())
        .and_then(|v| v.strip_prefix("Bearer "))
        .ok_or_else(unauthorized)?;
    decode::<Claims>(
        token,
        &DecodingKey::from_secret(state.jwt_secret.as_bytes()),
        &Validation::default(),
    )
    .map(|v| v.claims)
    .map_err(|_| unauthorized())
}
async fn login(
    State(state): State<AppState>,
    Json(input): Json<Credentials>,
) -> ApiResult<Json<serde_json::Value>> {
    let conn = connection(&state).await?;
    let mut rows = conn.query("SELECT id, username, password_hash, display_name, role FROM keikaicraft_users WHERE username = ?1", [input.username.trim()]).await.map_err(|_| db_error())?;
    let row = rows
        .next()
        .await
        .map_err(|_| db_error())?
        .ok_or_else(invalid_credentials)?;
    let user = User {
        id: row.get(0).map_err(|_| db_error())?,
        username: row.get(1).map_err(|_| db_error())?,
        display_name: row.get(3).map_err(|_| db_error())?,
        role: row.get(4).map_err(|_| db_error())?,
    };
    let hash: String = row.get(2).map_err(|_| db_error())?;
    let parsed = PasswordHash::new(&hash).map_err(|_| db_error())?;
    if Argon2::default()
        .verify_password(input.password.as_bytes(), &parsed)
        .is_err()
    {
        return Err(invalid_credentials());
    }
    let token = issue_token(&state, &user.id, &user.username)?;
    Ok(Json(
        json!({"access_token":token,"token_type":"Bearer","expires_in":state.token_minutes * 60,"user":user}),
    ))
}
pub(crate) async fn authorized_user(
    state: &AppState,
    headers: &HeaderMap,
) -> ApiResult<(Claims, User, String)> {
    let claims = bearer(state, headers)?;
    let conn = connection(state).await?;
    let mut rows = conn.query("SELECT id, username, password_hash, display_name, role FROM keikaicraft_users WHERE id = ?1", [claims.sub.as_str()]).await.map_err(|_| db_error())?;
    let row = rows
        .next()
        .await
        .map_err(|_| db_error())?
        .ok_or_else(unauthorized)?;
    let user = User {
        id: row.get(0).map_err(|_| db_error())?,
        username: row.get(1).map_err(|_| db_error())?,
        display_name: row.get(3).map_err(|_| db_error())?,
        role: row.get(4).map_err(|_| db_error())?,
    };
    let hash: String = row.get(2).map_err(|_| db_error())?;
    Ok((claims, user, hash))
}
async fn me(State(state): State<AppState>, headers: HeaderMap) -> ApiResult<Json<User>> {
    Ok(Json(authorized_user(&state, &headers).await?.1))
}
async fn change_password(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(input): Json<PasswordChange>,
) -> ApiResult<Json<serde_json::Value>> {
    if input.new_password.len() < 8 {
        return Err(ApiError(
            StatusCode::BAD_REQUEST,
            "Password baru minimal 8 karakter.",
        ));
    }
    let (claims, user, hash) = authorized_user(&state, &headers).await?;
    let parsed = PasswordHash::new(&hash).map_err(|_| db_error())?;
    if Argon2::default()
        .verify_password(input.current_password.as_bytes(), &parsed)
        .is_err()
    {
        return Err(ApiError(
            StatusCode::BAD_REQUEST,
            "Password lama tidak sesuai.",
        ));
    }
    let salt = SaltString::generate(&mut OsRng);
    let updated = Argon2::default()
        .hash_password(input.new_password.as_bytes(), &salt)
        .map_err(|_| db_error())?
        .to_string();
    let conn = connection(&state).await?;
    conn.execute(
        "UPDATE keikaicraft_users SET password_hash = ?1 WHERE id = ?2",
        (updated.as_str(), claims.sub.as_str()),
    )
    .await
    .map_err(|_| db_error())?;
    let token = issue_token(&state, &user.id, &user.username)?;
    Ok(Json(
        json!({"access_token":token,"token_type":"Bearer","expires_in":state.token_minutes * 60,"user":user}),
    ))
}
async fn logout() -> StatusCode {
    StatusCode::NO_CONTENT
}

// Setup sekali saja: jalankan `cargo run --bin seed-admin -- USERNAME PASSWORD`.
mod anyhow_free {
    pub type Result<T> = std::result::Result<T, Box<dyn std::error::Error + Send + Sync>>;
}
