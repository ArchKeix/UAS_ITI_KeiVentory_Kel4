use libsql::Builder;
fn main() -> Result<(), Box<dyn std::error::Error + Send + Sync>> {
 std::thread::Builder::new().stack_size(8 * 1024 * 1024).spawn(|| {
  tokio::runtime::Builder::new_current_thread().enable_all().build()?.block_on(inspect())
 })?.join().map_err(|_| "Inspect thread failed")?
}
async fn inspect() -> Result<(), Box<dyn std::error::Error + Send + Sync>> {
 dotenvy::dotenv().ok();
 let db=Builder::new_remote(std::env::var("DATABASE_URL")?,std::env::var("DATABASE_TOKEN")?).build().await?;
 let conn=db.connect()?;
 let mut rows=conn.query("SELECT name, sql FROM sqlite_master WHERE type='table'",()).await?;
 while let Some(row)=rows.next().await? { let name:String=row.get(0)?; let sql:String=row.get(1)?; println!("{name}: {sql}"); }
 Ok(())
}
