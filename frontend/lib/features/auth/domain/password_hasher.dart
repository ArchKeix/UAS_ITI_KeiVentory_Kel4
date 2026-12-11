import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Utilitas hash password untuk simulasi lokal.
///
/// Catatan: ini BUKAN pengganti hashing aman di backend (PRD §9 memakai
/// Argon2 di server). Di sisi frontend kita hanya perlu memastikan password
/// tidak disimpan sebagai teks polos di penyimpanan lokal.
abstract final class PasswordHasher {
  static const String _salt = 'keikaicraft-local-v1';

  static String hash(String password) {
    final Digest digest = sha256.convert(utf8.encode('$_salt::$password'));
    return digest.toString();
  }

  static bool verify({required String password, required String hash}) {
    return PasswordHasher.hash(password) == hash;
  }
}
