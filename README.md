# Keikaicraft Inventory

Aplikasi manajemen inventaris untuk usaha aksesoris handmade Keikaicraft. Proyek ini terdiri dari aplikasi Android/Flutter (`frontend`) dan REST API Rust (`backend`) dengan database Turso/libSQL.

> **Status:** beberapa fitur sudah terhubung ke backend, tetapi tidak semua alur operasional terintegrasi penuh. Dashboard, monitoring, dan sebagian alur masih dapat menggunakan data demo/lokal. Lihat [batasan fitur](#status-dan-batasan) sebelum memakai data produksi.

## Fitur

- Login akun tunggal, pemulihan sesi, logout, dan ganti password.
- Data master produk, bahan, dan resep melalui API.
- Beranda, monitoring stok, produksi/pesanan, notifikasi, dan laporan.
- Ekspor laporan PDF dan CSV.
- Antarmuka responsif untuk Android dan web.

## Arsitektur

```text
Android / Web (Flutter)  ── REST/JSON ──>  Rust API (Axum)  ──>  Turso / libSQL
```

Backend tidak disertakan di dalam APK. Untuk penggunaan dengan data server, API harus sudah berjalan dan dapat dijangkau perangkat melalui HTTPS.

## Persyaratan

- Flutter SDK yang memenuhi batas SDK di `frontend/pubspec.yaml` (Dart `^3.14.3`).
- Rust toolchain/Cargo untuk menjalankan backend.
- Database Turso/libSQL dan konfigurasi environment untuk mode server.

## Menjalankan aplikasi

### Frontend lokal / demo

```bash
cd frontend
flutter pub get
flutter run -d chrome
```

Tanpa `API_BASE_URL`, beberapa repository menggunakan data lokal/demo. Login demo dapat digunakan pada implementasi mock yang mendukungnya: username `keikaicraft`, password `keika123`. Mode API memakai akun yang dibuat melalui langkah backend di bawah, bukan akun demo tersebut.

### Backend dan akun tunggal

Buat `.env` di root proyek (jangan commit) dengan nilai yang sesuai:

```dotenv
DATABASE_URL=libsql://<database>.turso.io
DATABASE_TOKEN=<token>
JWT_SECRET=<random-secret-minimal-32-characters>
# Opsional:
ACCESS_TOKEN_MINUTES=120
CORS_ORIGINS=http://localhost:3000
```

Lalu siapkan akun dan jalankan API:

```bash
cd backend
cargo run --bin seed-admin -- NAMA_USERNAME PASSWORD_KUAT
cargo run --bin keikaicraft-api
```

Backend membaca `.env` dari root proyek. Migrasi database dijalankan otomatis saat backend dimulai. Jangan gunakan kredensial contoh; simpan rahasia dengan aman dan gunakan HTTPS untuk deployment.

Untuk menghubungkan Flutter ke API, berikan URL ketika menjalankan atau membangun aplikasi:

```bash
cd frontend
flutter run --dart-define=API_BASE_URL=https://alamat-api
```

Android Emulator yang mengakses backend di komputer host dapat memakai `http://10.0.2.2:3000` untuk pengembangan. Alamat HTTP lokal bukan konfigurasi produksi; gunakan HTTPS untuk APK yang dibagikan.

## Mengunduh / membuat APK Android

### Mengunduh APK yang sudah tersedia di repositori

Jika proyek ini diunduh sebagai ZIP atau di-clone, APK hasil build yang tersedia berada di:

[`frontend/build/app/outputs/flutter-apk/app-release.apk`](frontend/build/app/outputs/flutter-apk/app-release.apk)

Buka tautan tersebut di GitHub untuk mengunduh bila berkas build memang disertakan pada salinan repositori. Jika tautannya tidak tersedia (folder `build/` biasanya tidak disimpan di Git), buat APK sendiri dengan langkah berikut. APK ini tidak otomatis mencakup atau menjalankan backend.

### Membuat APK dari source

Dari direktori proyek:

```bash
cd frontend
flutter pub get
flutter build apk --release --dart-define=API_BASE_URL=https://alamat-api
```

Hasilnya:

```text
frontend/build/app/outputs/flutter-apk/app-release.apk
```

Untuk APK mode lokal/demo tanpa URL API:

```bash
cd frontend
flutter build apk --release
```

Untuk memasang, pindahkan APK ke perangkat Android (misalnya lewat kabel USB, Drive, atau tautan unduhan), buka berkas APK, lalu izinkan instalasi dari sumber tersebut jika Android memintanya. Bagikan hanya APK yang dibuat untuk konfigurasi server yang benar. Build release pada konfigurasi Android proyek saat ini memakai signing debug; untuk distribusi resmi/Play Store, siapkan signing key release sendiri dan jangan membagikan kunci privat.

## Pemeriksaan

```bash
cd frontend
flutter analyze
flutter test
```

```bash
cd backend
cargo test --locked -- --test-threads=1
```

## Struktur proyek

```text
backend/   Rust Axum API, autentikasi, endpoint, migrasi database
frontend/  Aplikasi Flutter, halaman, state/controller, repository, ekspor laporan
```

## Status dan batasan

- Autentikasi single-user dan Data Master mempunyai integrasi backend.
- Backend juga menyediakan endpoint untuk stok, produksi, dashboard, monitoring, notifikasi, dan laporan; keberadaan endpoint tidak berarti semua layar Flutter sudah memakai API tersebut.
- Sebagian tampilan/alur masih memakai data lokal atau dummy; pastikan integrasi dan data yang dipakai sesuai kebutuhan sebelum penggunaan operasional.
- Push notification FCM dan pengingat terjadwal belum tersedia.
- Backend harus dideploy terpisah; APK hanya berisi aplikasi Flutter.

Detail endpoint tersedia di [`backend/README.md`](backend/README.md), sedangkan dokumentasi frontend ada di [`frontend/README.md`](frontend/README.md).
