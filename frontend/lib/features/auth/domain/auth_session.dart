import 'app_user.dart';

/// Data sesi login yang disimpan agar login tetap aktif setelah aplikasi ditutup.
class AuthSession {
  const AuthSession({required this.user, required this.issuedAt});

  final AppUser user;
  final DateTime issuedAt;

  /// Dibuat sebagai snapshot tanpa hash password agar tidak ikut tersimpan
  /// sebagai sesi aktif di penyimpanan.
  AppUser get publicUser => user.copyWith(passwordHash: '');

  Map<String, dynamic> toJson() => {
    'user': publicUser.toJson(),
    'issuedAt': issuedAt.toIso8601String(),
  };

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    return AuthSession(
      user: AppUser.fromJson(json['user'] as Map<String, dynamic>),
      issuedAt: DateTime.parse(json['issuedAt'] as String),
    );
  }
}
