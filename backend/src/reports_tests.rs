//! Uji integrasi jalur laporan/dashboard/monitoring/notifikasi di atas database
//! lokal yang dimigrasikan penuh (tabel + view), termasuk perhitungan HPP.

use crate::{dashboard, master_data, migrations, monitoring, notifications, production, reports, AppState, issue_token};
use axum::{http::{header, HeaderMap}, Router};
use std::sync::Arc;
use tokio::io::{AsyncReadExt, AsyncWriteExt};

async fn req(addr: std::net::SocketAddr, token: &str, method: &str, path: &str, body: &str) -> String {
    let mut s = tokio::net::TcpStream::connect(addr).await.unwrap();
    let payload = if body.is_empty() { String::new() } else { body.to_string() };
    let request = format!(
        "{method} {path} HTTP/1.1\r\nHost: localhost\r\nAuthorization: Bearer {token}\r\nContent-Type: application/json\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{payload}",
        payload.len()
    );
    s.write_all(request.as_bytes()).await.unwrap();
    let mut r = String::new();
    s.read_to_string(&mut r).await.unwrap();
    r
}

fn json_of(response: &str) -> serde_json::Value {
    let body = response.split("\r\n\r\n").nth(1).unwrap_or("null");
    serde_json::from_str(body).unwrap_or(serde_json::Value::Null)
}

#[tokio::test]
async fn reports_dashboard_and_notifications_are_consistent() {
    let file = std::env::temp_dir().join(format!("reports-test-{}.db", rand::random::<u64>()));
    let db = Arc::new(libsql::Builder::new_local(&file).build().await.unwrap());
    let c = db.connect().unwrap();
    c.execute("CREATE TABLE keikaicraft_users(id TEXT PRIMARY KEY,username TEXT,password_hash TEXT,display_name TEXT,role TEXT)",()).await.unwrap();
    c.execute("INSERT INTO keikaicraft_users VALUES('u','u','x','U','Pemilik')",()).await.unwrap();
    master_data::migrate(&c).await.unwrap();
    production::migrate(&c).await.unwrap();
    migrations::migrate(&c).await.unwrap();
    // Migrasi harus aman dijalankan dua kali.
    migrations::migrate(&c).await.unwrap();
    c.execute("INSERT INTO master_materials VALUES('M','Bahan','gram',10,1,3000,'AMAN')",()).await.unwrap();
    c.execute("INSERT INTO master_products VALUES('P','Produk','Gelang',25000,1,'{\"M\":2}','AMAN')",()).await.unwrap();

    let state = AppState { db: db.clone(), jwt_secret: Arc::new("secret-for-test-at-least-32-characters".into()), token_minutes: 60 };
    let token = issue_token(&state, "u", "u").ok().unwrap();
    let _headers: HeaderMap = HeaderMap::new();
    let _ = header::AUTHORIZATION;
    let app: Router = master_data::routes()
        .merge(production::routes())
        .merge(reports::routes())
        .merge(dashboard::routes())
        .merge(monitoring::routes())
        .merge(notifications::routes())
        .with_state(state);
    let l = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = l.local_addr().unwrap();
    let task = tokio::spawn(async move { axum::serve(l, app).await.unwrap() });
    let now = chrono::Utc::now();

    let today = now.date_naive();
    let start = (today - chrono::Duration::days(1)).format("%Y-%m-%d").to_string();
    let end = (today + chrono::Duration::days(1)).format("%Y-%m-%d").to_string();
    let period = format!("start_date={start}&end_date={end}");

    // 1. Bahan masuk 5 (10 -> 15) pada periode laporan.
    let arrived_at = now.to_rfc3339();
    let purchase = format!(r#"{{"item_id":"M","item_type":"Bahan Baku","action":"bahanMasuk","quantity":5,"reason":"beli","occurred_at":"{arrived_at}"}}"#);
    let r = req(addr, &token, "POST", "/api/stock-movements", &purchase).await;
    assert!(r.starts_with("HTTP/1.1 200"), "{r}");

    // 2. Produksi 3 pcs: bahan 15 - 6 = 9, produk 0 -> 3.
    let r = req(addr, &token, "POST", "/api/production/batches", r#"{"product_id":"P","target":3,"started_at":"2025-01-01T00:00:00Z"}"#).await;
    let batch = json_of(&r);
    let batch_id = batch["id"].as_str().unwrap().to_string();
    let path = format!("/api/production/batches/{batch_id}/status");
    assert!(req(addr, &token, "POST", &path, r#"{"status":"in_progress"}"#).await.starts_with("HTTP/1.1 204"));
    assert!(req(addr, &token, "POST", &path, r#"{"status":"completed"}"#).await.starts_with("HTTP/1.1 204"));

    // 3. Penjualan 2 pcs x Rp25.000 (produk 3 -> 1).
    let sold_at = now.to_rfc3339();
    let sale = format!(r#"{{"item_id":"P","item_type":"Produk","action":"penjualan","quantity":2,"reason":"Shopee","occurred_at":"{sold_at}","sale_price":25000,"sale_channel":"Shopee"}}"#);
    let r = req(addr, &token, "POST", "/api/stock-movements", &sale).await;
    assert!(r.starts_with("HTTP/1.1 200"), "{r}");

    // 4. Monitoring membaca stok hasil transaksi di atas.
    let stocks = json_of(&req(addr, &token, "GET", "/api/monitoring/stocks", "").await);
    assert_eq!(stocks["products"][0]["stok_saat_ini"].as_f64().unwrap(), 1.0, "{stocks}");
    assert_eq!(stocks["materials"][0]["stok_saat_ini"].as_f64().unwrap(), 9.0, "{stocks}");

    // 5. Laporan penjualan: omzet 50.000, HPP 2 x (2 x 3.000), laba 38.000.
    let sales = json_of(&req(addr, &token, "GET", &format!("/api/reports/sales?{period}"), "").await);
    assert_eq!(sales["total_pcs"], 2, "{sales}");
    assert_eq!(sales["total_omzet"], 50000, "{sales}");
    assert_eq!(sales["total_hpp"], 12000, "{sales}");
    assert_eq!(sales["estimasi_laba_kotor"], 38000, "{sales}");
    assert_eq!(sales["best_sellers"][0]["name"], "Produk", "{sales}");

    // 6. Laporan bahan: pembelian 5, pemakaian produksi 6.
    let materials = json_of(&req(addr, &token, "GET", &format!("/api/reports/materials?{period}"), "").await);
    assert_eq!(materials[0]["total_pembelian"].as_f64().unwrap(), 5.0, "{materials}");
    assert_eq!(materials[0]["total_pemakaian_produksi"].as_f64().unwrap(), 6.0, "{materials}");

    // 7. Laporan produksi dan stok.
    let productions = json_of(&req(addr, &token, "GET", &format!("/api/reports/productions?{period}"), "").await);
    assert_eq!(productions[0]["jumlah_batch_selesai"], 1, "{productions}");
    assert_eq!(productions[0]["total_unit_dihasilkan"], 3, "{productions}");
    let stock = json_of(&req(addr, &token, "GET", "/api/reports/stock", "").await);
    let product_row = stock.as_array().unwrap().iter().find(|row| row["item_type"] == "product").unwrap();
    assert_eq!(product_row["stok_saat_ini"].as_f64().unwrap(), 1.0, "{stock}");
    assert_eq!(product_row["nilai_total_aset_stok"].as_f64().unwrap(), 25000.0, "{stock}");

    // 8. Dashboard memakai angka yang sama.
    let summary = json_of(&req(addr, &token, "GET", "/api/dashboard/summary", "").await);
    assert_eq!(summary["total_stok_produk"].as_f64().unwrap(), 1.0, "{summary}");
    assert_eq!(summary["penjualan_hari_ini_pcs"], 2, "{summary}");
    assert_eq!(summary["penjualan_hari_ini_rupiah"], 50000, "{summary}");
    assert_eq!(summary["produksi_berjalan"], 0, "{summary}");
    let trend = json_of(&req(addr, &token, "GET", "/api/dashboard/sales-trend?days=7", "").await);
    let trend: Vec<serde_json::Value> = trend.as_array().unwrap().clone();
    assert_eq!(trend.len(), 7, "{trend:?}");
    let last = trend.last().unwrap();
    assert_eq!(last["total_pcs"], 2, "{last}");

    // 9. Notifikasi: stok produk 1 <= minimum 1 -> menipis; status baca persist.
    let created = json_of(&req(addr, &token, "POST", "/api/notifications/check-alerts", "").await);
    assert!(created["created"].as_i64().unwrap() >= 1, "{created}");
    let list = json_of(&req(addr, &token, "GET", "/api/notifications", "").await);
    assert!(list["notifications"].as_array().unwrap().iter().any(|n| n["type"] == "product_menipis"), "{list}");
    assert_eq!(list["unread_count"], 1, "{list}");
    assert!(req(addr, &token, "POST", "/api/notifications/read", r#"{"all":true}"#).await.starts_with("HTTP/1.1 204"));
    let list = json_of(&req(addr, &token, "GET", "/api/notifications", "").await);
    assert_eq!(list["unread_count"], 0, "{list}");
    // Pemeriksaan kedua tidak menggandakan notifikasi untuk status yang sama.
    let again = json_of(&req(addr, &token, "POST", "/api/notifications/check-alerts", "").await);
    assert_eq!(again["created"], 0, "{again}");

    // 10. Pengaturan notifikasi tersimpan.
    let settings = json_of(&req(addr, &token, "GET", "/api/notifications/settings", "").await);
    assert_eq!(settings["notif_stok_menipis"], true, "{settings}");
    assert!(req(addr, &token, "POST", "/api/notifications/settings", r#"{"notif_stok_menipis":false,"notif_stok_habis":true,"notif_tenggat_custom":true,"notif_pengingat_harian":true,"jam_pengingat_harian":"19:30"}"#).await.starts_with("HTTP/1.1 204"));
    let settings = json_of(&req(addr, &token, "GET", "/api/notifications/settings", "").await);
    assert_eq!(settings["notif_stok_menipis"], false, "{settings}");
    assert_eq!(settings["jam_pengingat_harian"], "19:30", "{settings}");

    task.abort();
    drop(c);
    let _ = std::fs::remove_file(file);
}
