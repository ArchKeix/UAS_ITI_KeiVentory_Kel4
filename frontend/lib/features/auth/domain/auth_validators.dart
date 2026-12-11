/// Validator input form autentikasi.
///
/// Sekaligus menjadi referensi aturan yang nantinya disepakati dengan backend.
abstract final class AuthValidators {
  static const int usernameMinLength = 3;
  static const int usernameMaxLength = 32;
  static const int passwordMinLength = 8;

  static final RegExp _usernamePattern = RegExp(r'^[a-zA-Z0-9._]+$');

  /// Username: wajib, 3–32 karakter, tanpa spasi, hanya huruf/angka/./_
  static String? username(String? value) {
    final String v = (value ?? '').trim();
    if (v.isEmpty) return 'Username wajib diisi.';
    if (v.length < usernameMinLength) {
      return 'Username minimal $usernameMinLength karakter.';
    }
    if (v.length > usernameMaxLength) {
      return 'Username maksimal $usernameMaxLength karakter.';
    }
    if (v.contains(' ')) return 'Username tidak boleh mengandung spasi.';
    if (!_usernamePattern.hasMatch(v)) {
      return 'Gunakan hanya huruf, angka, titik, atau garis bawah.';
    }
    return null;
  }

  /// Password login: wajib diisi.
  static String? loginPassword(String? value) {
    if ((value ?? '').isEmpty) return 'Password wajib diisi.';
    return null;
  }

  /// Password baru untuk ganti password.
  static String? newPassword(String? value) {
    final String v = value ?? '';
    if (v.isEmpty) return 'Password baru wajib diisi.';
    if (v.length < passwordMinLength) {
      return 'Password minimal $passwordMinLength karakter.';
    }
    if (v.contains(' ')) return 'Password tidak boleh mengandung spasi.';
    if (!RegExp(r'[A-Za-z]').hasMatch(v)) {
      return 'Password harus memuat minimal satu huruf.';
    }
    if (!RegExp(r'[0-9]').hasMatch(v)) {
      return 'Password harus memuat minimal satu angka.';
    }
    return null;
  }

  /// Konfirmasi password baru: harus sama dengan [newPasswordValue].
  static String? confirmPassword(String? value, String newPasswordValue) {
    if ((value ?? '').isEmpty) return 'Konfirmasi password wajib diisi.';
    if (value != newPasswordValue) return 'Konfirmasi password tidak sama.';
    return null;
  }

  /// Password baru tidak boleh sama dengan password lama.
  static String? differentFromOld(String? newValue, String oldValue) {
    if ((newValue ?? '').isNotEmpty && newValue == oldValue) {
      return 'Password baru harus berbeda dari password lama.';
    }
    return null;
  }
}
