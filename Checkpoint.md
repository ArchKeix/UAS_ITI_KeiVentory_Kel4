# Checkpoint Proyek Keikaicraft Inventory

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
