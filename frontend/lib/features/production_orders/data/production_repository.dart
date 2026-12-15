import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class ProductionRepository {
  ProductionRepository({
    required this.baseUrl,
    http.Client? client,
    FlutterSecureStorage? storage,
  }) : _client = client ?? http.Client(),
       _storage = storage ?? const FlutterSecureStorage();
  final String baseUrl;
  final http.Client _client;
  final FlutterSecureStorage _storage;
  Future<dynamic> request(String path, {Object? body}) async {
    if (baseUrl.trim().isEmpty) {
      throw Exception('Alamat API belum dikonfigurasi.');
    }
    final token = await _storage.read(key: 'keikaicraft.auth.access_token');
    if (token == null) throw Exception('Sesi tidak ditemukan.');
    final request =
        http.Request(
            body == null ? 'GET' : 'POST',
            Uri.parse('${baseUrl.replaceFirst(RegExp(r'/$'), '')}$path'),
          )
          ..headers.addAll({
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          });
    if (body != null) request.body = jsonEncode(body);
    final response = await http.Response.fromStream(await _client.send(request))
        .timeout(const Duration(seconds: 15));
    dynamic data;
    try {
      data = response.body.isEmpty ? null : jsonDecode(response.body);
    } on FormatException {
      data = null;
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        data is Map
            ? data['error'] ?? 'Permintaan gagal.'
            : 'Permintaan gagal.',
      );
    }
    return data;
  }
}
