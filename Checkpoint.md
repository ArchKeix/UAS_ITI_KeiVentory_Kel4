# Checkpoint Proyek Keikaicraft Inventory

## Ekspor CSV dan PDF laporan / FR-74 (belum di-commit)

- **Berkas baru:** `frontend/lib/features/reports/export/` berisi `csv_encoder.dart` (penyandi CSV mandiri: BOM UTF-8, CRLF, penggandaan tanda kutip, pemisah dapat diganti), `export_table.dart` (empat tabel: stok, penjualan, bahan baku, produksi), `report_pdf.dart` (PDF A4 dengan ringkasan, seluruh tabel, nomor halaman, normalisasi karakter non-Latin1), dan `report_exporter.dart` (`ReportFileWriter`, `AppDocumentsReportWriter`, `exportCsvReport`, `exportPdfReport`).
- **Dependensi baru:** `pdf` 3.13.1 dan `path_provider` 2.1.6. CSV disandikan sendiri sehingga tidak menambah paket `csv`. Berkas disimpan di folder dokumen aplikasi `Keikaicraft/Laporan` (tanpa izin penyimpanan Android), bukan diunduh ke folder Downloads.
- **UI:** tombol `Ekspor` pada halaman Laporan membuka pilihan CSV (empat berkas) atau PDF (satu berkas), menampilkan indikator "Menyiapkan..." saat menulis, lalu SnackBar berisi jumlah berkas/folder atau pesan galat. `ReportsPage` menerima `writer` yang dapat diinjeksi agar pengujian tidak memanggil plugin.
- **Data laporan diperluas:** `ReportsBundle.stockRows` (`StockReportRow`) dan `SalesReportSummary.productRows` (`SalesProductRow`) diisi dari `/api/reports/stock` dan `/api/reports/sales`; controller menyediakan `stockRows` dan `salesProductRows` dengan fallback snapshot pada mode lokal, serta rekap produksi lokal kini dibentuk dari batch selesai.
- **Perbaikan konsistensi:** `completedUnits` pada mode lokal hanya menjumlahkan unit batch selesai, sehingga angka ringkasan PDF/UI sama dengan tabel produksi.
- **Uji:** 20 tes baru di `frontend/test/features/reports/export/` (CSV, tabel, PDF, penulis berkas) plus 4 tes UI ekspor dan 1 tes live. `flutter test` kini 133 lulus, 5 dilewati, 8 gagal lama; `flutter analyze` bersih. Tes live `Ekspor CSV/PDF memakai angka server yang sedang aktif` lulus terhadap backend + Turso (baris total CSV sama dengan angka server dan memuat produk `SMOKE-*`).
- **Catatan PDF:** font bawaan Helvetica hanya mendukung Latin-1 sehingga karakter tipografis (`-`, `"`, `...`) dinormalisasi dan karakter di luar Latin-1 diganti `?`. Pesan "Helvetica has no Unicode support" hanya muncul pada build debug.
- **Belum dikerjakan:** berbagi ke WhatsApp/share sheet (menunggu permintaan terpisah) dan tombol simpan ke folder Downloads.

## Uji end-to-end ke Turso dan perbaikan lapisan backend (belum di-commit)

- **Migrasi di backend:** `backend/src/migrations.rs` adalah satu-satunya sumber skema database (folder `database/` dengan SQL manual sudah dihapus; dokumen endpoint dipindah ke `backend/API_ENDPOINTS_7_5_to_7_8.md`). Modul ini dijalankan setiap start setelah `master_data::migrate` dan `production::migrate`. Modul ini membuat tabel lama yang dipakai laporan/notifikasi (`sales`, `production_batches`, `custom_orders`, `notifications`, `notification_settings`), menambah kolom turunan secara idempoten (`last_alert_status`, `unit_price`, `sale_date`, `master_product_id`, `hpp_satuan`, `target_qty`, `deadline`, `notif_type`, `is_read`, `occurred_at`), lalu membuat ulang seluruh view `v_dashboard_*` dan `v_monitoring_*` dari tabel `master_*`. Database baru otomatis siap dipakai: tabel, kolom, index, dan view (termasuk `v_report_current_stock`) dibuat oleh backend, jadi tidak ada lagi langkah SQL manual.
- **Bug yang ditemukan uji integrasi dan sudah diperbaiki:** (1) `Row::get::<T>` pada libsql memicu panic bila tipe nilai tidak cocok, sehingga `SUM()` bertipe REAL membuat `/api/dashboard/summary`, `/api/dashboard/sales-trend`, `/api/monitoring/stocks`, dan `/api/reports/sales` gagal 500; pembacaan kini memakai helper `cell/number_at/int_at/text_at` di `main.rs`. (2) `v_monitoring_products.photo` bernilai NULL tetapi dibaca sebagai `String`, membuat `/api/monitoring/stocks` panic. (3) `/api/reports/productions` memakai `COUNT(b.id)` padahal kolom `id` tidak ada pada subquery gabungan sehingga selalu 500; kini `COUNT(*)`. (4) HPP penjualan selalu 0 karena hanya membaca `sales.hpp_satuan`, sehingga laba kotor sama dengan omzet; kini HPP dihitung dari resep (`json_each(master_products.recipe)` x `master_materials.last_purchase_price`) sesuai spesifikasi FR-75 di PRD, dengan `hpp_satuan` tetap diprioritaskan. (5) Notifikasi stok tidak pernah kembali ke `AMAN` setelah stok diisi ulang sehingga peringatan berikutnya tidak muncul; kini status anti-spam direset saat stok di atas minimum.
- **Bukti uji backend:** `cargo test --locked -- --test-threads=1` 12 lulus, 1 tes Turso diabaikan. Tes baru `reports_tests::reports_dashboard_and_notifications_are_consistent` memakai database lokal yang dimigrasikan penuh (migrasi dijalankan dua kali) dan memverifikasi alur bahan masuk -> produksi -> penjualan -> monitoring -> laporan stok/penjualan/bahan/produksi -> dashboard -> notifikasi (termasuk anti-duplikasi dan pengaturan) dengan angka yang saling cocok, mis. omzet Rp50.000, HPP Rp12.000, laba Rp38.000.
- **Uji end-to-end ke Turso (dev):** backend dijalankan dari root proyek memakai `.env` (Turso yang sama dengan pengembangan) dan migrasi baru berhasil diterapkan pada database nyata. Smoke test HTTP `.runtime/e2e_smoke.py` (akun uji `smoke_e2e`) menjalankan 59 pemeriksaan: login -> Data Master -> bahan masuk -> batch dikerjakan/selesai -> penjualan -> pesanan custom -> stok monitoring -> riwayat -> keempat laporan -> ringkasan/alert/tren dashboard -> notifikasi (buat, baca, tanpa duplikasi) -> pengaturan. Hasil: **0 gagal**. Data uji berprefiks `SMOKE-` (produk `SMOKE-P-20261215091004`, bahan `SMOKE-M-...`, bahan menipis `SMOKE-LOW-...`, satu batch, satu pesanan) dan **sengaja dibiarkan** di database dev.
- **Uji lapisan data frontend terhadap server nyata:** `frontend/test/live/live_api_test.dart` menjalankan `ApiInventoryRepository`, `ApiDashboardRepository`, `ApiReportsRepository`, dan `ApiNotificationRepository` yang sama dengan aplikasi, langsung ke backend + Turso. Lima tes lulus dengan `--dart-define=LIVE_API_BASE_URL=... --dart-define=LIVE_SMOKE=true`, termasuk stok `Smoke Gelang` = 1, bahan `SMOKE-M-...` = 9 gram, laba kotor = omzet - HPP, total stok laporan sama dengan Monitoring, serta notifikasi/pengaturan tersimpan. Tanpa `LIVE_API_BASE_URL` berkas ini dilewati sehingga `flutter test` biasa tetap hermetis.
- **Cara mengulang:** (1) `cd backend && cargo run --bin seed-admin -- <user> <password>`; (2) dari root: `./backend/target/debug/keikaicraft-api.exe`; (3) `python .runtime/e2e_smoke.py <user> <password>`; (4) `cd frontend && flutter test test/live/live_api_test.dart --dart-define=LIVE_API_BASE_URL=http://127.0.0.1:3000 --dart-define=LIVE_USER=<user> --dart-define=LIVE_PASSWORD=<password> --dart-define=LIVE_SMOKE=true`.
- **Catatan akun:** akun `smoke_e2e` dibuat untuk pengujian; password-nya sudah dirotasi ke nilai acak yang tidak disimpan, jadi akun tidak bisa dipakai lagi tanpa seed ulang. Hapus akun tersebut bila tidak diperlukan.
- **Frontend:** `flutter analyze` tanpa temuan; `flutter test` 100 lulus, 5 dilewati (tes live), 8 gagal lama yang sama seperti sebelumnya (5 alur autentikasi, 1 navigasi shell Monitoring, 2 dashboard/overflow 360 px). `.gitignore` kini mengabaikan `.runtime/` dan `NUL`.
- **Belum diverifikasi:** tampilan UI di perangkat/browser dengan backend nyata (yang diuji adalah repository frontend, bukan widget), beban/konkurensi lintas fitur, serta ekspor CSV/PDF, FCM, dan pengingat harian yang memang belum dibuat.

## Integrasi UI Beranda, Monitoring, Notifikasi, dan Laporan ke API (belum di-commit)

- Ditambahkan klien API bersama: `frontend/lib/core/data/api_client.dart` (JSON + Bearer token dari secure storage, pesan error backend diteruskan) dan `frontend/lib/core/data/api_config.dart` (`API_BASE_URL`). Repository default dipilih otomatis: bila `API_BASE_URL` diisi, aplikasi memakai backend; bila kosong (mis. `flutter test`) tetap memakai data lokal sehingga tes lama tidak berubah.
- **Monitoring/Stok (FR-50–53):** `ApiInventoryRepository` membaca `/api/master-data`, `/api/monitoring/stocks`, `/api/stock-movements`, `/api/production/batches`, dan `/api/production/orders`. Riwayat memakai `stock_before/stock_after` sehingga kolom "sisa" terisi, status stok dihitung dari stok vs minimum hasil view.
- **Beranda (FR-40–43):** `ApiDashboardRepository` memakai snapshot inventaris yang sama dengan Monitoring ditambah `/api/dashboard/summary` (penjualan hari ini) dan `/api/dashboard/sales-trend?days=30`. Karena satu sumber, angka Beranda dan Monitoring tidak lagi berbeda. Pintasan Beranda kini membuka layar Catat Stok/Produksi, dan data dimuat ulang saat berpindah dari layar pencatatan/produksi/Data Master.
- **Notifikasi (FR-61–64):** `ApiNotificationRepository` memanggil `POST /api/notifications/check-alerts` lalu membaca `/api/notifications` dan `/api/notifications/settings`; status dibaca (`read`) dan toggle jenis notifikasi disimpan lewat API. Push/FCM (FR-60) dan pengingat harian terjadwal (FR-65) tetap belum ada.
- **Laporan (FR-70–73, FR-75):** `ApiReportsRepository` memakai `/api/reports/stock`, `/api/reports/sales`, `/api/reports/materials`, dan `/api/reports/productions` untuk periode Harian/Mingguan/Bulanan. Tab penjualan menampilkan estimasi laba kotor dari backend dan tab produksi menampilkan rekap batch selesai per produk. Tab bahan kini memakai total pembelian/pemakaian dari backend.
- **Bukti uji:** `flutter analyze` tanpa temuan; `flutter test` 100 lulus dan 8 gagal — 8 kegagalan tersebut sama dengan yang sudah ada sebelumnya (5 alur autentikasi, 1 navigasi shell Monitoring, 2 dashboard/overflow 360 px); 23 tes baru untuk repository/controller/halaman API lulus (ditambah 5 tes live yang dilewati bila `LIVE_API_BASE_URL` kosong). `cargo test --locked -- --test-threads=1` 11 lulus, 1 tes Turso diabaikan.
- **Batas yang belum diuji/dikerjakan:** lapisan data frontend sudah diuji terhadap backend + Turso (lihat bagian di atas), tetapi tampilan UI di perangkat/browser belum dijalankan dengan backend nyata; belum ada uji beban/konkurensi lintas fitur. Ekspor CSV/PDF dan WhatsApp (FR-74) masih belum berfungsi (tombol hanya memberi pesan bahwa ekspor belum tersedia). Status pesanan `cancelled` masih dipetakan ke `Selesai` karena domain UI belum punya status batal, sama seperti controller produksi yang sudah ada. Foto produk (FR-10 opsional) tetap belum dibuat. Perubahan belum di-commit.
- Berkas yang berubah: `lib/core/data/*`, `lib/app/home_shell.dart`, `features/inventory/{data,application}`, `features/dashboard/{data,application,presentation/pages}`, `features/notifications/{data,application,presentation/pages}`, `features/reports/{data,application,presentation/pages}`, serta tes baru `test/features/{inventory,dashboard,notifications,reports}/*_test.dart`.

## Integrasi produksi dan pembaca backend (belum dipush)

- UI produksi sekarang mengambil master, saldo stok, batch dan pesanan melalui API serta mengirim pembuatan/perubahan status ke backend. Data tidak lagi dibuat dari dummy pada controller produksi. UI belum diuji end-to-end pada perangkat/Turso.
- Backend dashboard membaca batch berjalan dan pesanan baru; monitoring memasukkan batch/pesanan baru, laporan produksi menggabungkan batch baru, dan pemeriksaan notifikasi memasukkan tenggat pesanan baru dengan deduplikasi per hari. Ini baru integrasi API backend: UI dashboard, monitoring, notifikasi, dan laporan sendiri masih menggunakan repository dummy/lokal dan belum menampilkan data API tersebut.
- Tes lokal serial backend 11 lulus (1 tes Turso diabaikan); `flutter analyze` bersih; 17 tes Flutter produksi/repository stok/Data Master lulus. Pengujian 7.4 pada Turso, UI end-to-end, konkurensi, notifikasi dan seluruh endpoint lintas fitur belum dilaksanakan. Belum ada push/commit.

## Pekerjaan 7.4 sebelumnya

- Ditambahkan prototipe backend lokal `backend/src/production.rs`: tabel batch/pesanan, route buat/lihat/status, validasi transisi, dan penyelesaian batch dengan transaksi libSQL yang mengurangi bahan resep serta menambah stok produk. Resep kosong ditolak; penyelesaian ulang ditolak.
- Tes HTTP lokal `production_completion_is_atomic_and_not_repeatable` lulus: batch target 3 memakai 6 bahan dan menambah 3 produk; permintaan selesai kedua ditolak. Ini belum membuktikan semua skenario rollback, konkurensi, Turso, pesanan, atau integrasi UI.
- Pekerjaan belum siap dipush: UI 7.4 masih memakai dummy dan belum memanggil API baru; dashboard, monitoring, notifikasi dan laporan belum membaca tabel `app_batches`/`app_orders`; tes kekurangan bahan, konkurensi, end-to-end dan Turso belum lengkap. Tidak ada klaim 7.4 sudah berfungsi atau terintegrasi ke semua fitur. Perubahan masih belum di-commit.

## Pemeriksaan setelah push main

- Commit `66df2eb` sudah di-fast-forward ke `main` dan dipush ke `origin/main`. Seluruh branch remote yang diperiksa sebelumnya sudah tergabung; ini tidak berarti semua fitur selesai.
- Audit 7.4: FR-30 batch/status, FR-31 penyelesaian batch dan stok, FR-32 pesanan custom, FR-33 kecukupan bahan masih prototipe lokal di `ProductionOrdersController`, memakai `DashboardDummyData` dan resep hardcoded. Tidak ada API tulis produksi/pesanan yang terhubung atau transaksi stok persisten. Penyelesaian batch dapat diterapkan ulang; jangan gunakan untuk stok nyata.
- Setelah merge: `flutter analyze` bersih; full `flutter test` 76 lulus dan 8 gagal (5 auth, 1 shell monitoring, 2 dashboard). `cargo test --locked` paralel sempat keluar `STATUS_ACCESS_VIOLATION` tanpa hasil lengkap; uji ulang `cargo test --locked -- --test-threads=1` menghasilkan 10 lulus dan satu tes Turso diabaikan. Penyebab crash paralel belum diketahui.
- Pemeriksaan fitur berdasarkan kode dan tes, bukan pengujian manual end-to-end setiap layar: 7.1 login tersedia tetapi tes UI gagal; 7.2 master API persisten; 7.3 stok/penjualan API terintegrasi dengan uji terbatas; 7.4 lokal/dummy; 7.5 dashboard dummy; 7.6 monitoring dummy; 7.7 UI notifikasi dummy dan FCM/scheduler belum ada; 7.8 UI laporan lokal, ekspor dan HPP akurat belum ada. Foto opsional belum dibuat, arsip di luar cakupan. Endpoint backend tidak otomatis berarti UI terhubung.

## Status sebelum penggabungan ke main lokal

- Perubahan stok, penjualan dan laporan pada working tree disiapkan untuk commit dan fast-forward ke `main` lokal; perubahan ini belum dipush ke remote. Bagian-bagian sebelumnya di bawah merupakan riwayat pada waktu pemeriksaan dan dapat memuat status yang sudah lewat.
- Pengujian terakhir: backend 10 lulus, satu tes Turso eksplisit dilewati dalam suite default; `flutter analyze` bersih dan 16 tes Flutter stok/Data Master lulus. Uji Turso eksplisit sebelumnya lulus, termasuk penjualan dan pembersihan data uji. Full Flutter sebelumnya 8 gagal dan belum dijalankan ulang dalam pemeriksaan ini.
- Belum selesai: produksi/pesanan persisten dan perubahan stok atomik; integrasi UI dashboard/monitoring/laporan/notifikasi ke API nyata; FCM dan scheduler; ekspor; perhitungan HPP/laba yang akurat; foto opsional; uji UI end-to-end dan perbaikan 8 test gagal. Arsip dikeluarkan dari cakupan sebelumnya.

## Progres penjualan terbaru

- Penjualan produk kini dicatat ke tabel baru `master_sales` dan mutasi stok dalam satu transaksi database. Tabel `sales` lama dipertahankan; endpoint laporan penjualan dan dashboard menggabungkan kedua sumber. Tabel baru menghindari referensi palsu ke `products` lama dan dibuat oleh migrasi backend.
- Tes backend lokal mencakup simulasi insert penjualan gagal dan memastikan mutasi stok di-rollback: `cargo test --locked` 10 lulus (satu tes Turso eksplisit diabaikan dalam suite default). Tes Turso eksplisit lulus: produk uji opname 5, penjualan 2 × Rp5.000, stok akhir 3, API laporan mengandung Rp10.000; data uji dibersihkan. Tabel `master_sales` tetap dibuat di Turso.
- HPP penjualan baru belum dihitung (default laporan nol), sehingga estimasi laba belum dapat dianggap benar. API stok/laporan telah diuji sebagian; frontend dashboard, monitoring, laporan dan produksi masih memakai data dummy/lokal. Fitur notifikasi push, scheduler dan ekspor juga belum selesai. Pekerjaan belum di-commit atau digabung ke main.

## Integrasi laporan dan penjualan sebelumnya

- API laporan stok kini menghitung stok bahan dari stok awal ditambah mutasi; laporan bahan menghitung kuantitas desimal dan menampilkan pengurangan sebagai nilai positif. API riwayat monitoring mengembalikan ID master dan kuantitas desimal bertanda.
- Uji langsung Turso melalui HTTP lokal: bahan awal 10, masuk 2,5 lalu keluar 1,25; API riwayat monitoring, laporan stok (11,25), dan laporan bahan (keluar 1,25) merespons 200 dan memuat data uji. Data uji dibersihkan. Migrasi sekarang memeriksa nama kolom tanpa membedakan huruf besar/kecil.
- Integrasi penjualan atomik ke `sales` belum dibuat: tabel `sales.product_id` wajib integer dan memiliki foreign key ke `products` lama, sedangkan produk aplikasi memakai ID teks pada `master_products`. Jangan mengisi ID palsu atau mematikan foreign key. Diperlukan migrasi yang mempertahankan riwayat sales lama dan mengizinkan referensi master yang benar, lalu uji rollback atomik serta laporan penjualan di Turso.
- UI monitoring dan laporan masih dummy. Tes di atas memverifikasi API, bukan integrasi layar. Perubahan belum di-commit atau digabung ke main.

## Penyatuan skema stok dan uji Turso

- Implementasi stok lokal sekarang menulis ke tabel `stock_movements` skema `main`: `id` integer, `item_type` product/material, `movement_type`, dan `quantity` sebagai perubahan stok bertanda. Kolom metadata pencatatan stok ditambahkan secara aditif. Skema lama yang tidak kompatibel ditolak tanpa dihapus.
- Migrasi aditif dijalankan pada database Turso yang dikonfigurasi. Uji Rust terhadap Turso berhasil: membuat user dan bahan uji dengan ID acak, mencatat bahan masuk 2,5 dari stok awal 10, dan memverifikasi `v_monitoring_materials` membaca 12,5. Mutasi, bahan, dan user uji dihapus setelah uji. Kolom migrasi tetap ada. Uji ini belum mencakup penjualan, laporan, transaksi serentak Turso atau UI.
- `cargo test --locked`: 9 lulus, satu tes Turso eksplisit diabaikan pada suite default; tes Turso eksplisit lulus terpisah. `flutter analyze` bersih; tes stok/Data Master 16 lulus. Semua perubahan source masih belum di-commit dan belum digabung ke `main`.
- Batasan: API stok masih belum menyimpan penjualan ke tabel `sales` yang dipakai dashboard/laporan; view laporan bahan pada `main` masih memakai stok awal. UI dashboard/monitoring/laporan masih dummy. Kesesuaian query untuk data historis dan seluruh fitur belum diuji. Jangan menganggap penyatuan seluruh sistem selesai.

## Progres integrasi dan uji Turso sebelumnya

- Branch aktif `fitur/data_master` telah di-fast-forward ke `b5cff4d` (sama dengan `main`/`origin/main`); perubahan stok dan checkpoint tetap belum di-commit dan belum masuk `main`.
- Pengujian Turso langsung: seluruh query baca view dashboard, monitoring dan laporan yang diperiksa berhasil dieksekusi. Tabel sementara ber-ID acak berhasil dibuat, diisi 10.5, dikurangi 3, dibaca 7.5, dan dihapus. Ini hanya membuktikan operasi SQL dasar, bukan uji API stok, integrasi fitur, migrasi, atau ketepatan laporan.
- Skema belum disatukan: `stock_movements` Turso/main menggunakan integer ID dan kuantitas bertanda; implementasi lokal menggunakan ID teks, jenis tindakan dan saldo sebelum/sesudah. Backend stok lokal tidak kompatibel dengan tabel Turso tersebut; jangan menjalankannya pada database ini sebelum migrasi aman diuji. Skema database aplikasi tidak diubah selama percobaan terbaru.
- Setelah fast-forward: `cargo test --locked` 9 lulus, `flutter analyze` bersih, tes frontend stok/Data Master 16 lulus. Semua memakai SQLite lokal/mock, bukan Turso. Uji frontend keseluruhan sebelumnya menunjukkan 8 kegagalan; dashboard, monitoring, notifikasi, laporan dan produksi masih belum terhubung lengkap pada UI. Semua fitur belum dapat dinyatakan berjalan.
- Langkah berikut: bangun dan uji migrasi kompatibel yang menyatukan representasi jumlah bertanda, histori, penjualan dan view tanpa kehilangan data; uji integrasi HTTP/Turso memakai data berpenanda dan bersihkan hanya data tersebut; perbaiki tes dan UI sebelum commit/merge ke main.

## Audit branch dan pengujian terkini

### Penggabungan branch

- Setelah `git fetch --all --prune`, seluruh branch remote (`fitur/login`, `fitur/data_master`, `feat/db-init`, `feat/db-dashboard`, `feat/db-monitoring`, `feat/db-notifications`, `feat/db-reports`, `feat/db-sync-master`, `feat/api-7-5-to-7-8`, dan `feat/test-api-7-5-to-7-8`) sudah merupakan ancestor `origin/main` (`b5cff4d`). Branch `main` lokal telah di-fast-forward dari `c60ef4c` ke commit yang sama; tidak ada push baru.
- Working tree tetap pada `fitur/data_master` dengan pekerjaan stok dan checkpoint belum di-commit. Perubahan lokal ini belum masuk `main`. Simulasi Git bersih secara teks, tetapi tidak digabung karena skema `stock_movements` bertentangan dengan skema `main` dan database Turso nyata. Merge teks saja berisiko membuat backend gagal startup atau memutus dashboard/monitoring/laporan.
- Database Turso diperiksa read-only: koneksi berhasil; tabel `stock_movements` menggunakan skema integer/`movement_type` milik `main`, bukan skema stok lokal; tabel berisi 0 baris saat diperiksa. Database juga memiliki tabel dan view lain sehingga bukan database uji kosong. Tidak ada penulisan atau migrasi Turso dalam audit ini.

### Hasil uji

- `main` bersih, di worktree terpisah: `cargo test --locked` 4 lulus; `flutter analyze` tanpa temuan; `flutter test` 75 lulus dan 8 gagal. Tes backend yang ada hanya menguji Data Master, bukan semua endpoint baru.
- Delapan kegagalan frontend `main`: 5 tes alur autentikasi (loading, login/logout, pemulihan sesi, dan 2 ganti password), 1 navigasi shell monitoring, serta 2 tes dashboard (pembukaan aplikasi dan overflow 4,2 piksel pada lebar 360). Log tersimpan lokal di `.runtime/main-test.log` dan tidak untuk di-commit. Error layout dan `pumpAndSettle` timeout muncul pada beberapa tes; akar penyebab masing-masing belum dipastikan.
- Working tree fitur stok: `cargo test --locked` 9 lulus, termasuk HTTP lokal, migrasi skema lokal dan satu skenario dua pengurangan bersamaan; `flutter analyze` tanpa temuan; 16 tes Flutter stok/Data Master lulus. Full Flutter sebelumnya 76 lulus, 8 gagal. Ini tidak membuktikan transaksi Turso atau alur UI stok end-to-end.
- Tidak semua fitur diuji manual atau end-to-end. Status berikut menggabungkan hasil tes, pembacaan source dan checkpoint sebelumnya; bukan jaminan fitur produksi.

### Peta fitur pada main dan pekerjaan lokal

- **Login (FR-01–03):** API JWT, seed dan UI tersedia; checkpoint sebelumnya mencatat login dan `/me` berhasil di Turso. Tes UI autentikasi sekarang masih gagal seperti di atas; uji runtime tersebut belum diulang pada audit ini.
- **Data Master (FR-10–12):** CRUD produk/bahan dan resep persisten tersedia; tes backend dan tes Flutter terkait lulus. Foto produk belum dibuat. **FR-13 arsip** dikeluarkan dari ruang lingkup; penghapusan permanen bukan arsip.
- **Stok (FR-20–25):** di `main` masih lokal/prototipe. Di working tree ada API dan UI bahan masuk/keluar, penjualan (harga/saluran), opname termasuk nol dan riwayat, tetapi belum masuk `main`, belum diuji pada Turso/perangkat, dan skemanya belum kompatibel. Konsistensi data di dashboard/monitoring/laporan belum terintegrasi. Penghapusan master dengan riwayat ditolak oleh implementasi lokal.
- **Produksi/pesanan (FR-30–33):** UI dan simulasi memakai data dummy/lokal; batch, pengurangan bahan, penambahan produk dan pesanan belum terintegrasi persisten.
- **Dashboard (FR-40–43):** UI dummy. `main` memiliki endpoint dan SQL, tetapi frontend belum memakai API tersebut; endpoint belum diuji end-to-end dalam audit ini.
- **Monitoring (FR-50–53):** UI/filter memakai repository dummy; API dan view tersedia di `main`, namun belum terhubung ke frontend atau skema mutasi lokal.
- **Notifikasi (FR-60–65):** UI memakai dummy, sementara sebagian endpoint/settings sudah ada di backend `main`; integrasi belum diverifikasi. Push/FCM dan scheduler/pengingat harian belum ada.
- **Laporan (FR-70–75):** UI menggunakan data lokal; endpoint/backend `main` memiliki query dan kalkulasi laba yang belum diuji terhadap transaksi stok lokal. Ekspor CSV/PDF/WhatsApp belum berfungsi; UI laba kotor belum terintegrasi.

### Prioritas berikut

1. Sepakati satu skema mutasi dan strategi migrasi yang mempertahankan data/view `main`; uji pada Turso terisolasi sebelum menyentuh database yang dikonfigurasi.
2. Integrasikan dan uji fitur stok secara HTTP/UI/Turso, termasuk pencatatan penjualan dan efeknya ke dashboard, monitoring dan laporan; baru kemudian commit dan gabungkan ke `main`.
3. Selesaikan 8 tes Flutter yang gagal, lalu uji alur produksi, notifikasi dan laporan terhadap data nyata. Jangan menandai semua fitur sudah berjalan hanya karena ada route atau view.

## Perkembangan lokal pencatatan stok (belum di-commit)

- Alur stok masuk/keluar, penjualan dengan harga dan saluran, opname termasuk nol, serta riwayat telah dihubungkan ke API pada branch aktif. Mutasi memakai transaksi database dan menolak stok negatif; master yang memiliki riwayat tidak bisa dihapus.
- Pengujian backend lokal memakai database terisolasi: 9 lulus, termasuk HTTP localhost, migrasi skema lama, dan dua pengurangan bersamaan. Uji ini bukan pengujian Turso atau perangkat.
- Skema mutasi stok lokal berbeda dari `origin/main`. Dashboard, monitoring, laporan dan produksi masih belum terintegrasi dengan mutasi ini; jangan menerapkan migrasi branch lain ke database yang sama sebelum rekonsiliasi dan rencana migrasi. Jangan menganggap seluruh aplikasi siap produksi.

## Checkpoint sebelumnya

## Ringkasan kondisi

Aplikasi mempunyai frontend Flutter dengan prototipe beberapa layar inventaris, dashboard, monitoring, produksi, notifikasi, laporan, dan data master. Sebagian besar fitur operasional masih berjalan memakai state lokal dan/atau data dummy; modul Data Master sudah terhubung ke API Rust dan penyimpanan Turso/libSQL. Backend Rust menyediakan autentikasi single-user serta endpoint persisten untuk produk, bahan, dan resep, termasuk penghapusan.

Status pada bagian 7 PRD sudah diselaraskan dengan bukti implementasi di codebase. Status `🟡` berarti UI/logika prototipe ada, tetapi belum memenuhi implementasi produksi/persisten penuh. Status `❌` berarti kebutuhan belum diimplementasikan secara fungsional. Login merupakan bagian yang paling lengkap dan endpoint-nya pernah diuji terhadap database.

## Status fitur PRD

### 7.1 Login
- FR-01 ✅ Login API username/password, JWT dan pemulihan sesi tersedia; login dan `/me` pernah lolos uji integrasi.
- FR-02 ✅ Seed akun tunggal tersedia. Tabel khusus autentikasi: `keikaicraft_users`.
- FR-03 ✅ Endpoint/logout/ganti password serta alur UI tersedia. Login nyata dengan akun admin dan password aktif terakhir berhasil diuji melalui API; password tidak dicatat di checkpoint.

### 7.2 Data Master
- FR-10 ✅ CRUD produk terhubung ke API/Turso, termasuk kategori, harga, stok minimum, dan validasi; foto produk bersifat opsional dan belum dibuat.
- FR-11 ✅ CRUD bahan terhubung ke API/Turso, termasuk satuan, stok awal, stok minimum, dan harga beli; transaksi perubahan stok berada di fitur 7.3.
- FR-12 ✅ Resep produk divalidasi terhadap bahan yang ada dan disimpan di Turso; integrasi pengurangan stok produksi berada di fitur 7.4.
- FR-13 — Fitur arsip dikeluarkan dari cakupan atas permintaan pengguna. Sebagai gantinya tersedia hapus permanen dengan konfirmasi; ini tidak memenuhi kebutuhan arsip dan pelestarian riwayat pada PRD awal.

### 7.3 Pencatatan Stok
- FR-20 🟡 Form bahan masuk lokal.
- FR-21 🟡 Form bahan keluar/koreksi lokal.
- FR-22 🟡 Aksi penjualan lokal; pencatatan harga/saluran/transaksi belum lengkap.
- FR-23 🟡 Opname lokal.
- FR-24 🟡 Riwayat mutasi lokal, tidak tersimpan ke database.
- FR-25 🟡 Tombol jumlah dan ulangi transaksi tersedia lokal.

### 7.4 Produksi dan Pesanan Custom
- FR-30 🟡 Batch dan status tersedia di UI/controller lokal.
- FR-31 🟡 Logika penyelesaian batch simulasi lokal; belum mengubah data persisten terpadu.
- FR-32 🟡 Form/status pesanan lokal.
- FR-33 🟡 Pemeriksaan kecukupan bahan memakai data lokal/dummy.

### 7.5 Dashboard
- FR-40–FR-43 🟡 Kartu, daftar perhatian, pintasan, dan grafik tersedia, tetapi memakai data dummy.

### 7.6 Monitoring
- FR-50–FR-53 🟡 Daftar, pencarian/filter/status, detail/riwayat dan filter waktu tersedia pada snapshot lokal/dummy.

### 7.7 Notifikasi
- FR-60 ❌ Push/FCM belum dibuat.
- FR-61 🟡 Peringatan lokal; bukan push/sinkron transaksi aktual.
- FR-62 🟡 Pusat notifikasi dan status baca lokal; tidak persisten.
- FR-63 🟡 Tenggat dummy dapat ditampilkan; belum ada scheduler/pengingat nyata.
- FR-64 🟡 Toggle jenis notifikasi lokal.
- FR-65 ❌ Pengingat harian belum dibuat.

### 7.8 Laporan
- FR-70–FR-73 🟡 Tampilan/agregasi tersedia memakai data lokal/dummy, bukan sumber transaksi nyata.
- FR-74 ❌ Ekspor belum berfungsi (tombol hanya menampilkan pesan placeholder); PDF/CSV/WhatsApp belum diimplementasikan.
- FR-75 ❌ Estimasi laba kotor belum dibuat.

## Bukti dan pemeriksaan

- Backend memuat endpoint `/health`, `/api/auth/login`, `/api/auth/me`, `/api/auth/change-password`, `/api/auth/logout`, serta endpoint `/api/master-data` untuk load, simpan, dan hapus produk/bahan.
- Seed admin menggunakan Argon2id dan tabel `keikaicraft_users`.
- Tabel Turso `master_products` dan `master_materials` telah dimigrasikan untuk menghapus kolom `archived`. Record yang sebelumnya diarsipkan tidak dihapus dan kini muncul dalam daftar.
- Login nyata dengan `admin` dan password aktif terakhir berhasil; token dipakai untuk memanggil `/me` dan seluruh alur Data Master melalui HTTP.
- Uji HTTP nyata berhasil untuk login admin, tambah produk/bahan, penolakan hapus bahan yang dipakai resep (409), hapus produk/bahan, reload, ID tidak ditemukan (404), dan akses tanpa token (401); data uji dibersihkan.
- Test Flutter Data Master: 13 passed, termasuk konfirmasi/batal hapus dan pesan gagal. `flutter analyze`: No issues found. Test backend Data Master: 4 passed.
- Test Flutter keseluruhan belum dianggap lulus; sebelumnya masih ada kegagalan pada fitur lama/layout. Jangan anggap seluruh aplikasi sudah lulus tes.
- Dashboard dan inventory repository secara eksplisit memakai `DashboardDummyData`; production, notifikasi, dan pencatatan stok masih memakai state lokal. Data Master kini memakai repository API.

## Batasan penting

- Status fitur menilai kondisi codebase yang diperiksa, bukan klaim aplikasi siap produksi atau 100% memenuhi PRD.
- Jangan menandai fitur prototipe sebagai selesai/berjalan 100% sebelum terintegrasi dengan database, diuji pada alur UI, dan tes relevannya lulus.
- Akun `admin` sudah berhasil diuji dengan password aktif terakhir. Jangan menyimpan atau menuliskan password di repository/checkpoint; ganti password bila password tersebut pernah dibagikan.
- Jangan commit `.env` atau membagikan `DATABASE_TOKEN`/`JWT_SECRET`.
- Frontend membutuhkan `API_BASE_URL` saat build/run. Backend perlu berjalan pada alamat yang dapat dijangkau perangkat; APK tidak menjalankan backend secara otomatis.
- Penghapusan bersifat permanen. Integritas referensi resep diperiksa sebelum menghapus bahan, tetapi pemeriksaan tersebut belum atomik terhadap penyimpanan resep bersamaan; transaksi stok/riwayat persisten juga belum diimplementasikan.

## Langkah berikut yang disarankan

1. Lengkapi test UI/integrasi Flutter untuk tambah/edit dan validasi halaman Data Master; test konfirmasi dan kegagalan hapus sudah tersedia.
2. Tambahkan integrasi transaksi stok dan riwayat secara atomik di database.
3. Integrasikan produksi/pesanan dengan stok dan resep melalui transaksi database.
4. Ganti dashboard, monitoring, notifikasi, dan laporan agar memakai data backend nyata.
5. Implementasikan foto produk jika masih diwajibkan PRD.
6. Buat ekspor CSV/PDF dan integrasi notifikasi bila masih masuk ruang lingkup.
7. Jalankan dan pisahkan kegagalan test seluruh aplikasi; selesaikan regresi sebelum menyebut cakupan penuh.
