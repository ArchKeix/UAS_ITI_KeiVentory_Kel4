# Keikaicraft Inventory — Frontend

Modul autentikasi dan Dashboard (Beranda) Keikaicraft Inventory (Flutter) dengan
simulasi lokal. Tidak ada koneksi ke backend Rust maupun database Turso.

## Fitur

- Login username + password, validasi input, dan show/hide password.
- Sesi login tetap aktif setelah aplikasi ditutup (`shared_preferences`).
- Logout dengan dialog konfirmasi dan penghapusan sesi.
- Ganti password (password lama, baru, konfirmasi).
- Dashboard (Beranda) berbasis data dummy lokal:
  - Total stok produk jadi, jumlah bahan menipis, penjualan hari ini
    (jumlah produk + nominal Rupiah), dan produksi yang sedang berjalan.
  - Daftar bahan yang perlu diperhatikan, peringatan stok habis/menipis, dan
    pesanan custom yang mendekati tenggat.
  - Pintasan aksi cepat: Catat Penjualan, Bahan Masuk, Mulai Produksi.
  - Grafik tren penjualan 7 & 30 hari.
  - Tata letak responsif dari ponsel hingga desktop.

## Akun demo

| Field    | Nilai       |
| -------- | ----------- |
| Username | `keikaicraft` |
| Password | `keika123`  |

Password disimpan sebagai hash SHA-256 (lokal), bukan teks polos.

## Menjalankan (Chrome)

```powershell
cd frontend
D:\devflutter\flutter\bin\flutter.bat pub get
D:\devflutter\flutter\bin\flutter.bat run -d chrome
```

Bila `flutter` sudah ada di `PATH`, cukup `flutter run -d chrome`.

## Pemeriksaan

```powershell
D:\devflutter\flutter\bin\flutter.bat analyze
D:\devflutter\flutter\bin\flutter.bat test
```

## Struktur

```
lib/
├── main.dart                     # Titik masuk
├── app/                          # Bootstrap, AuthScope, AuthGate, splash
├── core/
│   ├── theme/                    # Warna, tema neo-brutalism, spacing
│   └── widgets/                  # Komponen reusable (field, tombol, kartu, dll.)
└── features/
    ├── auth/
    │   ├── domain/               # Model, sesi, validasi, hash password
    │   ├── data/                 # Repository (mock) + penyimpanan lokal
    │   ├── application/          # AuthController (state)
    │   └── presentation/         # Halaman & widget auth
    └── dashboard/
        ├── domain/               # Model data dashboard (produk, bahan, produksi,
        │                         #   pesanan custom, tren) + agregasi
        ├── data/                 # Repository lokal + data dummy
        ├── application/          # DashboardController (state, rentang grafik)
        └── presentation/
            ├── pages/            # DashboardPage
            ├── widgets/          # Kartu statistik, aksi cepat, grafik, panel perhatian
            └── dashboard_format.dart  # Format Rupiah, angka, & tanggal Indonesia
```
