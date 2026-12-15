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
    conn.execute("CREATE TABLE IF NOT EXISTS stock_movements (id INTEGER PRIMARY KEY, item_type TEXT NOT NULL CHECK(item_type IN ('product','material')), item_id INTEGER NOT NULL, movement_type TEXT NOT NULL CHECK(movement_type IN ('in','out','sale','production','adjustment')), quantity REAL NOT NULL, note TEXT, occurred_at TEXT NOT NULL, created_at TEXT NOT NULL)", ()).await?;
    // Existing legacy stock-entry tables cannot be silently converted: their IDs and
    // constraints differ. Fail before changing them, instead of discarding data.
    conn.query("SELECT movement_type, created_at FROM stock_movements LIMIT 0", ()).await?;
    for (column, kind) in [("master_product_id", "TEXT"), ("master_material_id", "TEXT"), ("entry_id", "TEXT"), ("action", "TEXT"), ("entry_quantity", "REAL"), ("stock_before", "REAL"), ("stock_after", "REAL"), ("user_id", "TEXT"), ("sale_price", "INTEGER"), ("sale_channel", "TEXT")] {
        let mut rows = conn.query(&format!("SELECT name FROM pragma_table_info('stock_movements') WHERE lower(name)=lower('{column}')"), ()).await?;
        let exists = rows.next().await?.is_some();
        drop(rows);
        if !exists { conn.execute(&format!("ALTER TABLE stock_movements ADD COLUMN {column} {kind}"), ()).await?; }
    }
    conn.execute("CREATE UNIQUE INDEX IF NOT EXISTS idx_stock_entry_id ON stock_movements(entry_id)", ()).await?;
    conn.execute("CREATE TABLE IF NOT EXISTS master_sales (entry_id TEXT PRIMARY KEY REFERENCES stock_movements(entry_id), master_product_id TEXT NOT NULL REFERENCES master_products(id), quantity INTEGER NOT NULL CHECK(quantity > 0), unit_price INTEGER NOT NULL CHECK(unit_price >= 0), channel TEXT NOT NULL, sold_at TEXT NOT NULL, created_at TEXT NOT NULL)", ()).await?;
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
        .route("/api/stock-movements", get(list_movements).post(create_movement))
        .route("/api/stock-movements/:id", delete(delete_movement).put(update_movement))
}
async fn delete_movement(
    State(state): State<AppState>,
    headers: HeaderMap,
    Path(id): Path<String>,
) -> ApiResult<StatusCode> {
    authorized_user(&state, &headers).await?;
    if !valid_id(&id) {
        return Err(bad_request());
    }
    let conn = connection(&state).await?;
    let tx = conn
        .transaction_with_behavior(libsql::TransactionBehavior::Immediate)
        .await
        .map_err(|_| db_error())?;
    let deleted = tx
        .execute("DELETE FROM master_sales WHERE entry_id=?1", [id.as_str()])
        .await
        .map_err(|_| db_error())?;
    let movement = tx
        .execute("DELETE FROM stock_movements WHERE entry_id=?1", [id.as_str()])
        .await
        .map_err(|_| db_error())?;
    if movement == 0 {
        return Err(ApiError(StatusCode::NOT_FOUND, "Transaksi tidak ditemukan."));
    }
    let _ = deleted;
    tx.commit().await.map_err(|_| db_error())?;
    Ok(StatusCode::NO_CONTENT)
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
    if has_movements(&conn, &id, "Produk").await? {
        return Err(ApiError(StatusCode::CONFLICT, "Produk memiliki riwayat stok dan tidak dapat dihapus."));
    }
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
    if has_movements(&conn, &id, "Bahan Baku").await? {
        return Err(ApiError(StatusCode::CONFLICT, "Bahan memiliki riwayat stok dan tidak dapat dihapus."));
    }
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
async fn has_movements(conn: &libsql::Connection, id: &str, kind: &str) -> ApiResult<bool> {
    let mut rows = conn.query("SELECT 1 FROM stock_movements WHERE (?2='Produk' AND master_product_id=?1) OR (?2='Bahan Baku' AND master_material_id=?1) LIMIT 1", (id, kind)).await.map_err(|_| db_error())?;
    Ok(rows.next().await.map_err(|_| db_error())?.is_some())
}

#[derive(Serialize)]
struct Movement {
    id: String, item_id: String, item_type: String, action: String, quantity: f64,
    stock_before: f64, stock_after: f64, reason: String, occurred_at: String,
    sale_price: Option<i64>, sale_channel: Option<String>,
}
#[derive(Deserialize)]
struct NewMovement { item_id: String, item_type: String, action: String, quantity: f64, reason: String, occurred_at: String, sale_price: Option<i64>, sale_channel: Option<String> }

async fn list_movements(State(state): State<AppState>, headers: HeaderMap) -> ApiResult<Json<Vec<Movement>>> {
    authorized_user(&state, &headers).await?;
    let conn = connection(&state).await?;
    let mut rows = conn.query("SELECT entry_id,COALESCE(master_product_id,master_material_id),CASE item_type WHEN 'product' THEN 'Produk' ELSE 'Bahan Baku' END,action,entry_quantity,stock_before,stock_after,note,occurred_at,sale_price,sale_channel FROM stock_movements WHERE entry_id IS NOT NULL ORDER BY id DESC", ()).await.map_err(|_| db_error())?;
    let mut result = Vec::new();
    while let Some(r) = rows.next().await.map_err(|_| db_error())? {
        result.push(Movement { id:r.get(0).map_err(|_|db_error())?, item_id:r.get(1).map_err(|_|db_error())?, item_type:r.get(2).map_err(|_|db_error())?, action:r.get(3).map_err(|_|db_error())?, quantity:r.get(4).map_err(|_|db_error())?, stock_before:r.get(5).map_err(|_|db_error())?, stock_after:r.get(6).map_err(|_|db_error())?, reason:r.get(7).map_err(|_|db_error())?, occurred_at:r.get(8).map_err(|_|db_error())?, sale_price:r.get(9).map_err(|_|db_error())?, sale_channel:r.get(10).map_err(|_|db_error())? });
    }
    Ok(Json(result))
}
fn validate_movement(input: &NewMovement) -> ApiResult<()> {
    if !valid_id(&input.item_id) || !input.quantity.is_finite() || input.quantity < 0.0 || (input.quantity == 0.0 && input.action != "stockOpname") || (input.item_type == "Produk" && input.quantity.fract() != 0.0) || input.reason.trim().is_empty() || input.reason.len() > 1000 || chrono::DateTime::parse_from_rfc3339(&input.occurred_at).is_err() { return Err(bad_request()); }
    let product = input.item_type == "Produk";
    if (!product && input.item_type != "Bahan Baku") || !["bahanMasuk","bahanKeluar","penjualan","stockOpname"].contains(&input.action.as_str()) || (product && input.action != "penjualan" && input.action != "stockOpname") || (!product && input.action == "penjualan") { return Err(bad_request()); }
    if input.action == "penjualan" {
        if input.sale_price.is_none_or(|p| p < 0) || input.sale_channel.as_ref().is_some_and(|c| c.len() > 200) { return Err(bad_request()); }
    } else if input.sale_price.is_some() || input.sale_channel.is_some() { return Err(bad_request()); }
    Ok(())
}

/// Menyisipkan satu pergerakan stok pada koneksi/transaksi pemanggil.
async fn insert_movement(conn: &libsql::Connection, user_id: &str, input: &NewMovement) -> ApiResult<Movement> {
    let product = input.item_type == "Produk";
    let baseline: f64 = if product {
        let mut rows = conn.query("SELECT minimum_stock FROM master_products WHERE id=?1", [input.item_id.as_str()]).await.map_err(|_|db_error())?;
        if rows.next().await.map_err(|_|db_error())?.is_none() { return Err(bad_request()); }
        0.0
    } else {
        let mut rows = conn.query("SELECT opening_stock FROM master_materials WHERE id=?1", [input.item_id.as_str()]).await.map_err(|_|db_error())?;
        let row = rows.next().await.map_err(|_|db_error())?.ok_or_else(bad_request)?;
        row.get(0).map_err(|_|db_error())?
    };
    let sql = "SELECT CAST(COALESCE(SUM(quantity),0) AS REAL) FROM stock_movements WHERE (?2='Produk' AND item_type='product' AND master_product_id=?1) OR (?2='Bahan Baku' AND item_type='material' AND master_material_id=?1)";
    let mut rows = conn.query(sql, (input.item_id.as_str(), input.item_type.as_str())).await.map_err(|_|db_error())?;
    let row = rows.next().await.map_err(|_|db_error())?.ok_or_else(db_error)?;
    let before = baseline + row.get::<f64>(0).map_err(|_|db_error())?;
    drop(rows);
    let after = match input.action.as_str() { "bahanMasuk" => before + input.quantity, "stockOpname" => input.quantity, _ => before - input.quantity };
    if before < 0.0 || !after.is_finite() || after < 0.0 { return Err(ApiError(StatusCode::CONFLICT, "Stok tidak mencukupi.")); }
    let id = format!("TRX-{}", uuid_simple());
    let kind = if product { "product" } else { "material" };
    let movement_type = match input.action.as_str() { "bahanMasuk" => "in", "bahanKeluar" => "out", "penjualan" => "sale", _ => "adjustment" };
    conn.execute("INSERT INTO stock_movements(item_id,item_type,movement_type,quantity,note,occurred_at,created_at,master_product_id,master_material_id,entry_id,action,entry_quantity,stock_before,stock_after,user_id,sale_price,sale_channel) VALUES(0,?1,?2,?3,?4,?5,?6,?7,?8,?9,?10,?11,?12,?13,?14,?15,?16)", params![kind, movement_type, after-before, input.reason.trim(), input.occurred_at.as_str(), chrono::Utc::now().to_rfc3339(), if product { Some(input.item_id.as_str()) } else { None }, if product { None } else { Some(input.item_id.as_str()) }, id.as_str(), input.action.as_str(), input.quantity, before, after, user_id, input.sale_price, input.sale_channel.as_deref().map(str::trim)]).await.map_err(|_|db_error())?;
    if input.action == "penjualan" {
        if input.quantity > i64::MAX as f64 || input.quantity as i64 <= 0 { return Err(bad_request()); }
        conn.execute("INSERT INTO master_sales(entry_id,master_product_id,quantity,unit_price,channel,sold_at,created_at) VALUES(?1,?2,?3,?4,?5,?6,?7)", params![id.as_str(), input.item_id.as_str(), input.quantity as i64, input.sale_price.unwrap(), input.sale_channel.as_deref().unwrap_or("Tidak dicatat").trim(), input.occurred_at.as_str(), chrono::Utc::now().to_rfc3339()]).await.map_err(|_| db_error())?;
    }
    Ok(Movement { id, item_id: input.item_id.clone(), item_type: input.item_type.clone(), action: input.action.clone(), quantity: input.quantity, stock_before: before, stock_after: after, reason: input.reason.trim().into(), occurred_at: input.occurred_at.clone(), sale_price: input.sale_price, sale_channel: input.sale_channel.clone() })
}

async fn create_movement(State(state): State<AppState>, headers: HeaderMap, Json(input): Json<NewMovement>) -> ApiResult<Json<Movement>> {
    let (claims, _, _) = authorized_user(&state, &headers).await?;
    validate_movement(&input)?;
    let conn = connection(&state).await?;
    let tx = conn.transaction_with_behavior(libsql::TransactionBehavior::Immediate).await.map_err(|_| db_error())?;
    let movement = insert_movement(&tx, claims.sub.as_str(), &input).await?;
    tx.commit().await.map_err(|_| db_error())?;
    Ok(Json(movement))
}

/// Mengubah satu transaksi tanpa menghapus catatan aslinya lebih dulu: penghapusan
/// dan penyisipan ulang terjadi dalam satu transaksi, jadi kegagalan apa pun
/// (mis. stok tidak cukup) meninggalkan catatan lama utuh.
async fn update_movement(State(state): State<AppState>, headers: HeaderMap, Path(id): Path<String>, Json(input): Json<NewMovement>) -> ApiResult<Json<Movement>> {
    let (claims, _, _) = authorized_user(&state, &headers).await?;
    if !valid_id(&id) { return Err(bad_request()); }
    validate_movement(&input)?;
    let conn = connection(&state).await?;
    let tx = conn.transaction_with_behavior(libsql::TransactionBehavior::Immediate).await.map_err(|_| db_error())?;
    let mut rows = tx.query("SELECT entry_id FROM stock_movements WHERE entry_id=?1", [id.as_str()]).await.map_err(|_| db_error())?;
    let exists = rows.next().await.map_err(|_| db_error())?.is_some();
    drop(rows);
    if !exists { return Err(ApiError(StatusCode::NOT_FOUND, "Transaksi tidak ditemukan.")); }
    tx.execute("DELETE FROM master_sales WHERE entry_id=?1", [id.as_str()]).await.map_err(|_| db_error())?;
    tx.execute("DELETE FROM stock_movements WHERE entry_id=?1", [id.as_str()]).await.map_err(|_| db_error())?;
    let movement = insert_movement(&tx, claims.sub.as_str(), &input).await?;
    tx.commit().await.map_err(|_| db_error())?;
    Ok(Json(movement))
}
fn uuid_simple() -> String { format!("{:016x}", rand::random::<u64>()) }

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
    fn movement(action: &str, quantity: f64) -> NewMovement {
        NewMovement { item_id: "BHN-01".into(), item_type: "Bahan Baku".into(), action: action.into(), quantity, reason: "uji".into(), occurred_at: "2025-01-01T00:00:00Z".into(), sale_price: None, sale_channel: None }
    }

    #[tokio::test]
    async fn stock_round_trip_and_history() {
        let (state, headers, _file) = setup().await;
        save_material(State(state.clone()), headers.clone(), Json(material())).await.ok().unwrap();
        let Json(first) = create_movement(State(state.clone()), headers.clone(), Json(movement("bahanMasuk", 5.0))).await.ok().unwrap();
        assert_eq!((first.stock_before, first.stock_after), (10.0, 15.0));
        let Json(second) = create_movement(State(state.clone()), headers.clone(), Json(movement("bahanKeluar", 3.0))).await.ok().unwrap();
        assert_eq!((second.stock_before, second.stock_after), (15.0, 12.0));
        let Json(opname) = create_movement(State(state.clone()), headers.clone(), Json(movement("stockOpname", 4.0))).await.ok().unwrap();
        assert_eq!((opname.stock_before, opname.stock_after), (12.0, 4.0));
        assert_eq!(create_movement(State(state.clone()), headers.clone(), Json(movement("bahanKeluar", 5.0))).await.err().unwrap().0, StatusCode::CONFLICT);
        assert_eq!(delete_material(State(state.clone()), headers.clone(), Path("BHN-01".into())).await.err().unwrap().0, StatusCode::CONFLICT);
        assert_eq!(create_movement(State(state.clone()), HeaderMap::new(), Json(movement("bahanMasuk", 1.0))).await.err().unwrap().0, StatusCode::UNAUTHORIZED);
        let Json(history) = list_movements(State(state), headers).await.ok().unwrap();
        assert_eq!(history.len(), 3);
        assert_eq!(history[0].stock_after, 4.0);
    }

    #[tokio::test]
    #[ignore = "requires configured Turso database; creates and cleans up uniquely named test data"]
    async fn turso_stock_round_trip() {
        dotenvy::dotenv().ok();
        let db = Arc::new(libsql::Builder::new_remote(std::env::var("DATABASE_URL").unwrap(), std::env::var("DATABASE_TOKEN").unwrap()).build().await.unwrap());
        let conn = db.connect().unwrap();
        migrate(&conn).await.unwrap();
        let suffix = format!("{:016x}", rand::random::<u64>());
        let user = format!("TEST-USER-{suffix}");
        let item = format!("TEST-BHN-{suffix}");
        let product_id = format!("TEST-PRD-{suffix}");
        conn.execute("INSERT INTO keikaicraft_users(id,username,password_hash,display_name,role) VALUES(?1,?2,'unused','Test','Pemilik')", (user.as_str(), user.as_str())).await.unwrap();
        let state = AppState { db, jwt_secret: Arc::new("test-secret-at-least-thirty-two-characters".into()), token_minutes: 60 };
        let token = issue_token(&state, &user, &user).ok().unwrap();
        let mut headers = HeaderMap::new();
        headers.insert(header::AUTHORIZATION, format!("Bearer {token}").parse().unwrap());
        let result = async {
            let mut m = material(); m.id = item.clone();
            save_material(State(state.clone()), headers.clone(), Json(m)).await.map_err(|e| format!("save: {}", e.0))?;
            let mut input = movement("bahanMasuk", 2.5); input.item_id = item.clone();
            let Json(first) = create_movement(State(state.clone()), headers.clone(), Json(input)).await.map_err(|e| format!("movement: {}", e.0))?;
            if first.stock_after != 12.5 { return Err(format!("incorrect balance {}", first.stock_after)); }
            let mut rows = conn.query("SELECT CAST(stok_saat_ini AS REAL) FROM v_monitoring_materials WHERE id=?1", [item.as_str()]).await.map_err(|e|e.to_string())?;
            let row = rows.next().await.map_err(|e|e.to_string())?.ok_or("missing monitoring row")?;
            if row.get::<f64>(0).map_err(|e|e.to_string())? != 12.5 { return Err("monitoring balance mismatch".into()); }
            let mut input = movement("bahanKeluar", 1.25); input.item_id = item.clone();
            let _ = create_movement(State(state.clone()), headers.clone(), Json(input)).await.map_err(|e| format!("out: {}", e.0))?;
            let mut p = product(); p.id = product_id.clone(); p.recipe.clear();
            save_product(State(state.clone()), headers.clone(), Json(p)).await.map_err(|e| format!("product: {}",e.0))?;
            let mut count = movement("stockOpname", 5.0); count.item_id=product_id.clone(); count.item_type="Produk".into();
            let _ = create_movement(State(state.clone()),headers.clone(),Json(count)).await.map_err(|e|format!("product stock: {}",e.0))?;
            let mut sale = movement("penjualan", 2.0); sale.item_id=product_id.clone(); sale.item_type="Produk".into(); sale.sale_price=Some(5000); sale.sale_channel=Some("Test".into());
            let Json(sold) = create_movement(State(state.clone()),headers.clone(),Json(sale)).await.map_err(|e|format!("sale: {}",e.0))?;
            if sold.stock_after != 3.0 { return Err("sale stock mismatch".into()); }
            let app = crate::monitoring::routes().merge(crate::reports::routes()).with_state(state.clone());
            let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.map_err(|e| e.to_string())?;
            let addr = listener.local_addr().map_err(|e| e.to_string())?;
            let task = tokio::spawn(async move { axum::serve(listener, app).await.unwrap() });
            let auth = headers.get(header::AUTHORIZATION).unwrap().to_str().unwrap();
            async fn get(addr: std::net::SocketAddr, auth: &str, path: &str) -> Result<String,String> {
                use tokio::io::{AsyncReadExt,AsyncWriteExt};
                let mut stream = tokio::net::TcpStream::connect(addr).await.map_err(|e| e.to_string())?;
                stream.write_all(format!("GET {path} HTTP/1.1\r\nHost: localhost\r\nAuthorization: {auth}\r\nConnection: close\r\n\r\n").as_bytes()).await.map_err(|e|e.to_string())?;
                let mut text=String::new(); stream.read_to_string(&mut text).await.map_err(|e|e.to_string())?; Ok(text)
            }
            let history = get(addr,auth,&format!("/api/monitoring/movements?item_id={item}")).await?;
            let stock = get(addr,auth,"/api/reports/stock").await?;
            let report = get(addr,auth,"/api/reports/materials?start_date=2025-01-01&end_date=2025-01-01").await?;
            let sales = get(addr,auth,"/api/reports/sales?start_date=2025-01-01&end_date=2025-01-01").await?;
            task.abort();
            if !sales.starts_with("HTTP/1.1 200") || !sales.contains("10000") { return Err(format!("sales report mismatch: {sales}")); }
            for (label, data, expected) in [("history",history.as_str(),"-1.25"),("stock report",stock.as_str(),"11.25"),("material report",report.as_str(),"1.25")] {
                if !data.starts_with("HTTP/1.1 200") || !data.contains(&item) || !data.contains(expected) { return Err(format!("{label} mismatch: {data}")); }
            }
            Ok::<(), String>(())
        }.await;
        conn.execute("DELETE FROM master_sales WHERE master_product_id=?1", [product_id.as_str()]).await.unwrap();
        conn.execute("DELETE FROM stock_movements WHERE master_product_id=?1", [product_id.as_str()]).await.unwrap();
        conn.execute("DELETE FROM master_products WHERE id=?1", [product_id.as_str()]).await.unwrap();
        conn.execute("DELETE FROM stock_movements WHERE master_material_id=?1", [item.as_str()]).await.unwrap();
        conn.execute("DELETE FROM master_materials WHERE id=?1", [item.as_str()]).await.unwrap();
        conn.execute("DELETE FROM keikaicraft_users WHERE id=?1", [user.as_str()]).await.unwrap();
        result.unwrap();
    }

    #[tokio::test]
    async fn http_stock_round_trip() {
        use tokio::io::{AsyncReadExt, AsyncWriteExt};
        let (state, headers, _file) = setup().await;
        save_material(State(state.clone()), headers.clone(), Json(material())).await.ok().unwrap();
        let auth = headers.get(header::AUTHORIZATION).unwrap().to_str().unwrap().to_owned();
        let app = routes().with_state(state);
        let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
        let addr = listener.local_addr().unwrap();
        let task = tokio::spawn(async move { axum::serve(listener, app).await.unwrap() });
        async fn request(addr: std::net::SocketAddr, message: String) -> String {
            let mut stream = tokio::net::TcpStream::connect(addr).await.unwrap();
            stream.write_all(message.as_bytes()).await.unwrap();
            let mut response = String::new();
            stream.read_to_string(&mut response).await.unwrap();
            response
        }
        let body = r#"{"item_id":"BHN-01","item_type":"Bahan Baku","action":"stockOpname","quantity":0,"reason":"hitung","occurred_at":"2025-01-01T00:00:00Z"}"#;
        let response = request(addr, format!("POST /api/stock-movements HTTP/1.1\r\nHost: localhost\r\nAuthorization: {auth}\r\nContent-Type: application/json\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{body}", body.len())).await;
        assert!(response.starts_with("HTTP/1.1 200"), "{response}");
        assert!(response.contains("\"stock_after\":0.0"));
        let response = request(addr, format!("GET /api/stock-movements HTTP/1.1\r\nHost: localhost\r\nAuthorization: {auth}\r\nConnection: close\r\n\r\n")).await;
        assert!(response.starts_with("HTTP/1.1 200"));
        assert!(response.contains("stockOpname"));
        let response = request(addr, "GET /api/stock-movements HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n".into()).await;
        assert!(response.starts_with("HTTP/1.1 401"));
        task.abort();
    }

    #[tokio::test]
    async fn zero_opname_and_concurrent_withdrawals_are_safe() {
        let (state, headers, _file) = setup().await;
        save_material(State(state.clone()), headers.clone(), Json(material())).await.ok().unwrap();
        let (a, b) = tokio::join!(
            create_movement(State(state.clone()), headers.clone(), Json(movement("bahanKeluar", 7.0))),
            create_movement(State(state.clone()), headers.clone(), Json(movement("bahanKeluar", 7.0)))
        );
        assert_eq!(usize::from(a.is_ok()) + usize::from(b.is_ok()), 1);
        let Json(zero) = create_movement(State(state.clone()), headers.clone(), Json(movement("stockOpname", 0.0))).await.ok().unwrap();
        assert_eq!((zero.stock_before, zero.stock_after), (3.0, 0.0));
        assert!(create_movement(State(state.clone()), headers.clone(), Json(movement("bahanMasuk", 0.0))).await.is_err());
        let Json(history) = list_movements(State(state), headers).await.ok().unwrap();
        assert_eq!(history.len(), 2);
    }

    #[tokio::test]
    async fn incompatible_legacy_stock_schema_is_not_overwritten() {
        let file = TestFile(std::env::temp_dir().join(format!("stock-migration-{}.db", rand::random::<u64>())));
        let db = libsql::Builder::new_local(&file.0).build().await.unwrap();
        let conn = db.connect().unwrap();
        conn.execute("CREATE TABLE stock_movements (id TEXT PRIMARY KEY, item_id TEXT, action TEXT)", ()).await.unwrap();
        conn.execute("INSERT INTO stock_movements VALUES('t','b','bahanMasuk')", ()).await.unwrap();
        assert!(migrate(&conn).await.is_err());
        let mut rows = conn.query("SELECT COUNT(*) FROM stock_movements", ()).await.unwrap();
        assert_eq!(rows.next().await.unwrap().unwrap().get::<i64>(0).unwrap(), 1);
    }

    #[tokio::test]
    async fn sale_requires_details_and_preserves_them() {
        let (state, headers, _file) = setup().await;
        save_material(State(state.clone()), headers.clone(), Json(material())).await.ok().unwrap();
        save_product(State(state.clone()), headers.clone(), Json(product())).await.ok().unwrap();
        let mut input = movement("stockOpname", 4.0);
        input.item_id = "PRD-01".into(); input.item_type = "Produk".into();
        let _ = create_movement(State(state.clone()), headers.clone(), Json(input)).await.ok().unwrap();
        let mut sale = movement("penjualan", 2.0);
        sale.item_id = "PRD-01".into(); sale.item_type = "Produk".into();
        assert_eq!(create_movement(State(state.clone()), headers.clone(), Json(sale)).await.err().unwrap().0, StatusCode::BAD_REQUEST);
        let mut sale = movement("penjualan", 2.0);
        sale.item_id = "PRD-01".into(); sale.item_type = "Produk".into(); sale.sale_price = Some(5000); sale.sale_channel = Some("Toko".into());
        let Json(saved) = create_movement(State(state.clone()), headers.clone(), Json(sale)).await.ok().unwrap();
        assert_eq!(saved.stock_after, 2.0);
        let conn = state.db.connect().unwrap();
        let mut rows = conn.query("SELECT quantity,unit_price,channel FROM master_sales WHERE master_product_id='PRD-01'", ()).await.unwrap();
        let sale_row = rows.next().await.unwrap().unwrap();
        assert_eq!(sale_row.get::<i64>(0).unwrap(), 2);
        assert_eq!(sale_row.get::<i64>(1).unwrap(), 5000);
        assert_eq!(sale_row.get::<String>(2).unwrap(), "Toko");
        drop(rows);
        let Json(history) = list_movements(State(state), headers).await.ok().unwrap();
        assert_eq!(history[0].sale_price, Some(5000));
        assert_eq!(history[0].sale_channel.as_deref(), Some("Toko"));
    }

    #[tokio::test]
    async fn failed_sale_insert_rolls_back_stock() {
        let (state, headers, _file) = setup().await;
        save_material(State(state.clone()), headers.clone(), Json(material())).await.ok().unwrap();
        save_product(State(state.clone()), headers.clone(), Json(product())).await.ok().unwrap();
        let mut input = movement("stockOpname", 4.0);
        input.item_id = "PRD-01".into(); input.item_type = "Produk".into();
        let _ = create_movement(State(state.clone()), headers.clone(), Json(input)).await.ok().unwrap();
        let conn = state.db.connect().unwrap();
        conn.execute("CREATE TRIGGER reject_sale BEFORE INSERT ON master_sales BEGIN SELECT RAISE(ABORT, 'test'); END", ()).await.unwrap();
        let mut sale = movement("penjualan", 2.0);
        sale.item_id = "PRD-01".into(); sale.item_type = "Produk".into(); sale.sale_price = Some(5000); sale.sale_channel = Some("Toko".into());
        assert!(create_movement(State(state.clone()), headers.clone(), Json(sale)).await.is_err());
        let Json(history) = list_movements(State(state), headers).await.ok().unwrap();
        assert_eq!(history.len(), 1);
        assert_eq!(history[0].stock_after, 4.0);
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
