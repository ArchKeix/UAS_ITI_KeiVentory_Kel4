import 'dart:convert';

import '../domain/auth_session.dart';

/// Pemetaan data autentikasi dari/ke penyimpanan lokal.
///
/// Hanya berisi data dummy lokal; tidak ada koneksi ke backend/database.
abstract final class AuthStorageMapper {
  static String encodeSession(AuthSession? session) =>
      session == null ? '' : jsonEncode(session.toJson());

  static AuthSession? decodeSession(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return AuthSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }
}
