use crate::{authorized_user, connection, db_error, ApiResult, AppState};
use axum::{extract::{Query, State}, http::HeaderMap, routing::get, Json, Router};
use serde::Deserialize;
use serde_json::{json, Value};

pub fn routes() -> Router<AppState> {
    Router::new().route("/api/dashboard/summary", get(summary))
        .route("/api/dashboard/alerts", get(alerts))
        .route("/api/dashboard/sales-trend", get(sales_trend))
}
async fn summary(State(s): State<AppState>, h: HeaderMap) -> ApiResult<Json<Value>> {
    authorized_user(&s,&h).await?; let c=connection(&s).await?;
    let mut r=c.query("SELECT * FROM v_dashboard_summary",()).await.map_err(|_|db_error())?;
    let Some(x)=r.next().await.map_err(|_|db_error())? else{return Ok(Json(json!({})));};
    let mut sales=c.query("SELECT COALESCE(SUM(quantity),0), COALESCE(SUM(quantity*unit_price),0) FROM master_sales WHERE date(sold_at,'+7 hours')=date('now','+7 hours')",()).await.map_err(|_|db_error())?;
    let extra=sales.next().await.map_err(|_|db_error())?.ok_or_else(db_error)?;
    Ok(Json(json!({"total_stok_produk":x.get::<i64>(0).unwrap_or(0),"jumlah_bahan_menipis":x.get::<i64>(1).unwrap_or(0),"penjualan_hari_ini_pcs":x.get::<i64>(2).unwrap_or(0)+extra.get::<i64>(0).unwrap_or(0),"penjualan_hari_ini_rupiah":x.get::<i64>(3).unwrap_or(0)+extra.get::<i64>(1).unwrap_or(0),"produksi_berjalan":x.get::<i64>(4).unwrap_or(0)})))
}
async fn alerts(State(s):State<AppState>,h:HeaderMap)->ApiResult<Json<Value>>{
 authorized_user(&s,&h).await?;let c=connection(&s).await?;let mut r=c.query("SELECT alert_type,item_id,title,detail,due_at FROM v_dashboard_alerts",()).await.map_err(|_|db_error())?;let mut a=vec![];
 while let Some(x)=r.next().await.map_err(|_|db_error())?{a.push(json!({"alert_type":x.get::<String>(0).unwrap_or_default(),"item_id":x.get::<String>(1).unwrap_or_default(),"title":x.get::<String>(2).unwrap_or_default(),"detail":x.get::<String>(3).unwrap_or_default(),"due_at":x.get::<Option<String>>(4).ok().flatten()}));} Ok(Json(json!(a)))
}
#[derive(Deserialize)] struct Trend { days:Option<i64> }
async fn sales_trend(State(s):State<AppState>,h:HeaderMap,Query(q):Query<Trend>)->ApiResult<Json<Value>>{
 authorized_user(&s,&h).await?;let days=q.days.unwrap_or(7);if days!=7&&days!=30{return Ok(Json(json!({"error":"days must be 7 or 30"})));}
 let c=connection(&s).await?;let mut r=c.query("WITH RECURSIVE days(d) AS (SELECT date('now','+7 hours',?1) UNION ALL SELECT date(d,'+1 day') FROM days WHERE d<date('now','+7 hours')) SELECT days.d,COALESCE(SUM(s.quantity),0),COALESCE(SUM(s.quantity*COALESCE(s.unit_price,s.price)),0) FROM days LEFT JOIN (SELECT quantity,unit_price,price,sale_date,sold_at FROM sales UNION ALL SELECT quantity,unit_price,unit_price,sold_at,sold_at FROM master_sales) s ON date(COALESCE(s.sale_date,s.sold_at))=days.d GROUP BY days.d ORDER BY days.d",[format!("-{} days",days-1)]).await.map_err(|_|db_error())?;let mut out=vec![];while let Some(x)=r.next().await.map_err(|_|db_error())?{out.push(json!({"tanggal":x.get::<String>(0).unwrap_or_default(),"total_pcs":x.get::<i64>(1).unwrap_or(0),"total_rupiah":x.get::<i64>(2).unwrap_or(0)}));}Ok(Json(json!(out)))
}
