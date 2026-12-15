use crate::{authorized_user, connection, db_error, ApiError, ApiResult, AppState};
use axum::{extract::{Path, State}, http::{HeaderMap, StatusCode}, routing::{get, post}, Json, Router};
use libsql::{params, TransactionBehavior};
use serde::Deserialize;
use serde_json::{json, Value};
use std::collections::BTreeMap;

pub async fn migrate(c: &libsql::Connection) -> Result<(), libsql::Error> {
    c.execute("CREATE TABLE IF NOT EXISTS app_batches (id TEXT PRIMARY KEY, product_id TEXT NOT NULL REFERENCES master_products(id), target INTEGER NOT NULL CHECK(target>0), status TEXT NOT NULL CHECK(status IN ('planned','in_progress','completed','cancelled')), started_at TEXT NOT NULL, completed_at TEXT, created_at TEXT NOT NULL)", ()).await?;
    c.execute("CREATE TABLE IF NOT EXISTS app_orders (id TEXT PRIMARY KEY, customer TEXT NOT NULL, description TEXT NOT NULL, quantity INTEGER NOT NULL CHECK(quantity>0), price INTEGER NOT NULL CHECK(price>=0), deadline TEXT NOT NULL, status TEXT NOT NULL, batch_id TEXT REFERENCES app_batches(id), created_at TEXT NOT NULL)", ()).await?;
    c.execute("CREATE TABLE IF NOT EXISTS app_order_alerts (order_id TEXT NOT NULL REFERENCES app_orders(id), alert_date TEXT NOT NULL, PRIMARY KEY(order_id,alert_date))", ()).await?;
    c.execute("CREATE UNIQUE INDEX IF NOT EXISTS idx_app_orders_batch ON app_orders(batch_id) WHERE batch_id IS NOT NULL", ()).await?;
    Ok(())
}

pub fn routes() -> Router<AppState> {
    Router::new().route("/api/production/batches", get(batches).post(create_batch))
        .route("/api/production/batches/:id/status", post(batch_status))
        .route("/api/production/orders", get(orders).post(create_order))
        .route("/api/production/orders/:id/status", post(order_status))
}
fn invalid() -> ApiError { ApiError(StatusCode::BAD_REQUEST,"Data produksi tidak valid.") }
fn conflict(msg: &'static str) -> ApiError { ApiError(StatusCode::CONFLICT,msg) }
fn id(prefix: &str) -> String { format!("{prefix}-{:016x}",rand::random::<u64>()) }
fn date_valid(s:&str) -> bool { chrono::DateTime::parse_from_rfc3339(s).is_ok() }

#[derive(Deserialize)]
struct NewBatch { product_id:String, target:i64, started_at:String, order_id:Option<String> }
#[derive(Deserialize)]
struct NewOrder { customer:String, description:String, quantity:i64, price:i64, deadline:String }
#[derive(Deserialize)]
struct Status { status:String }

pub(crate) async fn batches(State(s):State<AppState>, h:HeaderMap) -> ApiResult<Json<Value>> {
    authorized_user(&s,&h).await?; let c=connection(&s).await?;
    let mut r=c.query("SELECT b.id,b.product_id,p.name,b.target,b.status,b.started_at,b.completed_at,(SELECT id FROM app_orders WHERE batch_id=b.id LIMIT 1) FROM app_batches b JOIN master_products p ON p.id=b.product_id ORDER BY b.created_at DESC,b.id DESC",()).await.map_err(|_|db_error())?;
    let mut out=Vec::new(); while let Some(x)=r.next().await.map_err(|_|db_error())? {out.push(json!({"id":x.get::<String>(0).map_err(|_|db_error())?,"product_id":x.get::<String>(1).map_err(|_|db_error())?,"product_name":x.get::<String>(2).map_err(|_|db_error())?,"target":x.get::<i64>(3).map_err(|_|db_error())?,"status":x.get::<String>(4).map_err(|_|db_error())?,"started_at":x.get::<String>(5).map_err(|_|db_error())?,"completed_at":x.get::<Option<String>>(6).map_err(|_|db_error())?,"order_id":x.get::<Option<String>>(7).map_err(|_|db_error())?}));} Ok(Json(json!(out)))
}
async fn create_batch(State(s):State<AppState>,h:HeaderMap,Json(q):Json<NewBatch>) -> ApiResult<Json<Value>> {
    authorized_user(&s,&h).await?; if q.target<=0 || !date_valid(&q.started_at) { return Err(invalid()); }
    let c=connection(&s).await?; let tx=c.transaction_with_behavior(TransactionBehavior::Immediate).await.map_err(|_|db_error())?;
    let mut r=tx.query("SELECT 1 FROM master_products WHERE id=?1",[q.product_id.as_str()]).await.map_err(|_|db_error())?; if r.next().await.map_err(|_|db_error())?.is_none(){return Err(invalid())} drop(r);
    let key=id("BATCH"); let now=chrono::Utc::now().to_rfc3339();
    tx.execute("INSERT INTO app_batches(id,product_id,target,status,started_at,created_at) VALUES(?1,?2,?3,'planned',?4,?5)",params![key.as_str(),q.product_id.as_str(),q.target,q.started_at.as_str(),now.as_str()]).await.map_err(|_|db_error())?;
    if let Some(order)=q.order_id { if tx.execute("UPDATE app_orders SET batch_id=?1 WHERE id=?2 AND batch_id IS NULL",(key.as_str(),order.as_str())).await.map_err(|_|db_error())?!=1 { return Err(conflict("Pesanan tidak ditemukan atau sudah memiliki batch.")); } }
    tx.commit().await.map_err(|_|db_error())?; Ok(Json(json!({"id":key})))
}
pub(crate) async fn orders(State(s):State<AppState>,h:HeaderMap)->ApiResult<Json<Value>> {
    authorized_user(&s,&h).await?;let c=connection(&s).await?;let mut r=c.query("SELECT id,customer,description,quantity,price,deadline,status,batch_id FROM app_orders ORDER BY created_at DESC,id DESC",()).await.map_err(|_|db_error())?;let mut a=vec![];while let Some(x)=r.next().await.map_err(|_|db_error())? {a.push(json!({"id":x.get::<String>(0).map_err(|_|db_error())?,"customer":x.get::<String>(1).map_err(|_|db_error())?,"description":x.get::<String>(2).map_err(|_|db_error())?,"quantity":x.get::<i64>(3).map_err(|_|db_error())?,"price":x.get::<i64>(4).map_err(|_|db_error())?,"deadline":x.get::<String>(5).map_err(|_|db_error())?,"status":x.get::<String>(6).map_err(|_|db_error())?,"batch_id":x.get::<Option<String>>(7).map_err(|_|db_error())?}));} Ok(Json(json!(a)))
}
async fn create_order(State(s):State<AppState>,h:HeaderMap,Json(q):Json<NewOrder>)->ApiResult<Json<Value>> {
    authorized_user(&s,&h).await?; if q.customer.trim().is_empty()||q.customer.len()>200||q.description.trim().is_empty()||q.description.len()>1000||q.quantity<=0||q.price<0||!date_valid(&q.deadline){return Err(invalid())} let c=connection(&s).await?;let key=id("ORDER");c.execute("INSERT INTO app_orders(id,customer,description,quantity,price,deadline,status,created_at) VALUES(?1,?2,?3,?4,?5,?6,'new',?7)",params![key.as_str(),q.customer.trim(),q.description.trim(),q.quantity,q.price,q.deadline.as_str(),chrono::Utc::now().to_rfc3339()]).await.map_err(|_|db_error())?;Ok(Json(json!({"id":key})))
}
async fn order_status(State(s):State<AppState>,h:HeaderMap,Path(id):Path<String>,Json(q):Json<Status>)->ApiResult<StatusCode>{authorized_user(&s,&h).await?;if !["new","in_progress","ready","completed","cancelled"].contains(&q.status.as_str()){return Err(invalid())}let c=connection(&s).await?;if c.execute("UPDATE app_orders SET status=?1 WHERE id=?2",(q.status.as_str(),id.as_str())).await.map_err(|_|db_error())?==0{return Err(ApiError(StatusCode::NOT_FOUND,"Pesanan tidak ditemukan."))}Ok(StatusCode::NO_CONTENT)}
async fn batch_status(State(s):State<AppState>,h:HeaderMap,Path(batch):Path<String>,Json(q):Json<Status>)->ApiResult<StatusCode>{
    let (claims,_,_)=authorized_user(&s,&h).await?;let c=connection(&s).await?;let tx=c.transaction_with_behavior(TransactionBehavior::Immediate).await.map_err(|_|db_error())?;
    let mut rows=tx.query("SELECT b.product_id,b.target,b.status,p.recipe FROM app_batches b JOIN master_products p ON p.id=b.product_id WHERE b.id=?1",[batch.as_str()]).await.map_err(|_|db_error())?;
    let row=rows.next().await.map_err(|_|db_error())?.ok_or(ApiError(StatusCode::NOT_FOUND,"Batch tidak ditemukan."))?;
    let product:String=row.get(0).map_err(|_|db_error())?;let target:i64=row.get(1).map_err(|_|db_error())?;let current:String=row.get(2).map_err(|_|db_error())?;let recipe:String=row.get(3).map_err(|_|db_error())?;drop(rows);
    if !matches!((current.as_str(),q.status.as_str()),("planned","in_progress")|("planned","cancelled")|("in_progress","cancelled")|("in_progress","completed")){return Err(conflict("Perubahan status batch tidak valid."))}
    if q.status=="completed" {
        let recipe:BTreeMap<String,f64>=serde_json::from_str(&recipe).map_err(|_|db_error())?;
        if recipe.is_empty() { return Err(conflict("Produk belum memiliki resep bahan.")); }
        let now=chrono::Utc::now().to_rfc3339();
        for (material,per_unit) in recipe {
            let amount=per_unit*target as f64;if !amount.is_finite()||amount<=0.0{return Err(invalid())}
            let mut r=tx.query("SELECT CAST(opening_stock + COALESCE((SELECT SUM(quantity) FROM stock_movements WHERE item_type='material' AND master_material_id=m.id),0) AS REAL) FROM master_materials m WHERE id=?1",[material.as_str()]).await.map_err(|_|db_error())?;
            let before:f64=r.next().await.map_err(|_|db_error())?.ok_or(conflict("Bahan resep tidak ditemukan."))?.get(0).map_err(|_|db_error())?;drop(r);if before<amount{return Err(conflict("Stok bahan tidak mencukupi."))}
            let key=id("TRX");tx.execute("INSERT INTO stock_movements(item_id,item_type,movement_type,quantity,note,occurred_at,created_at,master_material_id,entry_id,action,entry_quantity,stock_before,stock_after,user_id) VALUES(0,'material','production',?1,?2,?3,?3,?4,?5,'bahanKeluar',?6,?7,?8,?9)",params![-amount,format!("Produksi {batch}"),now.as_str(),material.as_str(),key.as_str(),amount,before,before-amount,claims.sub.as_str()]).await.map_err(|_|db_error())?;
        }
        let mut r=tx.query("SELECT CAST(COALESCE(SUM(quantity),0) AS REAL) FROM stock_movements WHERE item_type='product' AND master_product_id=?1",[product.as_str()]).await.map_err(|_|db_error())?;let before:f64=r.next().await.map_err(|_|db_error())?.ok_or_else(db_error)?.get(0).map_err(|_|db_error())?;drop(r);
        let key=id("TRX");tx.execute("INSERT INTO stock_movements(item_id,item_type,movement_type,quantity,note,occurred_at,created_at,master_product_id,entry_id,action,entry_quantity,stock_before,stock_after,user_id) VALUES(0,'product','production',?1,?2,?3,?3,?4,?5,'stockOpname',?6,?7,?8,?9)",params![target,format!("Produksi {batch}"),now.as_str(),product.as_str(),key.as_str(),before+target as f64,before,before+target as f64,claims.sub.as_str()]).await.map_err(|_|db_error())?;
        tx.execute("UPDATE app_orders SET status='ready' WHERE batch_id=?1 AND status NOT IN ('cancelled','completed')",[batch.as_str()]).await.map_err(|_|db_error())?;
    }
    tx.execute("UPDATE app_batches SET status=?1,completed_at=CASE WHEN ?1='completed' THEN ?2 ELSE NULL END WHERE id=?3",(q.status.as_str(),chrono::Utc::now().to_rfc3339(),batch.as_str())).await.map_err(|_|db_error())?;tx.commit().await.map_err(|_|db_error())?;Ok(StatusCode::NO_CONTENT)
}
