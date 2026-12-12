-- Dashboard views and queries for SQLite/libSQL (Turso).
-- This migration follows database/000_base_schema.sql, the schema currently
-- available on main. Monetary values are INTEGER (Rupiah).

DROP VIEW IF EXISTS v_dashboard_summary;
CREATE VIEW v_dashboard_summary AS
SELECT
    COALESCE((
        SELECT SUM(current_stock)
        FROM products
        WHERE archived = 0
    ), 0) AS total_stok_produk,
    (
        SELECT COUNT(*)
        FROM materials
        WHERE archived = 0
          AND current_stock <= minimum_stock
    ) AS jumlah_bahan_menipis,
    COALESCE((
        SELECT SUM(quantity)
        FROM sales
        WHERE date(sold_at) = date('now', '+7 hours')
    ), 0) AS penjualan_hari_ini_pcs,
    COALESCE((
        SELECT SUM(quantity * price)
        FROM sales
        WHERE date(sold_at) = date('now', '+7 hours')
    ), 0) AS penjualan_hari_ini_rupiah,
    (
        SELECT COUNT(*)
        FROM production_batches
        WHERE status = 'in_progress'
    ) AS produksi_berjalan;

DROP VIEW IF EXISTS v_dashboard_alerts;
CREATE VIEW v_dashboard_alerts AS
SELECT
    'low_material_stock' AS alert_type,
    m.id AS item_id,
    m.name AS title,
    'Stok bahan baku ' || m.name || ' menipis (' || m.current_stock || ' ' || m.unit || ')' AS detail,
    NULL AS due_at
FROM materials AS m
WHERE m.archived = 0
  AND m.current_stock <= m.minimum_stock
UNION ALL
SELECT
    'custom_order_due' AS alert_type,
    co.id AS item_id,
    co.customer_name AS title,
    co.description AS detail,
    co.due_at AS due_at
FROM custom_orders AS co
WHERE co.status NOT IN ('completed', 'cancelled')
  AND date(co.due_at) <= date('now', '+7 hours', '+3 days');

-- FR-43: parameterized query for the Rust backend.
-- Bind :days to 7 or 30. The result contains one row per calendar date,
-- including dates with no sales, ordered from oldest to newest. Use SQLite
-- named-parameter binding (for example, rusqlite/libsql: :days).
--
-- WITH RECURSIVE calendar(day) AS (
--     SELECT date('now', '+7 hours', '-' || (:days - 1) || ' days')
--     UNION ALL
--     SELECT date(day, '+1 day')
--     FROM calendar
--     WHERE day < date('now', '+7 hours')
-- )
-- SELECT
--     calendar.day AS tanggal,
--     COALESCE(SUM(s.quantity), 0) AS total_pcs,
--     COALESCE(SUM(s.quantity * s.price), 0) AS total_rupiah
-- FROM calendar
-- LEFT JOIN sales AS s
--     ON date(s.sold_at) = calendar.day
-- GROUP BY calendar.day
-- ORDER BY calendar.day;
