import 'package:shared_preferences/shared_preferences.dart';

import '../domain/app_user.dart';
import 'auth_storage_mapper.dart';
import '../domain/auth_session.dart';

/// Penyimpanan lokal berbasis `shared_preferences`.
///
/// - Di Chrome data bertahan di `localStorage`, sehingga sesi tetap aktif
///   meskipun tab/aplikasi ditutup.
/// - Di Android data bertahan di `SharedPreferences`.
class AuthLocalStorage {
  AuthLocalStorage({SharedPreferences? preferences}) : _injected = preferences;

  static const String _kSession = 'keikaicraft.auth.session';
  static const String _kUser = 'keikaicraft.auth.user';

  final SharedPreferences? _injected;
  SharedPreferences? _cached;

  Future<SharedPreferences> _prefs() async {
    if (_injected != null) return _injected;
    return _cached ??= await SharedPreferences.getInstance();
  }

  Future<AuthSession?> readSession() async {
    final SharedPreferences prefs = await _prefs();
    return AuthStorageMapper.decodeSession(prefs.getString(_kSession));
  }

  Future<void> writeSession(AuthSession session) async {
    final SharedPreferences prefs = await _prefs();
    await prefs.setString(_kSession, AuthStorageMapper.encodeSession(session));
  }

  Future<void> clearSession() async {
    final SharedPreferences prefs = await _prefs();
    await prefs.remove(_kSession);
  }

  Future<AppUser?> readUser() async {
    final SharedPreferences prefs = await _prefs();
    final String? raw = prefs.getString(_kUser);
    if (raw == null || raw.isEmpty) return null;
    try {
      return AppUser.decode(raw);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<void> writeUser(AppUser user) async {
    final SharedPreferences prefs = await _prefs();
    await prefs.setString(_kUser, user.encode());
  }
}
