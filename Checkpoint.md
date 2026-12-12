# Checkpoint Proyek Keikaicraft Inventory

## Ringkasan kondisi

Aplikasi mempunyai frontend Flutter dengan prototipe beberapa layar inventaris, dashboard, monitoring, produksi, notifikasi, laporan, dan data master. Sebagian besar fitur operasional masih berjalan memakai state lokal dan/atau data dummy; belum terhubung ke penyimpanan inventaris persisten/backend. Backend Rust saat ini berfokus pada autentikasi single-user dengan Turso/libSQL.

Status pada bagian 7 PRD sudah diselaraskan dengan bukti implementasi di codebase. Status `🟡` berarti UI/logika prototipe ada, tetapi belum memenuhi implementasi produksi/persisten penuh. Status `❌` berarti kebutuhan belum diimplementasikan secara fungsional. Login merupakan bagian yang paling lengkap dan endpoint-nya pernah diuji terhadap database.

## Status fitur PRD

### 7.1 Login
- FR-01 ✅ Login API username/password, JWT dan pemulihan sesi tersedia; login dan `/me` pernah lolos uji integrasi.
- FR-02 ✅ Seed akun tunggal tersedia. Tabel khusus autentikasi: `keikaicraft_users`.
- FR-03 ✅ Endpoint/logout/ganti password serta alur UI tersedia. Perlu uji alur menyeluruh lagi setelah konfigurasi database terkini.

### 7.2 Data Master
- FR-10 🟡 CRUD produk lokal termasuk kategori/harga/stok minimum; foto belum tersedia dan belum persisten.
- FR-11 🟡 Form/state bahan lokal; belum tersimpan ke backend.
- FR-12 🟡 Model dan UI resep ada secara lokal; belum menjadi data persisten terintegrasi.
- FR-13 🟡 Arsip lokal tersedia; tidak persisten lintas sesi.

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

- Backend memuat endpoint `/health`, `/api/auth/login`, `/api/auth/me`, `/api/auth/change-password`, `/api/auth/logout`.
- Seed admin menggunakan Argon2id dan tabel `keikaicraft_users`.
- Login API dan pembacaan profil token sebelumnya berhasil diuji. Uji tersebut hanya membuktikan autentikasi, bukan fitur inventaris.
- `cargo test` pernah berhasil (belum ada unit test backend).
- `flutter analyze` pernah lulus setelah perubahan auth, tetapi tes Flutter keseluruhan pernah gagal pada 7 tes yang mencakup tes autentikasi demo lawas dan isu layout/notifikasi di fitur lain. Jangan anggap seluruh aplikasi sudah lulus tes.
- Dashboard dan inventory repository secara eksplisit memakai `DashboardDummyData`; production, notifikasi, master data dan pencatatan stok juga memakai state lokal.

## Batasan penting

- Status fitur menilai kondisi codebase yang diperiksa, bukan klaim aplikasi siap produksi atau 100% memenuhi PRD.
- Jangan menandai fitur prototipe sebagai selesai/berjalan 100% sebelum terintegrasi dengan database, diuji pada alur UI, dan tes relevannya lulus.
- Kredensial awal yang pernah dibuat: username `admin`, password `admin123`. Ganti dengan password kuat sebelum pemakaian nyata.
- Jangan commit `.env` atau membagikan `DATABASE_TOKEN`/`JWT_SECRET`.
- Frontend membutuhkan `API_BASE_URL` saat build/run. Backend perlu berjalan pada alamat yang dapat dijangkau perangkat; APK tidak menjalankan backend secara otomatis.

## Langkah berikut yang disarankan

1. Tambahkan migrasi tabel inventaris dan repository/backend API untuk master produk/bahan.
2. Hubungkan Flutter ke API dan persistensikan perubahan master.
3. Implementasikan transaksi stok dan riwayat secara atomik di database.
4. Integrasikan produksi/pesanan dengan stok/resep melalui transaksi database.
5. Ganti dashboard, monitoring, notifikasi, dan laporan agar memakai data backend nyata.
6. Buat ekspor CSV/PDF dan integrasi notifikasi bila masih masuk ruang lingkup.
7. Perbarui/tambahkan tes integrasi dan UI; selesaikan tes yang gagal sebelum menyebut cakupan penuh.
