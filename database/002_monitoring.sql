-- Monitoring views and queries for SQLite/libSQL (Turso).
-- Names follow database/000_base_schema.sql. The PRD's Indonesian labels are
-- exposed as aliases where useful; stored enum values remain the schema values.

DROP VIEW IF EXISTS v_monitoring_products;
CREATE VIEW v_monitoring_products AS
SELECT
    p.id,
    p.name,
    p.category,
    p.current_stock AS stok_saat_ini,
    p.minimum_stock AS stok_min,
    p.selling_price AS harga_jual,
    p.photo,
    CASE
        WHEN p.current_stock <= 0 THEN 'Habis'
        WHEN p.current_stock <= p.minimum_stock THEN 'Menipis'
        ELSE 'Aman'
    END AS status_stok
FROM products AS p
WHERE p.archived = 0;

DROP VIEW IF EXISTS v_monitoring_materials;
CREATE VIEW v_monitoring_materials AS
SELECT
    m.id,
    m.name,
    m.unit,
    m.current_stock AS stok_saat_ini,
    m.minimum_stock AS stok_min,
    m.last_purchase_price AS harga_beli_terakhir,
    CASE
        WHEN m.current_stock <= 0 THEN 'Habis'
        WHEN m.current_stock <= m.minimum_stock THEN 'Menipis'
        ELSE 'Aman'
    END AS status_stok
FROM materials AS m
WHERE m.archived = 0;

-- FR-50: parameterized product search and optional category filter.
-- Bind :search to '%nama%' (or '%' to return all names) and :category to
-- NULL for all categories, or the selected category.
-- SELECT * FROM v_monitoring_products
-- WHERE name LIKE :search COLLATE NOCASE
--   AND (:category IS NULL OR category = :category)
-- ORDER BY name;

-- FR-50: parameterized material search. Materials have no category column in
-- the base schema, so only the name search is applicable.
-- SELECT * FROM v_monitoring_materials
-- WHERE name LIKE :search COLLATE NOCASE
-- ORDER BY name;

DROP VIEW IF EXISTS v_monitoring_batches;
CREATE VIEW v_monitoring_batches AS
SELECT
    b.id,
    b.product_id,
    p.name AS product_name,
    p.category AS product_category,
    b.target_quantity,
    b.status,
    b.started_at,
    b.completed_at,
    b.created_at,
    b.updated_at
FROM production_batches AS b
JOIN products AS p ON p.id = b.product_id
ORDER BY
    CASE b.status
        WHEN 'in_progress' THEN 1
        WHEN 'planned' THEN 2
        WHEN 'completed' THEN 3
        WHEN 'cancelled' THEN 4
        ELSE 5
    END,
    COALESCE(b.started_at, b.created_at) ASC;

DROP VIEW IF EXISTS v_monitoring_custom_orders;
CREATE VIEW v_monitoring_custom_orders AS
SELECT
    co.id,
    co.customer_name,
    co.description,
    co.quantity,
    co.price,
    co.due_at,
    co.status,
    co.batch_id,
    b.product_id,
    p.name AS product_name,
    p.category AS product_category
FROM custom_orders AS co
LEFT JOIN production_batches AS b ON b.id = co.batch_id
LEFT JOIN products AS p ON p.id = b.product_id
ORDER BY
    CASE
        WHEN co.status IN ('completed', 'cancelled') THEN 2
        ELSE 1
    END,
    co.due_at ASC;

-- FR-51/FR-53: parameterized movement history for one item.
-- Bind :item_type to 'product' or 'material', :item_id to the item ID.
-- Bind :start_date and :end_date as optional ISO dates (YYYY-MM-DD), or NULL.
-- Bind :movement_type to NULL or one schema value: 'in', 'out', 'sale',
-- 'production', 'adjustment' (PRD labels: masuk, keluar, jual, produksi,
-- opname). Results are newest first.
-- SELECT
--     sm.id,
--     sm.item_type AS jenis_item,
--     sm.item_id,
--     sm.movement_type AS tipe,
--     sm.quantity AS jumlah,
--     sm.note AS catatan,
--     sm.occurred_at AS waktu
-- FROM stock_movements AS sm
-- WHERE sm.item_type = :item_type
--   AND sm.item_id = :item_id
--   AND (:start_date IS NULL OR date(sm.occurred_at) >= date(:start_date))
--   AND (:end_date IS NULL OR date(sm.occurred_at) <= date(:end_date))
--   AND (:movement_type IS NULL OR sm.movement_type = :movement_type)
-- ORDER BY sm.occurred_at DESC, sm.id DESC;

CREATE INDEX IF NOT EXISTS idx_stock_movements_item_time
    ON stock_movements (item_type, item_id, occurred_at);
CREATE INDEX IF NOT EXISTS idx_stock_movements_type
    ON stock_movements (movement_type);
CREATE INDEX IF NOT EXISTS idx_production_batches_status_monitoring
    ON production_batches (status);
CREATE INDEX IF NOT EXISTS idx_custom_orders_status_due
    ON custom_orders (status, due_at);
