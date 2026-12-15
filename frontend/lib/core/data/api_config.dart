/// Konfigurasi backend API.
///
/// Alamat ditetapkan saat build/run:
/// `flutter run --dart-define=API_BASE_URL=https://alamat-api`.
const String kApiBaseUrl = String.fromEnvironment('API_BASE_URL');

/// `true` bila aplikasi dijalankan dengan alamat API, sehingga seluruh fitur
/// membaca/menulis data backend (Turso). Bila `false` (mis. saat pengujian),
/// aplikasi memakai data simulasi lokal.
bool get hasApiBaseUrl => kApiBaseUrl.trim().isNotEmpty;
