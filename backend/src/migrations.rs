//! Satu-satunya sumber skema database aplikasi.
//!
//! Modul ini dijalankan setiap kali backend start dan bersifat idempoten, jadi
//! database baru langsung siap dipakai tanpa menjalankan SQL manual. Skema
//! dalam berkas `database/*.sql` sebelumnya sudah dipindahkan ke sini.
//!
//! Catatan: tabel `sales`, `production_batches`, `custom_orders`, dan
//! `notifications` adalah skema lama yang dipertahankan untuk riwayat/laporan.
//! Foreign key ke tabel `products`/`materials` lama sengaja tidak dibuat karena
//! kode saat ini memakai `master_products`/`master_materials`; kolom baru
//! (`master_product_id`, `target_qty`, `deadline`, dst.) ditambahkan di sini.

use libsql::Connection;

const TABLES: &[&str] = &[
    "CREATE TABLE IF NOT EXISTS sales (id INTEGER PRIMARY KEY, product_id INTEGER, quantity INTEGER NOT NULL CHECK (quantity > 0), price INTEGER NOT NULL DEFAULT 0 CHECK (price >= 0), channel TEXT NOT NULL DEFAULT '', sold_at TEXT NOT NULL, created_at TEXT NOT NULL DEFAULT '', unit_price INTEGER NOT NULL DEFAULT 0, sale_date TEXT, master_product_id TEXT, hpp_satuan INTEGER NOT NULL DEFAULT 0)",
    "CREATE TABLE IF NOT EXISTS production_batches (id INTEGER PRIMARY KEY, product_id INTEGER, target_quantity INTEGER NOT NULL DEFAULT 0, status TEXT NOT NULL DEFAULT 'planned', started_at TEXT, completed_at TEXT, created_at TEXT NOT NULL DEFAULT '', updated_at TEXT NOT NULL DEFAULT '', target_qty INTEGER NOT NULL DEFAULT 0, master_product_id TEXT)",
    "CREATE TABLE IF NOT EXISTS custom_orders (id INTEGER PRIMARY KEY, customer_name TEXT NOT NULL DEFAULT '', description TEXT NOT NULL DEFAULT '', quantity INTEGER NOT NULL DEFAULT 1, price INTEGER NOT NULL DEFAULT 0, due_at TEXT NOT NULL DEFAULT '', status TEXT NOT NULL DEFAULT 'new', batch_id INTEGER, created_at TEXT NOT NULL DEFAULT '', updated_at TEXT NOT NULL DEFAULT '', deadline TEXT, is_read INTEGER)",
    "CREATE TABLE IF NOT EXISTS notifications (id INTEGER PRIMARY KEY, type TEXT NOT NULL, item_id INTEGER, message TEXT NOT NULL DEFAULT '', read INTEGER NOT NULL DEFAULT 0, occurred_at TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL DEFAULT '', notif_type TEXT, is_read INTEGER NOT NULL DEFAULT 0)",
    "CREATE TABLE IF NOT EXISTS notification_settings (id INTEGER PRIMARY KEY CHECK (id = 1), notif_stok_menipis INTEGER NOT NULL DEFAULT 1, notif_stok_habis INTEGER NOT NULL DEFAULT 1, notif_tenggat_custom INTEGER NOT NULL DEFAULT 1, notif_pengingat_harian INTEGER NOT NULL DEFAULT 0, jam_pengingat_harian TEXT DEFAULT '20:00')",
    "INSERT OR IGNORE INTO notification_settings (id) VALUES (1)",
];

/// (tabel, kolom, deklarasi) untuk database yang sudah punya tabel versi lama.
const COLUMNS: &[(&str, &str, &str)] = &[
    ("master_products", "last_alert_status", "TEXT NOT NULL DEFAULT 'AMAN'"),
    ("master_materials", "last_alert_status", "TEXT NOT NULL DEFAULT 'AMAN'"),
    ("sales", "unit_price", "INTEGER NOT NULL DEFAULT 0"),
    ("sales", "sale_date", "TEXT"),
    ("sales", "master_product_id", "TEXT"),
    ("sales", "hpp_satuan", "INTEGER NOT NULL DEFAULT 0"),
    ("production_batches", "target_qty", "INTEGER NOT NULL DEFAULT 0"),
    ("production_batches", "master_product_id", "TEXT"),
    ("custom_orders", "deadline", "TEXT"),
    ("custom_orders", "is_read", "INTEGER"),
    ("notifications", "notif_type", "TEXT"),
    ("notifications", "is_read", "INTEGER NOT NULL DEFAULT 0"),
    ("notifications", "occurred_at", "TEXT NOT NULL DEFAULT ''"),
];

const INDEXES: &[&str] = &[
    "CREATE INDEX IF NOT EXISTS idx_stock_movements_item ON stock_movements (item_type, item_id, occurred_at)",
    "CREATE INDEX IF NOT EXISTS idx_stock_movements_master ON stock_movements (master_product_id, master_material_id)",
    "CREATE INDEX IF NOT EXISTS idx_sales_sold_at ON sales (sold_at)",
    "CREATE INDEX IF NOT EXISTS idx_production_batches_status ON production_batches (status)",
    "CREATE INDEX IF NOT EXISTS idx_custom_orders_due_at ON custom_orders (due_at)",
    "CREATE INDEX IF NOT EXISTS idx_notifications_unread ON notifications (is_read, created_at)",
];

const VIEWS: &[&str] = &[
    "DROP VIEW IF EXISTS v_dashboard_summary",
    r#"CREATE VIEW v_dashboard_summary AS
SELECT
  COALESCE((SELECT SUM(CASE WHEN sm.item_type = 'product' THEN sm.quantity ELSE 0 END)
            FROM stock_movements sm JOIN master_products p ON p.id = sm.master_product_id), 0) AS total_stok_produk,
  (SELECT COUNT(*) FROM master_materials m WHERE
    (m.opening_stock + COALESCE((SELECT SUM(CASE WHEN sm.item_type = 'material' THEN sm.quantity ELSE 0 END)
       FROM stock_movements sm WHERE sm.master_material_id = m.id), 0)) <= m.minimum_stock) AS jumlah_bahan_menipis,
  COALESCE((SELECT SUM(quantity) FROM sales WHERE date(COALESCE(sale_date, sold_at)) = date('now', '+7 hours')), 0) AS penjualan_hari_ini_pcs,
  COALESCE((SELECT SUM(quantity * CASE WHEN COALESCE(unit_price, 0) > 0 THEN unit_price ELSE price END)
            FROM sales WHERE date(COALESCE(sale_date, sold_at)) = date('now', '+7 hours')), 0) AS penjualan_hari_ini_rupiah,
  (SELECT COUNT(*) FROM production_batches WHERE status = 'in_progress') AS produksi_berjalan"#,
    "DROP VIEW IF EXISTS v_dashboard_alerts",
    r#"CREATE VIEW v_dashboard_alerts AS
SELECT 'low_material_stock' AS alert_type, m.id AS item_id, m.name AS title,
       'Stok bahan baku ' || m.name || ' menipis' AS detail, NULL AS due_at
FROM master_materials m
WHERE (m.opening_stock + COALESCE((SELECT SUM(sm.quantity) FROM stock_movements sm
         WHERE sm.item_type = 'material' AND sm.master_material_id = m.id), 0)) <= m.minimum_stock
UNION ALL
SELECT 'custom_order_due', co.id, co.customer_name, co.description, co.deadline
FROM custom_orders co
WHERE co.status NOT IN ('completed', 'cancelled')
  AND co.deadline IS NOT NULL AND date(co.deadline) <= date('now', '+7 hours', '+3 days')"#,
    "DROP VIEW IF EXISTS v_monitoring_products",
    r#"CREATE VIEW v_monitoring_products AS
SELECT p.id, p.name, p.category,
       COALESCE((SELECT SUM(sm.quantity) FROM stock_movements sm
                 WHERE sm.item_type = 'product' AND sm.master_product_id = p.id), 0) AS stok_saat_ini,
       p.minimum_stock AS stok_min, p.price AS harga_jual, NULL AS photo,
       CASE WHEN COALESCE((SELECT SUM(sm.quantity) FROM stock_movements sm
                 WHERE sm.item_type = 'product' AND sm.master_product_id = p.id), 0) <= 0 THEN 'Habis'
            WHEN COALESCE((SELECT SUM(sm.quantity) FROM stock_movements sm
                 WHERE sm.item_type = 'product' AND sm.master_product_id = p.id), 0) <= p.minimum_stock THEN 'Menipis'
            ELSE 'Aman' END AS status_stok
FROM master_products p"#,
    "DROP VIEW IF EXISTS v_monitoring_materials",
    r#"CREATE VIEW v_monitoring_materials AS
SELECT m.id, m.name, m.unit,
       m.opening_stock + COALESCE((SELECT SUM(sm.quantity) FROM stock_movements sm
         WHERE sm.item_type = 'material' AND sm.master_material_id = m.id), 0) AS stok_saat_ini,
       m.minimum_stock AS stok_min, m.last_purchase_price AS harga_beli_terakhir,
       CASE WHEN m.opening_stock + COALESCE((SELECT SUM(sm.quantity) FROM stock_movements sm
         WHERE sm.item_type = 'material' AND sm.master_material_id = m.id), 0) <= 0 THEN 'Habis'
            WHEN m.opening_stock + COALESCE((SELECT SUM(sm.quantity) FROM stock_movements sm
         WHERE sm.item_type = 'material' AND sm.master_material_id = m.id), 0) <= m.minimum_stock THEN 'Menipis'
            ELSE 'Aman' END AS status_stok
FROM master_materials m"#,
    "DROP VIEW IF EXISTS v_monitoring_batches",
    r#"CREATE VIEW v_monitoring_batches AS
SELECT b.id, b.master_product_id AS product_id, p.name AS product_name,
       p.category AS product_category, b.target_qty AS target_quantity, b.status,
       b.started_at, b.completed_at, b.created_at, b.updated_at
FROM production_batches b
LEFT JOIN master_products p ON p.id = b.master_product_id
ORDER BY CASE b.status WHEN 'in_progress' THEN 1 WHEN 'planned' THEN 2
  WHEN 'completed' THEN 3 WHEN 'cancelled' THEN 4 ELSE 5 END,
  COALESCE(b.started_at, b.created_at) ASC"#,
    "DROP VIEW IF EXISTS v_report_current_stock",
    r#"CREATE VIEW v_report_current_stock AS
SELECT 'product' AS item_type, id AS item_id, name, category, 'pcs' AS unit,
       COALESCE((SELECT SUM(sm.quantity) FROM stock_movements sm
         WHERE sm.item_type = 'product' AND sm.master_product_id = master_products.id), 0) AS stok_saat_ini,
       price AS harga_satuan,
       COALESCE((SELECT SUM(sm.quantity) FROM stock_movements sm
         WHERE sm.item_type = 'product' AND sm.master_product_id = master_products.id), 0) * price AS nilai_total_aset_stok
FROM master_products
UNION ALL
SELECT 'material', id, name, NULL, unit, opening_stock, last_purchase_price,
       opening_stock * last_purchase_price
FROM master_materials"#,
    "DROP VIEW IF EXISTS v_monitoring_custom_orders",
    r#"CREATE VIEW v_monitoring_custom_orders AS
SELECT co.id, co.customer_name, co.description, co.quantity, co.price,
       co.deadline AS due_at, co.status, co.batch_id,
       b.master_product_id AS product_id,
       p.name AS product_name, p.category AS product_category
FROM custom_orders co
LEFT JOIN production_batches b ON b.id = co.batch_id
LEFT JOIN master_products p ON p.id = b.master_product_id
ORDER BY CASE WHEN co.status IN ('completed', 'cancelled') THEN 2 ELSE 1 END,
         co.deadline ASC"#,
];

pub async fn migrate(conn: &Connection) -> Result<(), libsql::Error> {
    for statement in TABLES {
        conn.execute(statement, ()).await?;
    }
    for (table, column, kind) in COLUMNS {
        ensure_column(conn, table, column, kind).await?;
    }
    // Isi kolom turunan untuk database lama tanpa menghapus data.
    conn.execute(
        "UPDATE sales SET unit_price = price WHERE COALESCE(unit_price, 0) = 0 AND price IS NOT NULL",
        (),
    )
    .await?;
    conn.execute(
        "UPDATE sales SET sale_date = sold_at WHERE sale_date IS NULL",
        (),
    )
    .await?;
    conn.execute(
        "UPDATE production_batches SET target_qty = target_quantity WHERE COALESCE(target_qty, 0) = 0",
        (),
    )
    .await?;
    conn.execute(
        "UPDATE custom_orders SET deadline = due_at WHERE deadline IS NULL",
        (),
    )
    .await?;
    conn.execute(
        "UPDATE notifications SET notif_type = type WHERE notif_type IS NULL",
        (),
    )
    .await?;
    conn.execute("UPDATE notifications SET is_read = read WHERE is_read = 0", ())
        .await?;
    for statement in INDEXES {
        conn.execute(statement, ()).await?;
    }
    for statement in VIEWS {
        conn.execute(statement, ()).await?;
    }
    Ok(())
}

async fn ensure_column(
    conn: &Connection,
    table: &str,
    column: &str,
    kind: &str,
) -> Result<(), libsql::Error> {
    let mut rows = conn
        .query(
            &format!(
                "SELECT name FROM pragma_table_info('{table}') WHERE lower(name) = lower('{column}')"
            ),
            (),
        )
        .await?;
    let exists = rows.next().await?.is_some();
    drop(rows);
    if !exists {
        conn.execute(&format!("ALTER TABLE {table} ADD COLUMN {column} {kind}"), ())
            .await?;
    }
    Ok(())
}
