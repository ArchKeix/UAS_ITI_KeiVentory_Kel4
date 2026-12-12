use argon2::{password_hash::{rand_core::OsRng, PasswordHasher, SaltString}, Argon2};
use libsql::Builder;

fn main() -> Result<(), Box<dyn std::error::Error + Send + Sync>> {
    std::thread::Builder::new().stack_size(8 * 1024 * 1024).spawn(|| {
        tokio::runtime::Builder::new_current_thread().enable_all().build()?.block_on(seed())
    })?.join().map_err(|_| "Seed thread failed")?
}

async fn seed() -> Result<(), Box<dyn std::error::Error + Send + Sync>> {
    dotenvy::dotenv().ok();
    let args: Vec<String> = std::env::args().collect();
    if args.len() != 3 { return Err("Usage: cargo run --bin seed-admin -- <username> <password>".into()); }
    let url = std::env::var("DATABASE_URL")?;
    let token = std::env::var("DATABASE_TOKEN")?;
    let db = Builder::new_remote(url, token).build().await?;
    let conn = db.connect()?;
    conn.execute("CREATE TABLE IF NOT EXISTS keikaicraft_users (id TEXT PRIMARY KEY, username TEXT NOT NULL UNIQUE, password_hash TEXT NOT NULL, display_name TEXT NOT NULL, role TEXT NOT NULL DEFAULT 'Pemilik')", ()).await?;
    let salt = SaltString::generate(&mut OsRng);
    let hash = Argon2::default().hash_password(args[2].as_bytes(), &salt).map_err(|e| e.to_string())?.to_string();
    let id = uuid();
    conn.execute("INSERT INTO keikaicraft_users (id, username, password_hash, display_name, role) VALUES (?1, ?2, ?3, ?4, 'Pemilik') ON CONFLICT(username) DO UPDATE SET password_hash = excluded.password_hash", (id.as_str(), args[1].as_str(), hash.as_str(), args[1].as_str())).await?;
    println!("Akun pemilik berhasil dibuat/diperbarui.");
    Ok(())
}
fn uuid() -> String { format!("usr-{}-{}", std::process::id(), std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos()) }
