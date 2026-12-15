import 'package:flutter/foundation.dart';

import '../data/auth_repository.dart';
import '../domain/app_user.dart';

enum AuthStatus {
  /// Belum dipulihkan dari penyimpanan lokal.
  initial,

  /// Tidak ada sesi aktif.
  unauthenticated,

  /// Sesi aktif dipulihkan.
  authenticated,
}

/// Sumber kebenaran status autentikasi untuk seluruh aplikasi.
class AuthController extends ChangeNotifier {
  AuthController({required this.repository});

  final AuthRepository repository;

  AuthStatus _status = AuthStatus.initial;
  AppUser? _user;
  bool _isSubmitting = false;
  String? _errorMessage;
  String? _fatalError;

  AuthStatus get status => _status;
  AppUser? get user => _user;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _status == AuthStatus.authenticated;

  /// Galat tak terduga saat memulihkan sesi (mis. penyimpanan tidak tersedia).
  String? get fatalError => _fatalError;

  /// Layar splash tampil selama status masih [AuthStatus.initial].
  bool get isRestoring => _status == AuthStatus.initial;

  /// Dipanggil sekali saat aplikasi dibuka untuk memulihkan sesi.
  Future<void> restoreSession() async {
    _fatalError = null;
    if (_status == AuthStatus.authenticated) return;

    try {
      final AppUser? user = await repository.currentUser();
      _applyUser(user);
    } on Object catch (error) {
      // Token kedaluwarsa/tidak valid adalah kondisi normal: arahkan pengguna
      // ke login, bukan tampilkan halaman error fatal.
      if (error is AuthException &&
          (error.message.contains('Sesi tidak valid') ||
              error.message.contains('401'))) {
        _status = AuthStatus.unauthenticated;
        _errorMessage = null;
        notifyListeners();
        return;
      }
      _fatalError =
          'Sesi tidak dapat dipulihkan. Periksa koneksi server dan '
          'penyimpanan perangkat, lalu coba lagi.';
      _status = AuthStatus.unauthenticated;
      _errorMessage = null;
      notifyListeners();
    }
  }

  /// Login. Mengembalikan `true` bila berhasil.
  Future<bool> login({
    required String username,
    required String password,
  }) async {
    if (_isSubmitting) return false;
    _setSubmitting(true);

    try {
      final AppUser user = await repository.login(
        username: username,
        password: password,
      );
      _applyUser(user);
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return false;
    } on Object {
      _errorMessage = 'Terjadi kendala saat masuk. Coba lagi.';
      return false;
    } finally {
      _setSubmitting(false);
    }
  }

  /// Ganti password akun aktif. Mengembalikan `true` bila berhasil.
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (_isSubmitting) return false;
    _setSubmitting(true);

    try {
      final AppUser updated = await repository.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      _user = updated;
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return false;
    } on Object {
      _errorMessage = 'Gagal mengubah password. Coba lagi.';
      return false;
    } finally {
      _setSubmitting(false);
    }
  }

  /// Logout dan hapus sesi lokal.
  Future<void> logout() async {
    _setSubmitting(true);
    try {
      await repository.logout();
    } finally {
      _applyUser(null);
      _setSubmitting(false);
    }
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  void _applyUser(AppUser? user) {
    _user = user;
    _status = user == null
        ? AuthStatus.unauthenticated
        : AuthStatus.authenticated;
    _errorMessage = null;
    _fatalError = null;
    notifyListeners();
  }

  void _setSubmitting(bool value) {
    if (_isSubmitting == value) return;
    _isSubmitting = value;
    notifyListeners();
  }
}
