import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../domain/master_models.dart';

class MasterDataException implements Exception {
  const MasterDataException(this.message);
  final String message;
  @override
  String toString() => message;
}

class MasterDataSnapshot {
  const MasterDataSnapshot({required this.products, required this.materials});
  final List<MasterProduct> products;
  final List<MasterMaterial> materials;
}

class ApiMasterDataRepository {
  ApiMasterDataRepository({
    required this.baseUrl,
    FlutterSecureStorage? storage,
    http.Client? client,
  }) : _storage = storage ?? const FlutterSecureStorage(),
       _client = client ?? http.Client();
  final String baseUrl;
  final FlutterSecureStorage _storage;
  final http.Client _client;
  static const _tokenKey = 'keikaicraft.auth.access_token';
  Uri _uri(String path) =>
      Uri.parse('${baseUrl.replaceFirst(RegExp(r'/$'), '')}$path');

  Future<dynamic> _request(
    String path, {
    String method = 'GET',
    Object? body,
  }) async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null) throw const MasterDataException('Sesi tidak ditemukan.');
    final request = http.Request(method, _uri(path))
      ..headers.addAll({
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      });
    if (body != null) request.body = jsonEncode(body);
    try {
      final response = await http.Response.fromStream(
        await _client.send(request),
      ).timeout(const Duration(seconds: 15));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        String message = 'Data master gagal disimpan.';
        try {
          message =
              (jsonDecode(response.body) as Map<String, dynamic>)['error']
                  as String? ??
              message;
        } on Object {
          /* gunakan pesan generik */
        }
        throw MasterDataException(message);
      }
      return response.body.isEmpty ? null : jsonDecode(response.body);
    } on MasterDataException {
      rethrow;
    } on Object {
      throw const MasterDataException('Tidak dapat terhubung ke server.');
    }
  }

  Future<MasterDataSnapshot> load() async {
    final json = await _request('/api/master-data') as Map<String, dynamic>;
    return MasterDataSnapshot(
      products: (json['products'] as List<dynamic>)
          .map((e) => _product(e as Map<String, dynamic>))
          .toList(),
      materials: (json['materials'] as List<dynamic>)
          .map((e) => _material(e as Map<String, dynamic>))
          .toList(),
    );
  }

  MasterProduct _product(Map<String, dynamic> e) => MasterProduct(
    id: e['id'] as String,
    name: e['name'] as String,
    category: e['category'] as String,
    price: e['price'] as int,
    minimumStock: e['minimum_stock'] as int,
    recipe: (e['recipe'] as Map<String, dynamic>).map(
      (k, v) => MapEntry(k, (v as num).toDouble()),
    ),
  );
  MasterMaterial _material(Map<String, dynamic> e) => MasterMaterial(
    id: e['id'] as String,
    name: e['name'] as String,
    unit: e['unit'] as String,
    openingStock: (e['opening_stock'] as num).toDouble(),
    minimumStock: (e['minimum_stock'] as num).toDouble(),
    lastPurchasePrice: e['last_purchase_price'] as int,
  );
  Future<void> saveProduct(MasterProduct p) => _request(
    '/api/master-data/products',
    method: 'POST',
    body: {
      'id': p.id,
      'name': p.name,
      'category': p.category,
      'price': p.price,
      'minimum_stock': p.minimumStock,
      'recipe': p.recipe,
    },
  );
  Future<void> saveMaterial(MasterMaterial m) => _request(
    '/api/master-data/materials',
    method: 'POST',
    body: {
      'id': m.id,
      'name': m.name,
      'unit': m.unit,
      'opening_stock': m.openingStock,
      'minimum_stock': m.minimumStock,
      'last_purchase_price': m.lastPurchasePrice,
    },
  );
  Future<void> deleteProduct(String id) =>
      _request('/api/master-data/products/$id', method: 'DELETE');
  Future<void> deleteMaterial(String id) =>
      _request('/api/master-data/materials/$id', method: 'DELETE');
}
