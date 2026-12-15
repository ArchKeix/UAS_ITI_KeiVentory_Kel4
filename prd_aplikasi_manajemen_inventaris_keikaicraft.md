# PRD: Aplikasi Manajemen Inventaris Keikaicraft

Versi 1.1 (Draft Revisi Single-User) · 11 Desember 2026 · Untuk Keikaicraft, UMKM aksesoris handmade · Platform: Android (Flutter, Rust, Turso)

## 1. Ringkasan

Keikaicraft membuat dan menjual aksesoris handmade: gelang, kalung, bros, dan konektor masker. Saat ini stok, bahan, dan produksi dicatat di buku atau catatan HP, sehingga catatan sering hilang dan banyak yang tidak tercatat.

Produk ini adalah aplikasi Android sederhana untuk satu pengguna (pemilik sekaligus pengrajin Keikaicraft). Aplikasi dipakai untuk mencatat stok bahan, stok produk jadi, dan proses produksi, lalu memantaunya lewat dashboard, monitoring, notifikasi, dan laporan.

**Prinsip utama:** fitur on point, cepat dipakai, dan tidak rumit. Pengalaman pakainya mengacu pada BukuWarung, tetapi hanya mengambil yang relevan untuk inventaris dan produksi rumahan.

## 2. Masalah yang Diselesaikan

| Masalah saat ini | Dampak | Kebutuhan | 
| ----- | ----- | ----- | 
| Catatan di buku atau notepad HP hilang | Riwayat stok hilang | Penyimpanan terpusat di cloud dengan akun login pribadi | 
| Banyak penjualan dan pemakaian bahan tidak tercatat | Stok di catatan berbeda dengan stok fisik | Pencatatan sangat cepat, maksimal 3 ketukan untuk kasus umum | 
| Tidak tahu bahan hampir habis | Produksi terhenti, belanja mendadak | Batas minimum dan notifikasi | 
| Produksi dan pesanan custom tidak terpantau | Pesanan telat atau bahan kurang | Pencatatan batch produksi dan pesanan custom | 

## 3. Tujuan dan Ukuran Keberhasilan

**Tujuan:** aplikasi cukup membantu pengelolaan inventaris, pencatatan, dan fitur manajemen lainnya, dengan fokus pada fungsi yang benar-benar dipakai.

Agar “cukup membantu” bisa diuji, berikut target yang diusulkan (silakan sesuaikan):

| Indikator | Target | 
| ----- | ----- | 
| Ketepatan stok | Selisih stok di aplikasi dan hitungan fisik 5% atau kurang pada opname bulanan | 
| Kelengkapan pencatatan | Sedikitnya 90% penjualan dan pemakaian bahan tercatat | 
| Kecepatan mencatat | Satu penjualan tercatat dalam 15 detik atau kurang | 
| Kebiasaan pakai | Pemilik/pengrajin mencatat sedikitnya 5 hari per minggu selama 4 minggu setelah rilis | 
| Kejutan stok bahan | Tidak ada lagi produksi tertunda karena bahan habis tanpa peringatan | 

## 4. Pengguna

Pengguna aplikasi hanya satu orang, yaitu pemilik sekaligus pengrajin Keikaicraft. Skala usahanya rumahan dan dikelola sendiri, sehingga hanya ada satu akun tunggal dengan akses penuh.

| Peran | Jumlah | Hak akses | 
| ----- | ----- | ----- | 
| Pemilik / Pengrajin (Admin) | 1 akun | Akses penuh ke seluruh fitur, ubah password, dan hapus data permanen | 

Karena hanya ada satu pengguna, MVP tidak memerlukan manajemen peran maupun pembedaan hak akses. Dukungan multi-pengguna dan pembedaan peran dapat ditambahkan di fase 2 apabila usaha berkembang dan memiliki tambahan pengrajin/karyawan.

## 5. Ruang Lingkup

**Masuk MVP**

* Login (akun tunggal)

* Data master produk dan bahan

* Pencatatan stok masuk, keluar, penjualan, dan penyesuaian

* Produksi (batch) dan pesanan custom versi sederhana

* Dashboard

* Monitoring

* Notifikasi

* Laporan

**Di luar MVP** (bisa jadi fase 2)

* Integrasi Shopee, Tokopedia, atau Instagram

* Pembayaran, kasir, dan struk

* Scan barcode atau QR

* Multi-gudang atau multi-cabang

* iOS dan versi web

* Akuntansi penuh, piutang, dan data pelanggan

* Multi-pengguna, manajemen peran, dan pembedaan hak akses

## 6. Alur Utama

1. **Catat penjualan:** Beranda → tombol Catat → Penjualan → pilih produk → isi jumlah → Simpan. Stok produk jadi berkurang.

2. **Catat bahan masuk:** Catat → Bahan Masuk → pilih bahan → isi jumlah → Simpan. Stok bahan bertambah.

3. **Produksi:** Produksi → Batch Baru → pilih produk dan jumlah target → Mulai → saat selesai tekan Selesai. Stok produk jadi bertambah dan bahan berkurang sesuai resep.

4. **Pesanan custom:** Produksi → Pesanan Custom → isi pemesan, deskripsi, jumlah, tenggat → aplikasi menunjukkan apakah bahan cukup → ditautkan ke batch produksi.

5. **Respons notifikasi:** stok bahan menipis → notifikasi muncul → ketuk → detail bahan → catat pembelian.

6. **Tinjau laporan:** Laporan → pilih jenis dan periode → lihat → ekspor atau bagikan.

## 7. Kebutuhan Fungsional

Prioritas memakai MoSCoW: **M** (wajib), **S** (sebaiknya ada), **C** (opsional).

### 7.1 Login

| ID | Kebutuhan | Prioritas | Status terhadap codebase |
| ----- | ----- | ----- | ----- |
| FR-01 | Login username/password melalui backend; sesi dipulihkan memakai token aman | M | ✅ Terimplementasi; API login dan `/me` berhasil diuji terhadap Turso. Sesi token disimpan via secure storage. |
| FR-02 | Satu akun pemilik; tanpa pendaftaran publik atau manajemen multi-pengguna | M | ✅ Seed akun tunggal tersedia; tabel autentikasi `keikaicraft_users` terpisah. |
| FR-03 | Logout dan ganti password | M | ✅ Endpoint/backend dan alur UI tersedia; logout menghapus token lokal. |


### 7.2 Data Master

| ID | Kebutuhan | Prioritas | Status terhadap codebase |
| ----- | ----- | ----- | ----- |
| FR-10 | Produk dengan nama, kategori, harga, stok minimum; varian menjadi item terpisah | M | ✅ CRUD produk terhubung ke API/Turso dan sudah diuji melalui HTTP; foto produk bersifat opsional dan belum dibuat. |
| FR-11 | Bahan dengan nama, satuan, stok/minimum, harga beli | M | ✅ CRUD bahan terhubung ke API/Turso dan sudah diuji melalui HTTP; transaksi perubahan stok belum termasuk Data Master. |
| FR-12 | Resep bahan per produk untuk hitung pemakaian | S | ✅ Resep disimpan bersama produk di Turso, divalidasi terhadap bahan yang tersedia, dan sudah diuji melalui HTTP. Integrasi pengurangan stok produksi belum dibuat. |
| FR-13 | Arsipkan produk/bahan tanpa menghapus riwayat | S | — Dikeluarkan dari cakupan atas permintaan pengguna. Penghapusan permanen dengan konfirmasi menggantikan arsip, sehingga tidak menjamin pelestarian riwayat. |


### 7.3 Pencatatan Stok

| ID | Kebutuhan | Prioritas | Status terhadap codebase |
| ----- | ----- | ----- | ----- |
| FR-20 | Catat bahan masuk beserta jumlah, tanggal, alasan | M | 🟡 Form dan perubahan state tersedia secara lokal; tidak persisten. |
| FR-21 | Catat bahan keluar/koreksi dengan alasan | M | 🟡 Form lokal tersedia; belum ada transaksi backend. |
| FR-22 | Catat penjualan produk, jumlah, tanggal, saluran, dan harga | M | 🟡 Ada aksi penjualan pada pencatatan lokal; harga/saluran dan data penjualan belum dicatat sebagai transaksi lengkap. |
| FR-23 | Penyesuaian stok opname dengan alasan | M | 🟡 Alur opname lokal tersedia; belum persisten. |
| FR-24 | Riwayat mutasi; koreksi melalui mutasi baru | M | 🟡 Riwayat/state lokal tersedia; tidak ada tabel/transaksi backend. |
| FR-25 | Tombol jumlah +/− dan ulangi catatan terakhir | S | 🟡 Tersedia di form lokal; tidak menyimpan lintas sesi. |


### 7.4 Produksi dan Pesanan Custom

| ID | Kebutuhan | Prioritas | Status terhadap codebase |
| ----- | ----- | ----- | ----- |
| FR-30 | Batch produksi dengan produk, target, tanggal, dan status | M | 🟡 UI/controller lokal tersedia dengan status batch; belum tersimpan di database. |
| FR-31 | Penyelesaian batch menambah stok produk dan mengurangi bahan sesuai resep/manual | M | 🟡 Logika simulasi lokal tersedia; belum terintegrasi dengan data master/stok persisten. |
| FR-32 | Pesanan custom dengan pemesan, deskripsi, jumlah, harga, tenggat, status, batch | S | 🟡 Form/status lokal tersedia; tidak persisten. |
| FR-33 | Peringatan kecukupan bahan | S | 🟡 Pemeriksaan berbasis data dummy/lokal tersedia; bukan validasi server. |


### 7.5 Dashboard

| ID | Kebutuhan | Prioritas | Status terhadap codebase |
| ----- | ----- | ----- | ----- |
| FR-40 | Kartu total stok, bahan menipis, penjualan hari ini, produksi berjalan | M | 🟡 UI dan agregasi tersedia dari data dummy lokal, bukan database/transaksi nyata. |
| FR-41 | Daftar perhatian stok dan tenggat pesanan | M | 🟡 UI/data dummy tersedia. |
| FR-42 | Pintasan penjualan, bahan masuk, produksi | M | 🟡 Pintasan UI tersedia; tidak semua alur terhubung ke penyimpanan permanen. |
| FR-43 | Grafik tren penjualan 7/30 hari | S | 🟡 Grafik dan pemilih rentang tersedia memakai data dummy. |


### 7.6 Monitoring

| ID | Kebutuhan | Prioritas | Status terhadap codebase |
| ----- | ----- | ----- | ----- |
| FR-50 | Daftar stok dengan pencarian, filter, dan status | M | 🟡 UI/filter/status berjalan atas data dummy lokal. |
| FR-51 | Detail item, stok minimum, riwayat | M | 🟡 Rincian dan riwayat ditampilkan lokal; tidak berasal dari penyimpanan persisten. |
| FR-52 | Daftar batch dan pesanan berdasarkan status | M | 🟡 Tampilan/filter status tersedia memakai data lokal/dummy. |
| FR-53 | Filter rentang tanggal dan tipe mutasi | S | 🟡 Filter controller/UI tersedia di atas riwayat dummy/lokal. |


### 7.7 Notifikasi

| ID | Kebutuhan | Prioritas | Status terhadap codebase |
| ----- | ----- | ----- | ----- |
| FR-60 | Push notification untuk stok minimum dengan pencegahan spam | M | ❌ Belum ada integrasi push/FCM atau pengiriman backend. |
| FR-61 | Pemberitahuan ketika stok habis | M | 🟡 Item pemberitahuan dapat dibuat dari data lokal; bukan push dan bukan sinkronisasi transaksi. |
| FR-62 | Pusat notifikasi in-app dan status dibaca | M | 🟡 UI/controller lokal tersedia; status tidak tersimpan lintas sesi/backend. |
| FR-63 | Pengingat tenggat H-2 dan hari H | S | 🟡 Data dummy tenggat ditampilkan; tidak ada penjadwal/pengiriman pengingat nyata. |
| FR-64 | Pengaturan jenis notifikasi | S | 🟡 Toggle state tersedia lokal; tidak tersimpan persisten. |
| FR-65 | Pengingat harian pencatatan | C | ❌ Belum diimplementasikan. |


### 7.8 Laporan

| ID | Kebutuhan | Prioritas | Status terhadap codebase |
| ----- | ----- | ----- | ----- |
| FR-70 | Laporan stok produk dan bahan | M | 🟡 UI/agregasi tersedia dari snapshot dummy/lokal. |
| FR-71 | Laporan penjualan per periode/produk/kategori dan produk terlaris | M | 🟡 Ringkasan tersedia dari data dummy; bukan data transaksi aktual. |
| FR-72 | Laporan pembelian dan pemakaian bahan | M | 🟡 Ringkasan lokal/dummy tersedia. |
| FR-73 | Laporan batch dan produk selesai per periode/produk | S | 🟡 Ringkasan lokal/dummy tersedia. |
| FR-74 | Ekspor PDF/CSV dan berbagi WhatsApp | S | 🟡 Ekspor CSV (empat berkas) dan PDF sudah berjalan dari halaman Laporan dengan data backend/lokal dan sudah diuji; berbagi ke WhatsApp belum dibuat. |
| FR-75 | Estimasi laba kotor dari harga bahan | C | ❌ Belum ada perhitungan laba kotor. |


## 8. Model Data (Tingkat Tinggi)

| Entitas | Isi utama | 
| ----- | ----- | 
| users | id, username, password_hash, token_notifikasi_perangkat | 
| products | id, nama, kategori, harga_jual, stok_saat_ini, stok_min, foto, diarsipkan | 
| materials | id, nama, satuan, stok_saat_ini, stok_min, harga_beli_terakhir, diarsipkan | 
| product_materials (resep) | product_id, material_id, jumlah_per_pcs | 
| stock_movements | id, jenis_item (produk atau bahan), item_id, tipe (masuk, keluar, jual, produksi, opname), jumlah, catatan, waktu | 
| sales | id, product_id, jumlah, harga, saluran, tanggal | 
| production_batches | id, product_id, target, status, mulai, selesai | 
| custom_orders | id, pemesan, deskripsi, jumlah, harga, tenggat, status, batch_id | 
| notifications | id, jenis, item_id, pesan, dibaca, waktu | 

**Aturan inti:** stok saat ini disimpan di kolom item untuk kecepatan baca, dan setiap perubahannya selalu ditulis bersama satu baris `stock_movements` dalam satu transaksi database. Dengan begitu stok bisa diaudit dan dihitung ulang kapan saja.

**Catatan skema single-user:** kolom referensi pengguna (`user_id` atau `pengrajin`) pada tabel transaksi tidak diperlukan di MVP karena aplikasi hanya digunakan oleh satu akun tunggal, dan dapat ditambahkan melalui migrasi skema di fase 2 bila dibutuhkan.

## 9. Kebutuhan Non-Fungsional

* **Kemudahan pakai:** seluruh antarmuka berbahasa Indonesia, font dan tombol besar, aksi umum maksimal 3 ketukan, bisa dipakai satu tangan.

* **Performa:** layar utama tampil dalam 2 detik pada WiFi rumah atau 4G; penyimpanan catatan terasa instan.

* **Keandalan:** catatan tidak boleh hilang. Bila koneksi putus, catatan masuk antrean lokal dan terkirim otomatis saat online (S). Database dicadangkan berkala.

* **Keamanan:** HTTPS, password di-hash (Argon2), token sesi, validasi input di server, dan tidak ada pendaftaran publik.

* **Kompatibilitas:** Android 8.0 ke atas (asumsi).

* **Biaya:** memakai layanan gratis atau murah, karena bebannya sangat kecil: 1 pengguna dan puluhan transaksi per hari.

* **Perawatan:** kode modular dan skema database bermigrasi, supaya mudah dikembangkan ke fase 2.

## 10. Arsitektur Teknis (Tingkat Tinggi)

**Alur:** aplikasi Flutter (Android) → HTTPS REST/JSON → backend Rust → Turso (libSQL). Notifikasi push lewat Firebase Cloud Messaging (FCM).

| Lapisan | Pilihan | Catatan | 
| ----- | ----- | ----- | 
| Frontend | Flutter | Rekomendasi: Riverpod untuk state, cache lokal (drift atau sqflite) untuk antrean offline | 
| Backend | Rust (Axum, Tokio, klien libsql) | Modul: auth, items, stock, production, orders, reports, notifications | 
| Database | Turso | Migrasi skema berversi; cadangan berkala | 
| Notifikasi | FCM | Backend memeriksa batas stok setiap kali ada mutasi, lalu mengirim push ke perangkat pengguna. Tidak perlu penjadwal terpisah | 
| Hosting backend | VPS kecil atau platform container | Laptop di rumah tidak disarankan jadi server karena tidak selalu menyala dan IP berubah | 

**Soal jaringan rumah:** karena data disimpan di cloud, pengguna cukup memakai WiFi rumah (1 router, 1 WiFi) atau data seluler. Tidak ada server lokal yang perlu dijaga. Detail ini dibahas di dokumen desain jaringan.

**Distribusi aplikasi:** pemasangan APK langsung atau internal testing di Play Console, tanpa perlu rilis publik di Play Store (asumsi).

## 11. Prinsip UX dan Daftar Layar

* Beranda berisi dashboard, dengan tombol **Catat** menonjol karena pencatatan adalah kebiasaan yang harus dibangun.

* Bahasa sehari-hari, tanpa istilah akuntansi. Contoh: “Bahan Masuk”, bukan “Mutasi Persediaan”.

* Status berwarna disertai teks: hijau Aman, kuning Menipis, merah Habis.

**Navigasi bawah:** Beranda, Stok, Produksi, Laporan. Notifikasi dan Pengaturan diakses dari ikon di bagian atas.

**Layar:** Login, Beranda, Catat (penjualan, bahan masuk, koreksi), Stok (tab Produk dan Bahan), Detail Item, Produksi (tab Batch dan Custom), Form Batch, Form Pesanan Custom, Laporan, Pusat Notifikasi, Pengaturan dan Akun.

## 12. Rencana Rilis (Usulan)

| Tahap | Perkiraan | Hasil | 
| ----- | ----- | ----- | 
| 1\. Fondasi | Minggu 1 sampai 2 | Desain UI, skema database, login, data master | 
| 2\. Pencatatan dan monitoring | Minggu 3 sampai 4 | Stok masuk, keluar, penjualan, opname, daftar stok, riwayat | 
| 3\. Produksi dan dashboard | Minggu 5 sampai 6 | Batch, pesanan custom, resep, dashboard | 
| 4\. Notifikasi dan laporan | Minggu 7 sampai 8 | Push stok menipis, laporan, ekspor | 
| 5\. Uji coba | Minggu 9 sampai 10 | Dipakai langsung oleh pemilik/pengrajin di kondisi nyata, perbaikan, rilis APK v1.0 | 

Jadwal perlu disesuaikan dengan tenggat akademik dan waktu pengerjaan Anda.

## 13. Risiko, Asumsi, dan Pertanyaan Terbuka

### Risiko

| Risiko | Mitigasi | 
| ----- | ----- | 
| Pengrajin malas atau lupa mencatat, sehingga data tidak akurat | Pencatatan super cepat, pengingat harian, kebiasaan dilatih saat uji coba | 
| Internet rumah putus saat mencatat | Antrean offline sederhana (bagian 9) | 
| Resep bahan terlalu rumit diisi | Resep dibuat opsional; pemakaian bahan boleh diisi manual | 
| Cakupan melebar karena banyak fitur menarik | Pegang batas MVP di bagian 5; ide baru masuk daftar fase 2 | 
| Kurang pengalaman Rust di backend | Mulai dari endpoint sederhana, pola modul yang seragam | 

### Asumsi yang dipakai

* Aplikasi hanya digunakan oleh satu pengguna (satu akun tunggal) pada perangkat Android utama.

* Satu bahan memakai satu satuan tetap; belum ada konversi (mis. beli per pak, pakai per pcs).

* Varian produk dibuat sebagai produk terpisah.

* Penjualan hanya dicatat manual, tidak sinkron dengan marketplace.

* Aplikasi dipakai di Android 8.0 ke atas.

* Mata uang rupiah, satu zona waktu (WIB), satu lokasi penyimpanan.

### Pertanyaan terbuka

1. Apakah perlu konversi satuan bahan (beli per pak, pakai per pcs)? perlu

2. Apakah harga beli bahan dan estimasi laba perlu ada di MVP? perlu

3. Apakah foto produk diperlukan? bisa

4. Apakah sudah punya hosting atau domain, atau perlu direkomendasikan? lokal app (.apk) aja

5. Untuk pesanan custom dalam jumlah banyak: apakah cukup satu pesanan satu batch, atau perlu dipecah? satu aja

## 14. Kaitan dengan Enam Tugas Proyek

| Tugas | Peran PRD ini | 
| ----- | ----- | 
| 1\. Inventarisasi kebutuhan infrastruktur TI | Bagian 9 dan 10 jadi dasar daftar perangkat, layanan cloud, dan akun | 
| 2\. Analisis kebutuhan dan rekayasa sistem | Bagian 2 sampai 8 siap dikembangkan jadi use case, diagram alur, dan ERD | 
| 3\. Arsitektur infrastruktur TI | Bagian 10 jadi dasar diagram arsitektur | 
| 4\. Desain jaringan dan manajemen jaringan | Berangkat dari kondisi 1 router, 1 WiFi, laptop, dan HP | 
| 5\. Implementasi platform mobile | Bagian 7, 11, dan 12 jadi acuan pengembangan | 
| 6\. Laporan akademik dan artikel ilmiah | Bagian 3 dan 5 jadi bahan latar belakang, tujuan, dan pengujian | 

Setelah PRD ini disetujui, dokumen berikutnya bisa dikerjakan satu per satu sesuai urutan tugas.