use crate::{authorized_user, connection, db_error, int_at, number_at, optional_text_at, text_at, ApiResult, AppState};
use axum::{extract::{Query, State}, http::HeaderMap, routing::get, Json, Router};
use serde::Deserialize;
use serde_json::{json, Value};

pub fn routes() -> Router<AppState> {
    Router::new()
        .route("/api/dashboard/summary", get(summary))
        .route("/api/dashboard/alerts", get(alerts))
        .route("/api/dashboard/sales-trend", get(sales_trend))
}

async fn summary(State(s): State<AppState>, h: HeaderMap) -> ApiResult<Json<Value>> {
    authorized_user(&s, &h).await?;
    let c = connection(&s).await?;
    let mut r = c.query("SELECT * FROM v_dashboard_summary", ()).await.map_err(|_| db_error())?;
    let Some(x) = r.next().await.map_err(|_| db_error())? else { return Ok(Json(json!({}))) };
    drop(r);

    // Penjualan dari master_sales ditambahkan ke angka view (view hanya membaca
    // tabel `sales` lama).
    let mut sales = c
        .query(
            "SELECT COALESCE(SUM(quantity),0), COALESCE(SUM(quantity*unit_price),0) FROM master_sales WHERE date(sold_at,'+7 hours')=date('now','+7 hours')",
            (),
        )
        .await
        .map_err(|_| db_error())?;
    let extra = sales.next().await.map_err(|_| db_error())?;

    let mut running = c
        .query("SELECT COUNT(*) FROM app_batches WHERE status='in_progress'", ())
        .await
        .map_err(|_| db_error())?;
    let count = running
        .next()
        .await
        .map_err(|_| db_error())?
        .map(|row| int_at(&row, 0))
        .unwrap_or(0);

    Ok(Json(json!({
        "total_stok_produk": int_at(&x, 0),
        "jumlah_bahan_menipis": int_at(&x, 1),
        "penjualan_hari_ini_pcs": int_at(&x, 2) + extra.as_ref().map(|row| int_at(row, 0)).unwrap_or(0),
        "penjualan_hari_ini_rupiah": int_at(&x, 3) + extra.as_ref().map(|row| int_at(row, 1)).unwrap_or(0),
        "produksi_berjalan": int_at(&x, 4) + count,
    })))
}

async fn alerts(State(s): State<AppState>, h: HeaderMap) -> ApiResult<Json<Value>> {
    authorized_user(&s, &h).await?;
    let c = connection(&s).await?;
    let mut a = Vec::new();

    let mut r = c
        .query("SELECT alert_type,item_id,title,detail,due_at FROM v_dashboard_alerts", ())
        .await
        .map_err(|_| db_error())?;
    while let Some(x) = r.next().await.map_err(|_| db_error())? {
        a.push(json!({
            "alert_type": text_at(&x, 0),
            "item_id": text_at(&x, 1),
            "title": text_at(&x, 2),
            "detail": text_at(&x, 3),
            "due_at": optional_text_at(&x, 4),
        }));
    }
    drop(r);

    let mut r = c
        .query(
            "SELECT id,customer,description,deadline FROM app_orders WHERE status NOT IN ('completed','cancelled') AND date(deadline)<=date('now','+7 hours','+3 days')",
            (),
        )
        .await
        .map_err(|_| db_error())?;
    while let Some(x) = r.next().await.map_err(|_| db_error())? {
        a.push(json!({
            "alert_type": "custom_order_due",
            "item_id": text_at(&x, 0),
            "title": text_at(&x, 1),
            "detail": text_at(&x, 2),
            "due_at": optional_text_at(&x, 3),
        }));
    }
    Ok(Json(json!(a)))
}

#[derive(Deserialize)]
struct Trend {
    days: Option<i64>,
}

async fn sales_trend(
    State(s): State<AppState>,
    h: HeaderMap,
    Query(q): Query<Trend>,
) -> ApiResult<Json<Value>> {
    authorized_user(&s, &h).await?;
    let days = q.days.unwrap_or(7).clamp(1, 90);
    let c = connection(&s).await?;
    let mut r = c
        .query(
            "WITH RECURSIVE days(d) AS (SELECT date('now','+7 hours',?1) UNION ALL SELECT date(d,'+1 day') FROM days WHERE d<date('now','+7 hours')) SELECT days.d,COALESCE(SUM(s.quantity),0),COALESCE(SUM(s.quantity*COALESCE(s.unit_price,s.price)),0) FROM days LEFT JOIN (SELECT quantity,unit_price,price,sale_date,sold_at FROM sales UNION ALL SELECT quantity,unit_price,unit_price,sold_at,sold_at FROM master_sales) s ON date(COALESCE(s.sale_date,s.sold_at))=days.d GROUP BY days.d ORDER BY days.d",
            [format!("-{} days", days - 1)],
        )
        .await
        .map_err(|_| db_error())?;
    let mut out = Vec::new();
    while let Some(x) = r.next().await.map_err(|_| db_error())? {
        out.push(json!({
            "tanggal": text_at(&x, 0),
            "total_pcs": number_at(&x, 1).round() as i64,
            "total_rupiah": number_at(&x, 2).round() as i64,
        }));
    }
    Ok(Json(json!(out)))
}
