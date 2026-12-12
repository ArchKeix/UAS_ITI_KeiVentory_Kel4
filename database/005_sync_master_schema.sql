-- Sync reporting/operational schema with Rust master_* tables.
-- Additive migration: existing operational rows and legacy columns are preserved.
-- Run once; SQLite does not support ADD COLUMN IF NOT EXISTS.

ALTER TABLE master_products ADD COLUMN last_alert_status TEXT NOT NULL DEFAULT 'AMAN';
ALTER TABLE master_materials ADD COLUMN last_alert_status TEXT NOT NULL DEFAULT 'AMAN';

-- Existing operational tables are retained. These aliases bridge legacy column
-- names from 000-004 to names used by this master-schema reporting layer.
ALTER TABLE stock_movements ADD COLUMN master_product_id TEXT REFERENCES master_products(id);
ALTER TABLE stock_movements ADD COLUMN master_material_id TEXT REFERENCES master_materials(id);
ALTER TABLE sales ADD COLUMN unit_price INTEGER NOT NULL DEFAULT 0;
ALTER TABLE sales ADD COLUMN sale_date TEXT;
ALTER TABLE sales ADD COLUMN master_product_id TEXT REFERENCES master_products(id);
ALTER TABLE production_batches ADD COLUMN target_qty INTEGER NOT NULL DEFAULT 0;
ALTER TABLE production_batches ADD COLUMN master_product_id TEXT REFERENCES master_products(id);
ALTER TABLE custom_orders ADD COLUMN deadline TEXT;
ALTER TABLE custom_orders ADD COLUMN is_read INTEGER;
ALTER TABLE notifications ADD COLUMN notif_type TEXT;
ALTER TABLE notifications ADD COLUMN is_read INTEGER NOT NULL DEFAULT 0;

UPDATE sales SET unit_price = price WHERE unit_price = 0 AND price IS NOT NULL;
UPDATE sales SET sale_date = sold_at WHERE sale_date IS NULL;
UPDATE production_batches SET target_qty = target_quantity WHERE target_qty = 0;
UPDATE custom_orders SET deadline = due_at WHERE deadline IS NULL;
UPDATE notifications SET notif_type = type WHERE notif_type IS NULL;
UPDATE notifications SET is_read = read;

CREATE TABLE IF NOT EXISTS notification_settings (
    id INTEGER PRIMARY KEY CHECK (id = 1),
    notif_stok_menipis INTEGER NOT NULL DEFAULT 1,
    notif_stok_habis INTEGER NOT NULL DEFAULT 1,
    notif_tenggat_custom INTEGER NOT NULL DEFAULT 1,
    notif_pengingat_harian INTEGER NOT NULL DEFAULT 0,
    jam_pengingat_harian TEXT DEFAULT '20:00'
);
INSERT OR IGNORE INTO notification_settings (id) VALUES (1);

DROP VIEW IF EXISTS v_dashboard_summary;
CREATE VIEW v_dashboard_summary AS
SELECT
  COALESCE((SELECT SUM(CASE WHEN sm.item_type = 'product' THEN sm.quantity ELSE 0 END)
            FROM stock_movements sm JOIN master_products p ON p.id = sm.master_product_id), 0) AS total_stok_produk,
  (SELECT COUNT(*) FROM master_materials m WHERE
    (m.opening_stock + COALESCE((SELECT SUM(CASE WHEN sm.item_type = 'material' THEN sm.quantity ELSE 0 END)
       FROM stock_movements sm WHERE sm.master_material_id = m.id), 0)) <= m.minimum_stock) AS jumlah_bahan_menipis,
  COALESCE((SELECT SUM(quantity) FROM sales WHERE date(COALESCE(sale_date, sold_at)) = date('now', '+7 hours')), 0) AS penjualan_hari_ini_pcs,
  COALESCE((SELECT SUM(quantity * COALESCE(unit_price, price)) FROM sales WHERE date(COALESCE(sale_date, sold_at)) = date('now', '+7 hours')), 0) AS penjualan_hari_ini_rupiah,
  (SELECT COUNT(*) FROM production_batches WHERE status = 'in_progress') AS produksi_berjalan;

DROP VIEW IF EXISTS v_dashboard_alerts;
CREATE VIEW v_dashboard_alerts AS
SELECT 'low_material_stock' AS alert_type, id AS item_id, name AS title,
       'Stok bahan baku ' || m.name || ' menipis (' || m.opening_stock || ' ' || m.unit || ')' AS detail,
       NULL AS due_at
FROM master_materials m WHERE m.opening_stock <= m.minimum_stock
UNION ALL
SELECT 'custom_order_due', id, customer_name, description, deadline
FROM custom_orders
WHERE status NOT IN ('completed', 'cancelled')
  AND deadline IS NOT NULL AND date(deadline) <= date('now', '+7 hours', '+3 days');

DROP VIEW IF EXISTS v_monitoring_products;
CREATE VIEW v_monitoring_products AS
SELECT p.id, p.name, p.category,
       COALESCE((SELECT SUM(sm.quantity) FROM stock_movements sm
                 WHERE sm.item_type = 'product' AND sm.master_product_id = p.id), 0) AS stok_saat_ini,
       p.minimum_stock AS stok_min, p.price AS harga_jual, NULL AS photo,
       CASE WHEN COALESCE((SELECT SUM(sm.quantity) FROM stock_movements sm
                 WHERE sm.item_type = 'product' AND sm.master_product_id = p.id), 0) <= 0 THEN 'Habis'
            WHEN COALESCE((SELECT SUM(sm.quantity) FROM stock_movements sm
                 WHERE sm.item_type = 'product' AND sm.master_product_id = p.id), 0) <= p.minimum_stock THEN 'Menipis' ELSE 'Aman' END AS status_stok
FROM master_products p;

DROP VIEW IF EXISTS v_monitoring_materials;
CREATE VIEW v_monitoring_materials AS
SELECT m.id, m.name, m.unit,
       m.opening_stock + COALESCE((SELECT SUM(sm.quantity) FROM stock_movements sm
         WHERE sm.item_type = 'material' AND sm.master_material_id = m.id), 0) AS stok_saat_ini,
       m.minimum_stock AS stok_min, m.last_purchase_price AS harga_beli_terakhir,
       CASE WHEN m.opening_stock + COALESCE((SELECT SUM(sm.quantity) FROM stock_movements sm
         WHERE sm.item_type = 'material' AND sm.master_material_id = m.id), 0) <= 0 THEN 'Habis'
            WHEN m.opening_stock + COALESCE((SELECT SUM(sm.quantity) FROM stock_movements sm
         WHERE sm.item_type = 'material' AND sm.master_material_id = m.id), 0) <= m.minimum_stock THEN 'Menipis' ELSE 'Aman' END AS status_stok
FROM master_materials m;

DROP VIEW IF EXISTS v_monitoring_batches;
CREATE VIEW v_monitoring_batches AS
SELECT b.id, b.master_product_id AS product_id, p.name AS product_name,
       p.category AS product_category, b.target_qty AS target_quantity, b.status,
       b.started_at, b.completed_at, b.created_at, b.updated_at
FROM production_batches b
LEFT JOIN master_products p ON p.id = b.master_product_id
ORDER BY CASE b.status WHEN 'in_progress' THEN 1 WHEN 'planned' THEN 2
  WHEN 'completed' THEN 3 WHEN 'cancelled' THEN 4 ELSE 5 END,
  COALESCE(b.started_at, b.created_at) ASC;

DROP VIEW IF EXISTS v_monitoring_custom_orders;
CREATE VIEW v_monitoring_custom_orders AS
SELECT co.id, co.customer_name, co.description, co.quantity, co.price,
       co.deadline AS due_at, co.status, co.batch_id, b.master_product_id AS product_id,
       p.name AS product_name, p.category AS product_category
FROM custom_orders co
LEFT JOIN production_batches b ON b.id = co.batch_id
LEFT JOIN master_products p ON p.id = b.master_product_id
ORDER BY CASE WHEN co.status IN ('completed', 'cancelled') THEN 2 ELSE 1 END,
         co.deadline ASC;

DROP VIEW IF EXISTS v_report_current_stock;
CREATE VIEW v_report_current_stock AS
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
FROM master_materials;
