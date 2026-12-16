import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../domain/app_user.dart';
import 'auth_repository.dart';

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository({required this.baseUrl, FlutterSecureStorage? storage, http.Client? client})
      : _storage = storage ?? const FlutterSecureStorage(),
        _client = client ?? http.Client();

  final String baseUrl;
  final FlutterSecureStorage _storage;
  final http.Client _client;
  static const _tokenKey = 'keikaicraft.auth.access_token';

  Uri _uri(String path) => Uri.parse('${baseUrl.replaceFirst(RegExp(r'/$'), '')}$path');

  Future<Map<String, dynamic>> _request(String path, {String method = 'GET', Map<String, dynamic>? body, bool auth = false}) async {
    if (baseUrl.trim().isEmpty) {
      throw AuthException('Alamat API belum dikonfigurasi.');
    }
    final token = auth ? await _storage.read(key: _tokenKey) : null;
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      // Cloudflare pada reversek.my.id memblokir sebagian user-agent default
      // Dart. Gunakan identitas aplikasi yang stabil agar request Android tidak
      // dianggap sebagai browser signature yang dilarang.
      'User-Agent': 'KeikaicraftInventory/1.0 (Android)',
    };
    if (token != null) headers['Authorization'] = 'Bearer $token';
    final request = http.Request(method, _uri(path))..headers.addAll(headers);
    if (body != null) request.body = jsonEncode(body);
    late final http.Response response;
    try {
      response = await http.Response.fromStream(await _client.send(request))
          .timeout(const Duration(seconds: 15));
    } on Object {
      throw AuthException('Tidak dapat terhubung ke server. Coba lagi.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (response.statusCode == 401 && auth) await _storage.delete(key: _tokenKey);
      String message = 'Tidak dapat terhubung ke server. Coba lagi.';
      try { message = (jsonDecode(response.body) as Map<String, dynamic>)['error'] as String? ?? message; } on Object { /* Gunakan pesan generik jika respons bukan JSON. */ }
      throw AuthException(message);
    }
    if (response.body.isEmpty) return <String, dynamic>{};
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  AppUser _user(Map<String, dynamic> json) => AppUser(
    id: json['id'] as String,
    username: json['username'] as String,
    displayName: json['display_name'] as String,
    role: json['role'] as String,
    passwordHash: '',
  );

  @override
  Future<AppUser?> currentUser() async {
    if (await _storage.read(key: _tokenKey) == null) return null;
    try { return _user(await _request('/api/auth/me', auth: true)); }
    on AuthException catch (error) {
      if (error.message.contains('Sesi tidak valid')) return null;
      rethrow;
    }
  }

  @override
  Future<AppUser> login({required String username, required String password}) async {
    final result = await _request('/api/auth/login', method: 'POST', body: {'username': username, 'password': password});
    await _storage.write(key: _tokenKey, value: result['access_token'] as String);
    return _user(result['user'] as Map<String, dynamic>);
  }

  @override
  Future<AppUser> changePassword({required String currentPassword, required String newPassword}) async {
    final result = await _request('/api/auth/change-password', method: 'POST', auth: true,
      body: {'current_password': currentPassword, 'new_password': newPassword});
    await _storage.write(key: _tokenKey, value: result['access_token'] as String);
    return _user(result['user'] as Map<String, dynamic>);
  }

  @override
  Future<void> logout() async {
    try { await _request('/api/auth/logout', method: 'POST', auth: true); }
    on AuthException catch (_) { /* Logout tetap menghapus sesi lokal saat offline. */ }
    finally { await _storage.delete(key: _tokenKey); }
  }
}
