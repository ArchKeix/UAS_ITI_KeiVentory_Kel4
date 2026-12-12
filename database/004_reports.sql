-- Reporting views and parameterized queries for SQLite/libSQL (Turso).
-- Dates passed by the backend must be ISO dates (YYYY-MM-DD); all monetary
-- and quantity values are INTEGER.

DROP VIEW IF EXISTS v_report_current_stock;
CREATE VIEW v_report_current_stock AS
SELECT
    'product' AS item_type,
    p.id AS item_id,
    p.name,
    p.category,
    'pcs' AS unit,
    p.current_stock AS stok_saat_ini,
    p.selling_price AS harga_satuan,
    p.current_stock * p.selling_price AS nilai_total_aset_stok
FROM products AS p
WHERE p.archived = 0
UNION ALL
SELECT
    'material' AS item_type,
    m.id AS item_id,
    m.name,
    NULL AS category,
    m.unit,
    m.current_stock,
    COALESCE(m.last_purchase_price, 0),
    m.current_stock * COALESCE(m.last_purchase_price, 0)
FROM materials AS m
WHERE m.archived = 0;

-- FR-71a: bind :start_date and :end_date (inclusive, YYYY-MM-DD).
-- SELECT COUNT(*) AS jumlah_transaksi,
--        COALESCE(SUM(s.quantity), 0) AS total_pcs,
--        COALESCE(SUM(s.quantity * s.price), 0) AS total_omzet_rupiah
-- FROM sales AS s
-- WHERE date(s.sold_at) BETWEEN date(:start_date) AND date(:end_date);

-- FR-71b: sales grouped by product category.
-- SELECT p.category,
--        COALESCE(SUM(s.quantity), 0) AS total_pcs,
--        COALESCE(SUM(s.quantity * s.price), 0) AS total_omzet_rupiah
-- FROM sales AS s
-- JOIN products AS p ON p.id = s.product_id
-- WHERE date(s.sold_at) BETWEEN date(:start_date) AND date(:end_date)
-- GROUP BY p.category
-- ORDER BY total_pcs DESC, p.category;

-- FR-71c: best-selling products, highest quantity first.
-- SELECT p.id AS product_id, p.name, p.category,
--        COALESCE(SUM(s.quantity), 0) AS total_pcs,
--        COALESCE(SUM(s.quantity * s.price), 0) AS total_omzet_rupiah
-- FROM sales AS s
-- JOIN products AS p ON p.id = s.product_id
-- WHERE date(s.sold_at) BETWEEN date(:start_date) AND date(:end_date)
-- GROUP BY p.id, p.name, p.category
-- ORDER BY total_pcs DESC, total_omzet_rupiah DESC, p.name;

-- FR-72: material purchases, production usage, and corrections/outflow.
-- Schema values are 'in', 'production', 'out', and 'adjustment'; these are
-- returned with the PRD-facing Indonesian aliases.
-- SELECT m.id AS material_id, m.name, m.unit,
--        COALESCE(SUM(CASE WHEN sm.movement_type = 'in'
--                          THEN sm.quantity ELSE 0 END), 0) AS total_pembelian,
--        COALESCE(SUM(CASE WHEN sm.movement_type = 'production'
--                          THEN sm.quantity ELSE 0 END), 0) AS total_pemakaian_produksi,
--        COALESCE(SUM(CASE WHEN sm.movement_type IN ('out', 'adjustment')
--                          THEN sm.quantity ELSE 0 END), 0) AS total_koreksi_keluar
-- FROM materials AS m
-- LEFT JOIN stock_movements AS sm
--   ON sm.item_type = 'material' AND sm.item_id = m.id
--  AND date(sm.occurred_at) BETWEEN date(:start_date) AND date(:end_date)
-- WHERE m.archived = 0
-- GROUP BY m.id, m.name, m.unit
-- ORDER BY m.name;

-- FR-73: completed production batches and output units per product.
-- SELECT p.id AS product_id, p.name, p.category,
--        COUNT(b.id) AS jumlah_batch_selesai,
--        COALESCE(SUM(b.target_quantity), 0) AS total_unit_dihasilkan
-- FROM production_batches AS b
-- JOIN products AS p ON p.id = b.product_id
-- WHERE b.status = 'completed'
--   AND date(COALESCE(b.completed_at, b.updated_at))
--       BETWEEN date(:start_date) AND date(:end_date)
-- GROUP BY p.id, p.name, p.category
-- ORDER BY total_unit_dihasilkan DESC, p.name;

-- FR-75: add the explicit unit-cost column when migrating a database that
-- predates it. The deployment runner checks PRAGMA table_info(sales) first.
ALTER TABLE sales ADD COLUMN hpp_satuan INTEGER NOT NULL DEFAULT 0;

-- FR-75: gross-profit estimate. For rows with hpp_satuan = 0, fallback HPP
-- is the recipe quantity multiplied by each material's latest purchase price.
-- SELECT p.id AS product_id, p.name,
--        COALESCE(SUM(s.quantity * s.price), 0) AS total_omzet,
--        COALESCE(SUM(
--            s.quantity * CASE WHEN s.hpp_satuan > 0 THEN s.hpp_satuan
--            ELSE COALESCE((SELECT SUM(pm.quantity_per_piece *
--                COALESCE(m.last_purchase_price, 0))
--                FROM product_materials AS pm
--                JOIN materials AS m ON m.id = pm.material_id
--                WHERE pm.product_id = s.product_id), 0) END
--        ), 0) AS total_hpp,
--        COALESCE(SUM(s.quantity * s.price), 0) - COALESCE(SUM(
--            s.quantity * CASE WHEN s.hpp_satuan > 0 THEN s.hpp_satuan
--            ELSE COALESCE((SELECT SUM(pm.quantity_per_piece *
--                COALESCE(m.last_purchase_price, 0))
--                FROM product_materials AS pm
--                JOIN materials AS m ON m.id = pm.material_id
--                WHERE pm.product_id = s.product_id), 0) END
--        ), 0) AS estimasi_laba_kotor
-- FROM sales AS s
-- JOIN products AS p ON p.id = s.product_id
-- WHERE date(s.sold_at) BETWEEN date(:start_date) AND date(:end_date)
-- GROUP BY p.id, p.name
-- ORDER BY p.name;
