# Kontrak API KeiVentory — Fitur 7.5–7.8

Semua route memerlukan header `Authorization: Bearer <JWT>`, kecuali `/health` dan endpoint auth. JSON di bawah menunjukkan bentuk response; string tanggal menggunakan ISO-8601/`YYYY-MM-DD`. Endpoint `POST /api/notifications/read` dan `/settings` membalas `204 No Content`.

## 7.5 Dashboard

### `GET /api/dashboard/summary`
Response: `{"total_stok_produk":0,"jumlah_bahan_menipis":0,"penjualan_hari_ini_pcs":0,"penjualan_hari_ini_rupiah":0,"produksi_berjalan":0}`

### `GET /api/dashboard/alerts`
Response array: `[ {"alert_type":"low_material_stock","item_id":"...","title":"...","detail":"...","due_at":null} ]`

### `GET /api/dashboard/sales-trend?days=7`
`days` opsional, nilai yang didukung `7` atau `30`.
Response: `[ {"tanggal":"2026-01-01","total_pcs":0,"total_rupiah":0} ]`

## 7.6 Monitoring

### `GET /api/monitoring/stocks?type=product|material&category=Gelang&search=nama`
Semua query opsional. Response `{ "products": [...], "materials": [...] }`. Produk berisi `id,name,category,stok_saat_ini,stok_min,harga_jual,photo,status_stok`; bahan berisi `id,name,unit,stok_saat_ini,stok_min,harga_beli_terakhir,status_stok`.

### `GET /api/monitoring/movements?item_type=material&item_id=ID&start_date=YYYY-MM-DD&end_date=YYYY-MM-DD&type=in`
Semua parameter opsional; type mengikuti enum schema (`in`, `out`, `sale`, `production`, `adjustment`). Response array: `[ {"id":1,"item_type":"material","item_id":1,"type":"in","quantity":4,"note":null,"created_at":"..."} ]`

### `GET /api/monitoring/productions`
Response `{ "batches": [...], "custom_orders": [...] }`; masing-masing memuat kolom dari `v_monitoring_batches` dan `v_monitoring_custom_orders`.

## 7.7 Notifikasi

### `GET /api/notifications`
Response `{ "notifications": [{"id":1,"type":"...","item_id":null,"message":"...","is_read":false,"created_at":"..."}], "unread_count":0 }`.

### `POST /api/notifications/read`
Body untuk satu: `{"id":1}`; semua: `{"all":true}`. Response `204`.

### `POST /api/notifications/check-alerts`
Body kosong `{}`. Evaluasi alert stok anti-spam dan tenggat pesanan. Response `{"created":0}`.

### `GET /api/notifications/settings`
Response `{ "notif_stok_menipis":true,"notif_stok_habis":true,"notif_tenggat_custom":true,"notif_pengingat_harian":false,"jam_pengingat_harian":"20:00" }`.

### `POST /api/notifications/settings`
Body: `{"notif_stok_menipis":true,"notif_stok_habis":true,"notif_tenggat_custom":true,"notif_pengingat_harian":false,"jam_pengingat_harian":"20:00"}`. Response `204`.

## 7.8 Laporan

### `GET /api/reports/stock`
Response array: `[ {"item_type":"product","item_id":"1","name":"...","category":"Gelang","unit":"pcs","stok_saat_ini":0,"harga_satuan":0,"nilai_total_aset_stok":0} ]`.

### `GET /api/reports/sales?start_date=YYYY-MM-DD&end_date=YYYY-MM-DD`
Kedua tanggal wajib. Response `{ "total_pcs":0,"total_omzet":0,"total_hpp":0,"estimasi_laba_kotor":0,"by_category":[],"best_sellers":[] }`.

### `GET /api/reports/materials?start_date=YYYY-MM-DD&end_date=YYYY-MM-DD`
Kedua tanggal wajib. Response array: `[ {"id":"...","name":"...","unit":"gram","total_pembelian":0,"total_pemakaian_produksi":0,"total_koreksi_keluar":0} ]`.

### `GET /api/reports/productions?start_date=YYYY-MM-DD&end_date=YYYY-MM-DD`
Kedua tanggal wajib. Response array: `[ {"product_id":"...","name":"...","category":"...","jumlah_batch_selesai":0,"total_unit_dihasilkan":0} ]`.

## Catatan implementasi

- Error dikirim sebagai JSON `{ "error": "..." }` dengan status HTTP yang sesuai.
- Rentang laporan inklusif.
- API report/monitoring bergantung pada kolom relasi `master_*` dalam migrasi `005`; baris historis tanpa relasi itu tidak dapat dikaitkan otomatis ke master data.
- Endpoint settings dan read mengubah state Turso; check-alerts dapat menulis notifikasi dan status alert.
