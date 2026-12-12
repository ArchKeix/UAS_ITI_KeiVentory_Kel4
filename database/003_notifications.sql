-- Notification migration and queries for SQLite/libSQL (Turso).
-- The base schema uses English column names; PRD terminology is documented in
-- aliases/comments below. All dates used for notification scheduling are WIB.

-- Execute these only when the columns are not already present. The deploy
-- script checks PRAGMA table_info(products/materials) before sending them.
ALTER TABLE products ADD COLUMN last_alert_status TEXT NOT NULL DEFAULT 'AMAN';
ALTER TABLE materials ADD COLUMN last_alert_status TEXT NOT NULL DEFAULT 'AMAN';

-- FR-60/FR-61: candidate stock alerts. The caller should insert a row into
-- notifications and then persist the returned status in the same workflow.
-- The settings flags prevent disabled notification types from being emitted.
-- SELECT p.id AS item_id, 'product' AS item_type, p.name,
--        CASE WHEN p.current_stock <= 0 THEN 'HABIS'
--             WHEN p.current_stock <= p.minimum_stock THEN 'MENIPIS'
--             ELSE 'AMAN' END AS actual_status
-- FROM products AS p
-- CROSS JOIN notification_settings AS ns
-- WHERE p.archived = 0
--   AND ((p.current_stock <= 0 AND ns.notif_stok_habis = 1)
--        OR (p.current_stock > 0 AND p.current_stock <= p.minimum_stock
--            AND ns.notif_stok_menipis = 1))
--   AND (CASE WHEN p.current_stock <= 0 THEN 'HABIS'
--             WHEN p.current_stock <= p.minimum_stock THEN 'MENIPIS'
--             ELSE 'AMAN' END) <> p.last_alert_status
-- UNION ALL
-- SELECT m.id, 'material', m.name,
--        CASE WHEN m.current_stock <= 0 THEN 'HABIS'
--             WHEN m.current_stock <= m.minimum_stock THEN 'MENIPIS'
--             ELSE 'AMAN' END
-- FROM materials AS m
-- CROSS JOIN notification_settings AS ns
-- WHERE m.archived = 0
--   AND ((m.current_stock <= 0 AND ns.notif_stok_habis = 1)
--        OR (m.current_stock > 0 AND m.current_stock <= m.minimum_stock
--            AND ns.notif_stok_menipis = 1))
--   AND (CASE WHEN m.current_stock <= 0 THEN 'HABIS'
--             WHEN m.current_stock <= m.minimum_stock THEN 'MENIPIS'
--             ELSE 'AMAN' END) <> m.last_alert_status;

-- Reset anti-spam state after an item is replenished above its minimum.
-- UPDATE products SET last_alert_status = 'AMAN'
-- WHERE archived = 0 AND current_stock > minimum_stock;
-- UPDATE materials SET last_alert_status = 'AMAN'
-- WHERE archived = 0 AND current_stock > minimum_stock;

-- FR-62: notification center queries. Bind :limit and :offset for paging.
-- SELECT id, type, item_id, message, read AS dibaca,
--        occurred_at AS waktu, created_at
-- FROM notifications
-- ORDER BY occurred_at DESC, id DESC
-- LIMIT :limit OFFSET :offset;
-- SELECT COUNT(*) AS belum_dibaca FROM notifications WHERE read = 0;
-- UPDATE notifications SET read = 1 WHERE id = :notification_id;
-- UPDATE notifications SET read = 1 WHERE read = 0; -- mark all as read

-- FR-63: active custom orders due exactly H-2 or today in WIB, excluding
-- reminders already emitted today. The notification type should be stable,
-- e.g. 'custom_order_due_2' and 'custom_order_due_today'.
-- SELECT co.id AS custom_order_id, co.customer_name, co.description,
--        co.due_at,
--        CASE
--          WHEN date(co.due_at) = date('now', '+7 hours') THEN 'custom_order_due_today'
--          ELSE 'custom_order_due_2'
--        END AS notification_type
-- FROM custom_orders AS co
-- CROSS JOIN notification_settings AS ns
-- WHERE ns.notif_tenggat_custom = 1
--   AND co.status NOT IN ('completed', 'cancelled')
--   AND date(co.due_at) IN (
--       date('now', '+7 hours'),
--       date('now', '+7 hours', '+2 days')
--   )
--   AND NOT EXISTS (
--       SELECT 1 FROM notifications AS n
--       WHERE n.type = CASE
--           WHEN date(co.due_at) = date('now', '+7 hours')
--             THEN 'custom_order_due_today'
--           ELSE 'custom_order_due_2'
--       END
--         AND n.item_id = co.id
--         AND date(n.occurred_at) = date('now', '+7 hours')
--   );

CREATE TABLE IF NOT EXISTS notification_settings (
    id INTEGER PRIMARY KEY CHECK (id = 1),
    notif_stok_menipis INTEGER NOT NULL DEFAULT 1,
    notif_stok_habis INTEGER NOT NULL DEFAULT 1,
    notif_tenggat_custom INTEGER NOT NULL DEFAULT 1,
    notif_pengingat_harian INTEGER NOT NULL DEFAULT 0,
    jam_pengingat_harian TEXT DEFAULT '20:00'
);

INSERT OR IGNORE INTO notification_settings (id) VALUES (1);

-- FR-64/FR-65: parameterized settings update.
-- UPDATE notification_settings
-- SET notif_stok_menipis = :notif_stok_menipis,
--     notif_stok_habis = :notif_stok_habis,
--     notif_tenggat_custom = :notif_tenggat_custom,
--     notif_pengingat_harian = :notif_pengingat_harian,
--     jam_pengingat_harian = :jam_pengingat_harian
-- WHERE id = 1;
