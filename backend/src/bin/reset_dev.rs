use std::{env, thread};
use libsql::Builder;

type DynError = Box<dyn std::error::Error + Send + Sync>;

fn main() -> Result<(), DynError> {
    thread::Builder::new()
        .stack_size(8 * 1024 * 1024)
        .spawn(|| {
            tokio::runtime::Builder::new_multi_thread()
                .worker_threads(2)
                .thread_stack_size(8 * 1024 * 1024)
                .enable_all()
                .build()
                .expect("runtime")
                .block_on(reset())
        })?
        .join()
        .map_err(|_| "reset thread failed")?
}

async fn reset() -> Result<(), DynError> {
    dotenvy::dotenv().ok();
    let db = Builder::new_remote(
        env::var("DATABASE_URL")?,
        env::var("DATABASE_TOKEN")?,
    )
    .build()
    .await?;
    let conn = db.connect()?;
    // Hanya data operasional dihapus. Tabel skema tetap ada agar alur aplikasi
    // dimulai dari database kosong tanpa menghilangkan migrasi.
    for table in [
        "app_order_alerts",
        "app_orders",
        "app_batches",
        "notifications",
        "notification_settings",
        "sales",
        "production_batches",
        "custom_orders",
        "master_sales",
        "stock_movements",
        "master_products",
        "master_materials",
    ] {
        conn.execute(&format!("DELETE FROM {table}"), ()).await?;
    }
    conn.execute("DELETE FROM keikaicraft_users", ()).await?;
    println!("Database dev dikosongkan; seluruh tabel operasional tetap dipertahankan.");
    Ok(())
}
