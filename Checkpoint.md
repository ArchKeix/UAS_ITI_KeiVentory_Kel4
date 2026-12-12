# Checkpoint Proyek Keikaicraft Inventory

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
