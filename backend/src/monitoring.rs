use crate::{authorized_user, connection, db_error, int_at, number_at, optional_text_at, text_at, ApiResult, AppState};
use axum::{extract::{Query, State}, http::HeaderMap, routing::get, Json, Router};
use serde::Deserialize;
use serde_json::{json, Value};

pub fn routes() -> Router<AppState> {
    Router::new()
        .route("/api/monitoring/stocks", get(stocks))
        .route("/api/monitoring/movements", get(movements))
        .route("/api/monitoring/productions", get(productions))
}

#[derive(Deserialize)]
struct StockQ {
    #[serde(rename = "type")]
    kind: Option<String>,
    category: Option<String>,
    search: Option<String>,
}

async fn stocks(
    State(s): State<AppState>,
    h: HeaderMap,
    Query(q): Query<StockQ>,
) -> ApiResult<Json<Value>> {
    authorized_user(&s, &h).await?;
    let c = connection(&s).await?;
    let search = format!("%{}%", q.search.unwrap_or_default());
    let mut products = Vec::new();
    let mut materials = Vec::new();

    if q.kind.as_deref() != Some("material") {
        let mut r = c
            .query(
                "SELECT * FROM v_monitoring_products WHERE name LIKE ?1 COLLATE NOCASE AND (?2 IS NULL OR category=?2) ORDER BY name",
                (search.as_str(), q.category.as_deref()),
            )
            .await
            .map_err(|_| db_error())?;
        while let Some(x) = r.next().await.map_err(|_| db_error())? {
            products.push(json!({
                "id": text_at(&x, 0),
                "name": text_at(&x, 1),
                "category": text_at(&x, 2),
                "stok_saat_ini": int_at(&x, 3),
                "stok_min": int_at(&x, 4),
                "harga_jual": int_at(&x, 5),
                "photo": optional_text_at(&x, 6),
                "status_stok": text_at(&x, 7),
            }));
        }
    }

    if q.kind.as_deref() != Some("product") {
        let mut r = c
            .query(
                "SELECT * FROM v_monitoring_materials WHERE name LIKE ?1 COLLATE NOCASE ORDER BY name",
                [search.as_str()],
            )
            .await
            .map_err(|_| db_error())?;
        while let Some(x) = r.next().await.map_err(|_| db_error())? {
            materials.push(json!({
                "id": text_at(&x, 0),
                "name": text_at(&x, 1),
                "unit": text_at(&x, 2),
                "stok_saat_ini": number_at(&x, 3),
                "stok_min": number_at(&x, 4),
                "harga_beli_terakhir": int_at(&x, 5),
                "status_stok": text_at(&x, 6),
            }));
        }
    }

    Ok(Json(json!({"products": products, "materials": materials})))
}

#[derive(Deserialize)]
struct MoveQ {
    item_type: Option<String>,
    item_id: Option<String>,
    start_date: Option<String>,
    end_date: Option<String>,
    #[serde(rename = "type")]
    kind: Option<String>,
}

async fn movements(
    State(s): State<AppState>,
    h: HeaderMap,
    Query(q): Query<MoveQ>,
) -> ApiResult<Json<Value>> {
    authorized_user(&s, &h).await?;
    let c = connection(&s).await?;
    let mut r = c
        .query(
            "SELECT id,item_type,COALESCE(master_product_id,master_material_id,CAST(item_id AS TEXT)),movement_type,CAST(quantity AS REAL),note,COALESCE(occurred_at,created_at) FROM stock_movements WHERE (?1 IS NULL OR item_type=?1) AND (?2 IS NULL OR CAST(item_id AS TEXT)=?2 OR master_product_id=?2 OR master_material_id=?2) AND (?3 IS NULL OR date(occurred_at)>=date(?3)) AND (?4 IS NULL OR date(occurred_at)<=date(?4)) AND (?5 IS NULL OR movement_type=?5) ORDER BY occurred_at DESC,id DESC",
            (q.item_type.as_deref(), q.item_id.as_deref(), q.start_date.as_deref(), q.end_date.as_deref(), q.kind.as_deref()),
        )
        .await
        .map_err(|_| db_error())?;
    let mut a = Vec::new();
    while let Some(x) = r.next().await.map_err(|_| db_error())? {
        a.push(json!({
            "id": int_at(&x, 0),
            "item_type": text_at(&x, 1),
            "item_id": text_at(&x, 2),
            "type": text_at(&x, 3),
            "quantity": number_at(&x, 4),
            "note": optional_text_at(&x, 5),
            "created_at": text_at(&x, 6),
        }));
    }
    Ok(Json(json!(a)))
}

async fn productions(State(s): State<AppState>, h: HeaderMap) -> ApiResult<Json<Value>> {
    authorized_user(&s, &h).await?;
    let c = connection(&s).await?;

    // Semua kolom dibaca berdasarkan tipe nilai (aman untuk NULL/REAL).
    async fn read(c: &libsql::Connection, sql: &str) -> Result<Vec<Value>, crate::ApiError> {
        let mut r = c.query(sql, ()).await.map_err(|_| db_error())?;
        let mut a = Vec::new();
        while let Some(x) = r.next().await.map_err(|_| db_error())? {
            let mut obj = serde_json::Map::new();
            for i in 0..x.column_count() {
                let key = x.column_name(i).unwrap_or("field").to_string();
                obj.insert(key, crate::cell(&x, i));
            }
            a.push(Value::Object(obj));
        }
        Ok(a)
    }

    let mut batches = read(&c, "SELECT * FROM v_monitoring_batches").await?;
    let mut orders = read(&c, "SELECT * FROM v_monitoring_custom_orders").await?;
    let Json(new_batches) = crate::production::batches(State(s.clone()), h.clone()).await?;
    let Json(new_orders) = crate::production::orders(State(s), h).await?;
    batches.extend(new_batches.as_array().cloned().unwrap_or_default());
    orders.extend(new_orders.as_array().cloned().unwrap_or_default());
    Ok(Json(json!({"batches": batches, "custom_orders": orders})))
}
