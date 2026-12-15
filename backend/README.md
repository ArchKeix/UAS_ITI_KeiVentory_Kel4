# Keikaicraft auth API

Backend autentikasi single-user: Axum + Turso/libSQL, JWT bearer token, password Argon2id. Tidak membuat akun default ataupun endpoint pendaftaran.

## Konfigurasi

Simpan di `.env` pada root proyek (jangan commit file ini): `DATABASE_URL`, `DATABASE_TOKEN`, `JWT_SECRET` (minimal 32 karakter acak), `ACCESS_TOKEN_MINUTES` (opsional, default 120), dan `CORS_ORIGINS` (comma-separated origin; `*` untuk semua saat pengembangan). Backend membaca file tersebut ketika dijalankan dari root proyek.

## Skema database

Skema dibuat dan dimigrasikan otomatis oleh backend saat start
(`src/migrations.rs`, idempoten). Tidak ada lagi berkas SQL yang perlu
dijalankan manual: tabel `master_*`, `stock_movements`, `master_sales`,
`app_batches`/`app_orders`, tabel riwayat (`sales`, `production_batches`,
`custom_orders`, `notifications`, `notification_settings`), index, dan seluruh
view `v_dashboard_*`/`v_monitoring_*`/`v_report_*` disiapkan di sana.

## Siapkan akun tunggal

```sh
cd backend
cargo run --bin seed-admin -- NAMA_USERNAME PASSWORD_KUAT
cargo run --bin keikaicraft-api
```

Perintah seed membuat tabel `keikaicraft_users` dan akun, atau mengganti hash password akun username tersebut jika sudah ada. Tabel ini terpisah dari tabel `users` yang mungkin sudah digunakan aplikasi lain; sebaiknya gunakan database Turso khusus Keikaicraft. Password hanya dipakai sebagai argumen saat eksekusi, disimpan sebagai hash Argon2id. Tidak ada kredensial yang ditanam di source.

## Endpoint

- `POST /api/auth/login` `{ "username", "password" }` → access token dan profil.
- `GET /api/auth/me` → profil dengan header `Authorization: Bearer <token>`.
- `POST /api/auth/change-password` `{ "current_password", "new_password" }` → token baru.
- `POST /api/auth/logout` → 204; token dihapus oleh klien (JWT access token stateless).
- `GET /health`.

Gunakan HTTPS pada deployment. JWT mengandung expiry; logout menghapus token lokal. Untuk pencabutan token server-side diperlukan revocation store/refresh-token di fase berikutnya.

## Flutter

Jalankan frontend dengan `--dart-define=API_BASE_URL=https://alamat-api` (contoh lokal Android emulator: `http://10.0.2.2:3000`). Token disimpan di secure storage platform. Untuk APK produksi gunakan URL HTTPS yang dapat diakses perangkat; backend harus berjalan dan tidak otomatis disertakan di dalam APK. HTTP lokal hanya untuk pengembangan dan memerlukan konfigurasi cleartext Android yang sesuai.
