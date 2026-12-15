use crate::{production, master_data, AppState, issue_token};
use axum::{http::{header, HeaderMap}, Router};
use std::sync::Arc;
use tokio::io::{AsyncReadExt,AsyncWriteExt};

#[tokio::test]
async fn production_completion_is_atomic_and_not_repeatable() {
    let file=std::env::temp_dir().join(format!("prod-test-{}.db",rand::random::<u64>()));
    let db=Arc::new(libsql::Builder::new_local(&file).build().await.unwrap());let c=db.connect().unwrap();
    c.execute("CREATE TABLE keikaicraft_users(id TEXT PRIMARY KEY,username TEXT,password_hash TEXT,display_name TEXT,role TEXT)",()).await.unwrap();
    c.execute("INSERT INTO keikaicraft_users VALUES('u','u','x','U','Pemilik')",()).await.unwrap();
    master_data::migrate(&c).await.unwrap();production::migrate(&c).await.unwrap();
    c.execute("INSERT INTO master_materials VALUES('M','Bahan','gram',10,1,100)",()).await.unwrap();
    c.execute("INSERT INTO master_products VALUES('P','Produk','Gelang',1000,1,'{\"M\":2}')",()).await.unwrap();
    let state=AppState{db,jwt_secret:Arc::new("secret-for-test-at-least-32-characters".into()),token_minutes:60};
    let token=issue_token(&state,"u","u").ok().unwrap();let mut headers=HeaderMap::new();headers.insert(header::AUTHORIZATION,format!("Bearer {token}").parse().unwrap());
    let app:Router=production::routes().with_state(state);let l=tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();let addr=l.local_addr().unwrap();let task=tokio::spawn(async move{axum::serve(l,app).await.unwrap()});
    async fn req(addr:std::net::SocketAddr,token:&str,path:&str,body:&str)->String {let mut s=tokio::net::TcpStream::connect(addr).await.unwrap();s.write_all(format!("POST {path} HTTP/1.1\r\nHost: localhost\r\nAuthorization: Bearer {token}\r\nContent-Type: application/json\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{body}",body.len()).as_bytes()).await.unwrap();let mut r=String::new();s.read_to_string(&mut r).await.unwrap();r}
    let r=req(addr,&token,"/api/production/batches",r#"{"product_id":"P","target":3,"started_at":"2025-01-01T00:00:00Z"}"#).await;assert!(r.starts_with("HTTP/1.1 200"),"{r}");let json:serde_json::Value=serde_json::from_str(r.split("\r\n\r\n").nth(1).unwrap()).unwrap();let id=json["id"].as_str().unwrap();let path=format!("/api/production/batches/{id}/status");
    assert!(req(addr,&token,&path,r#"{"status":"in_progress"}"#).await.starts_with("HTTP/1.1 204"));
    assert!(req(addr,&token,&path,r#"{"status":"completed"}"#).await.starts_with("HTTP/1.1 204"));
    assert!(req(addr,&token,&path,r#"{"status":"completed"}"#).await.starts_with("HTTP/1.1 409"));
    let insufficient=req(addr,&token,"/api/production/batches",r#"{"product_id":"P","target":3,"started_at":"2025-01-01T00:00:00Z"}"#).await;
    let v:serde_json::Value=serde_json::from_str(insufficient.split("\r\n\r\n").nth(1).unwrap()).unwrap();
    let path2=format!("/api/production/batches/{}/status",v["id"].as_str().unwrap());
    assert!(req(addr,&token,&path2,r#"{"status":"in_progress"}"#).await.starts_with("HTTP/1.1 204"));
    assert!(req(addr,&token,&path2,r#"{"status":"completed"}"#).await.starts_with("HTTP/1.1 409"));
    let mut r=c.query("SELECT CAST(SUM(quantity) AS REAL) FROM stock_movements WHERE master_material_id='M'",()).await.unwrap();assert_eq!(r.next().await.unwrap().unwrap().get::<f64>(0).unwrap(),-6.0);
    let mut r=c.query("SELECT CAST(SUM(quantity) AS REAL) FROM stock_movements WHERE master_product_id='P'",()).await.unwrap();assert_eq!(r.next().await.unwrap().unwrap().get::<f64>(0).unwrap(),3.0);
    task.abort();drop(c);let _=std::fs::remove_file(file);
}
