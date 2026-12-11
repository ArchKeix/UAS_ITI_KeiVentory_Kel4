import '../domain/app_user.dart';
import '../domain/auth_session.dart';
import '../domain/password_hasher.dart';
import 'auth_local_storage.dart';
import 'auth_repository.dart';

/// Simulasi autentikasi lokal tanpa backend/database.
///
/// Akun tunggal (PRD §4): pemilik/pengrajin Keikaicraft.
/// Kredensial demo:
///   username: keikaicraft
///   password: keika123
///
/// Password disimpan sebagai hash agar tidak tersimpan polos.
/// Perubahan password juga disimpan lokal sehingga tetap berlaku setelah
/// aplikasi dibuka kembali.
class MockAuthRepository implements AuthRepository {
  MockAuthRepository({
    required this.storage,
    this.networkDelay = const Duration(milliseconds: 600),
  });

  final AuthLocalStorage storage;

  /// Jeda buatan agar indikator loading terlihat realistis.
  final Duration networkDelay;

  static const String demoUsername = 'keikaicraft';
  static const String demoPassword = 'keika123';

  Future<void> _simulateDelay() async {
    if (networkDelay > Duration.zero) {
      await Future<void>.delayed(networkDelay);
    }
  }

  AppUser _seedUser() {
    return AppUser(
      id: 'usr-keikaicraft-01',
      username: demoUsername,
      displayName: 'Keikaicraft',
      role: 'Pemilik',
      passwordHash: PasswordHasher.hash(demoPassword),
    );
  }

  /// Akun tersimpan, atau seed default bila belum pernah ada.
  Future<AppUser> _resolveUser() async {
    AppUser? stored = await storage.readUser();
    if (stored == null) {
      final AppUser seed = _seedUser();
      await storage.writeUser(seed);
      stored = seed;
    }
    return stored;
  }

  @override
  Future<AppUser?> currentUser() async {
    final AuthSession? session = await storage.readSession();
    if (session == null) return null;

    final AppUser user = await _resolveUser();

    // Sesi hanya valid bila akun masih sama dengan yang terakhir login.
    if (session.user.username != user.username) {
      await storage.clearSession();
      return null;
    }
    return user;
  }

  @override
  Future<AppUser> login({
    required String username,
    required String password,
  }) async {
    await _simulateDelay();

    final AppUser user = await _resolveUser();
    final bool usernameMatches =
        username.trim().toLowerCase() == user.username.toLowerCase();
    final bool passwordMatches = PasswordHasher.verify(
      password: password,
      hash: user.passwordHash,
    );

    if (!usernameMatches || !passwordMatches) {
      throw const AuthException(
        'Username atau password salah. Silakan periksa kembali.',
      );
    }

    await storage.writeSession(
      AuthSession(user: user, issuedAt: DateTime.now()),
    );
    return user;
  }

  @override
  Future<AppUser> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _simulateDelay();

    final AuthSession? session = await storage.readSession();
    if (session == null) {
      throw const AuthException('Sesi tidak ditemukan. Silakan login ulang.');
    }

    final AppUser user = await _resolveUser();
    if (!PasswordHasher.verify(
      password: currentPassword,
      hash: user.passwordHash,
    )) {
      throw const AuthException('Password lama tidak sesuai.');
    }
    if (PasswordHasher.verify(password: newPassword, hash: user.passwordHash)) {
      throw const AuthException(
        'Password baru harus berbeda dari password lama.',
      );
    }

    final AppUser updated = user.copyWith(
      passwordHash: PasswordHasher.hash(newPassword),
    );
    await storage.writeUser(updated);
    await storage.writeSession(
      AuthSession(user: updated, issuedAt: session.issuedAt),
    );
    return updated;
  }

  @override
  Future<void> logout() async {
    await storage.clearSession();
  }
}
