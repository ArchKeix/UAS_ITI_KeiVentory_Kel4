import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// Kesalahan pemanggilan API dengan pesan berbahasa Indonesia yang siap
/// ditampilkan di UI.
class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Klien JSON terautentikasi untuk backend Keikaicraft.
///
/// Token akses dibaca dari secure storage (kunci yang sama dengan modul
/// autentikasi) lalu dikirim sebagai `Authorization: Bearer`.
class ApiClient {
  ApiClient({
    required this.baseUrl,
    http.Client? client,
    FlutterSecureStorage? storage,
  }) : _client = client ?? http.Client(),
       _storage = storage ?? const FlutterSecureStorage();

  final String baseUrl;
  final http.Client _client;
  final FlutterSecureStorage _storage;

  static const String _tokenKey = 'keikaicraft.auth.access_token';

  bool get isConfigured => baseUrl.trim().isNotEmpty;

  Uri _uri(String path) =>
      Uri.parse('${baseUrl.replaceFirst(RegExp(r'/$'), '')}$path');

  Future<dynamic> get(String path, {String fallback = 'Data gagal dimuat.'}) =>
      send('GET', path, fallback: fallback);

  Future<dynamic> post(
    String path, {
    Object? body,
    String fallback = 'Perubahan gagal disimpan.',
  }) => send('POST', path, body: body, fallback: fallback);

  Future<dynamic> send(
    String method,
    String path, {
    Object? body,
    String fallback = 'Permintaan gagal.',
  }) async {
    if (!isConfigured) {
      throw const ApiException('Alamat API belum dikonfigurasi.');
    }
    final String? token = await _storage.read(key: _tokenKey);
    if (token == null) {
      throw const ApiException('Sesi tidak ditemukan. Silakan masuk kembali.');
    }

    final http.Request request = http.Request(method, _uri(path))
      ..headers.addAll(<String, String>{
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      });
    if (body != null) request.body = jsonEncode(body);

    late final http.Response response;
    try {
      response = await http.Response.fromStream(await _client.send(request))
          .timeout(const Duration(seconds: 15));
    } on Object {
      throw const ApiException('Tidak dapat terhubung ke server.');
    }

    dynamic data;
    try {
      data = response.body.isEmpty ? null : jsonDecode(response.body);
    } on FormatException {
      data = null;
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        data is Map<String, dynamic> && data['error'] is String
            ? data['error'] as String
            : fallback,
      );
    }
    return data;
  }
}
