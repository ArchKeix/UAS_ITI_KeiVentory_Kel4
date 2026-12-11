import '../domain/app_user.dart';

/// Kegagalan autentikasi yang dapat ditampilkan ke pengguna.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Kontrak repository autentikasi.
///
/// Saat ini diimplementasikan oleh [MockAuthRepository] (simulasi lokal).
/// Bila backend Rust siap, cukup tambahkan implementasi API baru tanpa
/// mengubah UI maupun controller.
abstract interface class AuthRepository {
  Future<AppUser?> currentUser();

  Future<AppUser> login({
    required String username,
    required String password,
  });

  Future<AppUser> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<void> logout();
}
