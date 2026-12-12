use crate::{authorized_user, connection, db_error, ApiError, ApiResult, AppState};
use axum::{
    extract::{Path, State},
    http::{HeaderMap, StatusCode},
    routing::{delete, get, post},
    Json, Router,
};
use libsql::params;
use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;

#[derive(Serialize, Deserialize)]
pub struct Product {
    id: String,
    name: String,
    category: String,
    price: i64,
    minimum_stock: i64,
    recipe: BTreeMap<String, f64>,
}
#[derive(Serialize, Deserialize)]
pub struct Material {
    id: String,
    name: String,
    unit: String,
    opening_stock: f64,
    minimum_stock: f64,
    last_purchase_price: i64,
}
#[derive(Serialize)]
pub struct Snapshot {
    products: Vec<Product>,
    materials: Vec<Material>,
}

pub async fn migrate(conn: &libsql::Connection) -> Result<(), libsql::Error> {
    conn.execute("CREATE TABLE IF NOT EXISTS master_products (id TEXT PRIMARY KEY, name TEXT NOT NULL, category TEXT NOT NULL, price INTEGER NOT NULL, minimum_stock INTEGER NOT NULL, recipe TEXT NOT NULL DEFAULT '{}')", ()).await?;
    conn.execute("CREATE TABLE IF NOT EXISTS master_materials (id TEXT PRIMARY KEY, name TEXT NOT NULL, unit TEXT NOT NULL, opening_stock REAL NOT NULL, minimum_stock REAL NOT NULL, last_purchase_price INTEGER NOT NULL)", ()).await?;
    drop_archived_column(conn, "master_products").await?;
    drop_archived_column(conn, "master_materials").await?;
    Ok(())
}

/// Menghapus kolom `archived` sisa skema lama karena fitur arsip sudah dihapus.
async fn drop_archived_column(
    conn: &libsql::Connection,
    table: &str,
) -> Result<(), libsql::Error> {
    let mut rows = conn
        .query(
            &format!("SELECT name FROM pragma_table_info('{table}') WHERE name = 'archived'"),
            (),
        )
        .await?;
    let exists = rows.next().await?.is_some();
    drop(rows);
    if exists {
        conn.execute(&format!("ALTER TABLE {table} DROP COLUMN archived"), ())
            .await?;
    }
    Ok(())
}

pub fn routes() -> Router<AppState> {
    Router::new()
        .route("/api/master-data", get(list))
        .route("/api/master-data/products", post(save_product))
        .route("/api/master-data/materials", post(save_material))
        .route("/api/master-data/products/:id", delete(delete_product))
        .route("/api/master-data/materials/:id", delete(delete_material))
}
fn bad_request() -> ApiError {
    ApiError(
        StatusCode::BAD_REQUEST,
        "Data tidak valid. Periksa kembali isian Anda.",
    )
}
fn valid_id(id: &str) -> bool {
    !id.is_empty() && id.len() <= 80 && id.bytes().all(|c| c.is_ascii_alphanumeric() || c == b'-')
}

async fn list(State(state): State<AppState>, headers: HeaderMap) -> ApiResult<Json<Snapshot>> {
    authorized_user(&state, &headers).await?;
    let conn = connection(&state).await?;
    let mut rows = conn.query("SELECT id,name,category,price,minimum_stock,recipe FROM master_products ORDER BY name", ()).await.map_err(|_| db_error())?;
    let mut products = Vec::new();
    while let Some(row) = rows.next().await.map_err(|_| db_error())? {
        let recipe: String = row.get(5).map_err(|_| db_error())?;
        products.push(Product {
            id: row.get(0).map_err(|_| db_error())?,
            name: row.get(1).map_err(|_| db_error())?,
            category: row.get(2).map_err(|_| db_error())?,
            price: row.get(3).map_err(|_| db_error())?,
            minimum_stock: row.get(4).map_err(|_| db_error())?,
            recipe: serde_json::from_str(&recipe).map_err(|_| db_error())?,
        });
    }
    let mut rows = conn.query("SELECT id,name,unit,opening_stock,minimum_stock,last_purchase_price FROM master_materials ORDER BY name", ()).await.map_err(|_| db_error())?;
    let mut materials = Vec::new();
    while let Some(row) = rows.next().await.map_err(|_| db_error())? {
        materials.push(Material {
            id: row.get(0).map_err(|_| db_error())?,
            name: row.get(1).map_err(|_| db_error())?,
            unit: row.get(2).map_err(|_| db_error())?,
            opening_stock: row.get(3).map_err(|_| db_error())?,
            minimum_stock: row.get(4).map_err(|_| db_error())?,
            last_purchase_price: row.get(5).map_err(|_| db_error())?,
        });
    }
    Ok(Json(Snapshot {
        products,
        materials,
    }))
}
async fn save_product(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(p): Json<Product>,
) -> ApiResult<StatusCode> {
    authorized_user(&state, &headers).await?;
    if !valid_id(&p.id)
        || p.name.trim().is_empty()
        || p.name.len() > 200
        || !["Gelang", "Kalung", "Bros", "Konektor Masker", "Lainnya"]
            .contains(&p.category.as_str())
        || p.price < 0
        || p.minimum_stock < 0
        || p.recipe.values().any(|v| !v.is_finite() || *v <= 0.0)
    {
        return Err(bad_request());
    }
    let conn = connection(&state).await?;
    for id in p.recipe.keys() {
        let mut rows = conn
            .query(
                "SELECT id FROM master_materials WHERE id = ?1",
                [id.as_str()],
            )
            .await
            .map_err(|_| db_error())?;
        if rows.next().await.map_err(|_| db_error())?.is_none() {
            return Err(bad_request());
        }
    }
    let recipe = serde_json::to_string(&p.recipe).map_err(|_| db_error())?;
    conn.execute("INSERT INTO master_products(id,name,category,price,minimum_stock,recipe) VALUES(?1,?2,?3,?4,?5,?6) ON CONFLICT(id) DO UPDATE SET name=excluded.name,category=excluded.category,price=excluded.price,minimum_stock=excluded.minimum_stock,recipe=excluded.recipe", params![p.id, p.name.trim(), p.category, p.price, p.minimum_stock, recipe]).await.map_err(|_| db_error())?;
    Ok(StatusCode::NO_CONTENT)
}
async fn save_material(
    State(state): State<AppState>,
    headers: HeaderMap,
    Json(m): Json<Material>,
) -> ApiResult<StatusCode> {
    authorized_user(&state, &headers).await?;
    if !valid_id(&m.id)
        || m.name.trim().is_empty()
        || m.name.len() > 200
        || !["pcs", "gram", "meter", "pak"].contains(&m.unit.as_str())
        || !m.opening_stock.is_finite()
        || m.opening_stock < 0.0
        || !m.minimum_stock.is_finite()
        || m.minimum_stock < 0.0
        || m.last_purchase_price < 0
    {
        return Err(bad_request());
    }
    let conn = connection(&state).await?;
    conn.execute("INSERT INTO master_materials(id,name,unit,opening_stock,minimum_stock,last_purchase_price) VALUES(?1,?2,?3,?4,?5,?6) ON CONFLICT(id) DO UPDATE SET name=excluded.name,unit=excluded.unit,minimum_stock=excluded.minimum_stock,last_purchase_price=excluded.last_purchase_price", params![m.id, m.name.trim(), m.unit, m.opening_stock, m.minimum_stock, m.last_purchase_price]).await.map_err(|_| db_error())?;
    Ok(StatusCode::NO_CONTENT)
}
async fn delete_product(
    State(state): State<AppState>,
    headers: HeaderMap,
    Path(id): Path<String>,
) -> ApiResult<StatusCode> {
    authorized_user(&state, &headers).await?;
    let conn = connection(&state).await?;
    if conn
        .execute("DELETE FROM master_products WHERE id=?1", [id])
        .await
        .map_err(|_| db_error())?
        == 0
    {
        return Err(ApiError(StatusCode::NOT_FOUND, "Produk tidak ditemukan."));
    }
    Ok(StatusCode::NO_CONTENT)
}
async fn delete_material(
    State(state): State<AppState>,
    headers: HeaderMap,
    Path(id): Path<String>,
) -> ApiResult<StatusCode> {
    authorized_user(&state, &headers).await?;
    let conn = connection(&state).await?;
    let mut rows = conn
        .query("SELECT recipe FROM master_products", ())
        .await
        .map_err(|_| db_error())?;
    let mut used = false;
    while let Some(row) = rows.next().await.map_err(|_| db_error())? {
        let recipe: String = row.get(0).map_err(|_| db_error())?;
        let parsed: BTreeMap<String, f64> =
            serde_json::from_str(&recipe).map_err(|_| db_error())?;
        used |= parsed.contains_key(&id);
    }
    drop(rows);
    if used {
        return Err(ApiError(
            StatusCode::CONFLICT,
            "Bahan masih dipakai pada resep produk. Lepas dari resep terlebih dahulu.",
        ));
    }
    if conn
        .execute("DELETE FROM master_materials WHERE id=?1", [id])
        .await
        .map_err(|_| db_error())?
        == 0
    {
        return Err(ApiError(StatusCode::NOT_FOUND, "Bahan tidak ditemukan."));
    }
    Ok(StatusCode::NO_CONTENT)
}
#[cfg(test)]
mod tests {
    use super::*;
    use crate::issue_token;
    use axum::http::header;
    use std::sync::Arc;

    struct TestFile(std::path::PathBuf);
    impl Drop for TestFile {
        fn drop(&mut self) {
            let _ = std::fs::remove_file(&self.0);
        }
    }
    async fn setup() -> (AppState, HeaderMap, TestFile) {
        let file = TestFile(
            std::env::temp_dir().join(format!("keikaicraft-test-{}.db", rand::random::<u64>())),
        );
        let db = Arc::new(libsql::Builder::new_local(&file.0).build().await.unwrap());
        let conn = db.connect().unwrap();
        conn.execute("CREATE TABLE keikaicraft_users (id TEXT PRIMARY KEY, username TEXT NOT NULL, password_hash TEXT NOT NULL, display_name TEXT NOT NULL, role TEXT NOT NULL)", ()).await.unwrap();
        conn.execute("INSERT INTO keikaicraft_users VALUES ('test-user', 'test', 'unused', 'Test', 'Pemilik')", ()).await.unwrap();
        migrate(&conn).await.unwrap();
        let state = AppState {
            db,
            jwt_secret: Arc::new("test-secret-at-least-thirty-two-characters".into()),
            token_minutes: 60,
        };
        let token = issue_token(&state, "test-user", "test").ok().unwrap();
        let mut headers = HeaderMap::new();
        headers.insert(
            header::AUTHORIZATION,
            format!("Bearer {token}").parse().unwrap(),
        );
        (state, headers, file)
    }
    fn material() -> Material {
        Material {
            id: "BHN-01".into(),
            name: "Manik".into(),
            unit: "pcs".into(),
            opening_stock: 10.0,
            minimum_stock: 2.0,
            last_purchase_price: 1000,
        }
    }
    fn product() -> Product {
        Product {
            id: "PRD-01".into(),
            name: "Gelang".into(),
            category: "Gelang".into(),
            price: 5000,
            minimum_stock: 2,
            recipe: BTreeMap::from([("BHN-01".into(), 1.5)]),
        }
    }
    #[tokio::test]
    async fn create_reload_and_delete_round_trip() {
        let (state, headers, _file) = setup().await;
        assert!(
            save_material(State(state.clone()), headers.clone(), Json(material()))
                .await
                .is_ok()
        );
        assert!(
            save_product(State(state.clone()), headers.clone(), Json(product()))
                .await
                .is_ok()
        );
        let Json(snapshot) = list(State(state.clone()), headers.clone())
            .await
            .ok()
            .unwrap();
        assert_eq!(snapshot.materials[0].opening_stock, 10.0);
        assert_eq!(snapshot.products[0].recipe["BHN-01"], 1.5);
        assert!(
            delete_product(State(state.clone()), headers.clone(), Path("PRD-01".into()))
                .await
                .is_ok()
        );
        let Json(snapshot) = list(State(state.clone()), headers.clone())
            .await
            .ok()
            .unwrap();
        assert!(snapshot.products.is_empty());
        assert_eq!(snapshot.materials.len(), 1);
        assert!(
            delete_material(State(state), headers, Path("BHN-01".into()))
                .await
                .is_ok()
        );
    }
    #[tokio::test]
    async fn material_used_by_recipe_cannot_be_deleted() {
        let (state, headers, _file) = setup().await;
        save_material(State(state.clone()), headers.clone(), Json(material()))
            .await
            .ok()
            .unwrap();
        save_product(State(state.clone()), headers.clone(), Json(product()))
            .await
            .ok()
            .unwrap();
        assert_eq!(
            delete_material(State(state.clone()), headers.clone(), Path("BHN-01".into()))
                .await
                .err()
                .unwrap()
                .0,
            StatusCode::CONFLICT
        );
        let Json(snapshot) = list(State(state), headers).await.ok().unwrap();
        assert_eq!(snapshot.materials.len(), 1);
        assert_eq!(snapshot.products.len(), 1);
    }
    #[tokio::test]
    async fn invalid_recipe_and_invalid_data_are_rejected() {
        let (state, headers, _file) = setup().await;
        assert_eq!(
            save_product(State(state.clone()), headers.clone(), Json(product()))
                .await
                .err()
                .unwrap()
                .0,
            StatusCode::BAD_REQUEST
        );
        let mut m = material();
        m.minimum_stock = -1.0;
        assert_eq!(
            save_material(State(state.clone()), headers.clone(), Json(m))
                .await
                .err()
                .unwrap()
                .0,
            StatusCode::BAD_REQUEST
        );
        let Json(snapshot) = list(State(state), headers).await.ok().unwrap();
        assert!(snapshot.products.is_empty() && snapshot.materials.is_empty());
    }
    #[tokio::test]
    async fn rejects_missing_token_and_unknown_ids() {
        let (state, headers, _file) = setup().await;
        assert_eq!(
            list(State(state.clone()), HeaderMap::new())
                .await
                .err()
                .unwrap()
                .0,
            StatusCode::UNAUTHORIZED
        );
        assert_eq!(
            delete_product(State(state.clone()), headers.clone(), Path("missing".into()))
                .await
                .err()
                .unwrap()
                .0,
            StatusCode::NOT_FOUND
        );
        assert_eq!(
            delete_material(State(state), headers, Path("missing".into()))
                .await
                .err()
                .unwrap()
                .0,
            StatusCode::NOT_FOUND
        );
    }
}
