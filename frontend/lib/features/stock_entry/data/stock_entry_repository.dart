import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../domain/stock_entry_record.dart';

class StockEntryRepository {
  StockEntryRepository({
    required this.baseUrl,
    FlutterSecureStorage? storage,
    http.Client? client,
  }) : _storage = storage ?? const FlutterSecureStorage(),
       _client = client ?? http.Client();
  final String baseUrl;
  final FlutterSecureStorage _storage;
  final http.Client _client;
  static const _tokenKey = 'keikaicraft.auth.access_token';

  Future<dynamic> _request(
    String path, {
    String method = 'GET',
    Object? body,
  }) async {
    final token = await _storage.read(key: _tokenKey);
    if (baseUrl.trim().isEmpty) {
      throw Exception('Alamat API belum dikonfigurasi.');
    }
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan masuk kembali.');
    }
    final uri = Uri.parse('${baseUrl.replaceFirst(RegExp(r'/$'), '')}$path');
    final request = http.Request(method, uri)
      ..headers.addAll({
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      });
    if (body != null) request.body = jsonEncode(body);
    final response = await http.Response.fromStream(await _client.send(request))
        .timeout(const Duration(seconds: 15));
    dynamic json;
    try {
      json = response.body.isEmpty ? null : jsonDecode(response.body);
    } on Object {
      json = null;
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        json is Map
            ? json['error'] ?? 'Transaksi gagal disimpan.'
            : 'Transaksi gagal disimpan.',
      );
    }
    return json;
  }

  Future<List<StockEntryItem>> loadItems() async {
    final data = await _request('/api/master-data') as Map<String, dynamic>;
    final movements = await _request('/api/stock-movements') as List<dynamic>;
    final balances = <String, double>{};
    for (final dynamic raw in movements) {
      final m = raw as Map<String, dynamic>;
      balances.putIfAbsent(
        '${m['item_type']}:${m['item_id']}',
        () => (m['stock_after'] as num).toDouble(),
      );
    }
    return [
      for (final dynamic raw in data['products'] as List<dynamic>)
        StockEntryItem(
          id: raw['id'] as String,
          name: raw['name'] as String,
          type: 'Produk',
          unit: 'pcs',
          stock: balances['Produk:${raw['id']}'] ?? 0,
          price: (raw['price'] as num?)?.toInt(),
        ),
      for (final dynamic raw in data['materials'] as List<dynamic>)
        StockEntryItem(
          id: raw['id'] as String,
          name: raw['name'] as String,
          type: 'Bahan Baku',
          unit: raw['unit'] as String,
          stock:
              balances['Bahan Baku:${raw['id']}'] ??
              (raw['opening_stock'] as num).toDouble(),
        ),
    ];
  }

  Future<List<StockEntryRecord>> loadHistory(
    Map<String, StockEntryItem> items,
  ) async {
    final rows = await _request('/api/stock-movements') as List<dynamic>;
    return [
      for (final dynamic raw in rows)
        _record(raw as Map<String, dynamic>, items),
    ];
  }

  StockEntryRecord _record(
    Map<String, dynamic> m,
    Map<String, StockEntryItem> items,
  ) {
    final item = items[m['item_id']]!;
    return StockEntryRecord(
      id: m['id'] as String,
      itemId: m['item_id'] as String,
      salePrice: m['sale_price'] as int?,
      saleChannel: m['sale_channel'] as String?,
      action: StockEntryAction.values.firstWhere((a) => a.name == m['action']),
      item: item.name,
      itemType: item.type,
      quantity: (m['quantity'] as num).toDouble(),
      stockBefore: (m['stock_before'] as num).toDouble(),
      stockAfter: (m['stock_after'] as num).toDouble(),
      unit: item.unit,
      reason: m['reason'] as String,
      date: DateTime.parse(m['occurred_at'] as String),
    );
  }

  Future<void> deleteMovement(String id) async {
    await _request('/api/stock-movements/$id', method: 'DELETE');
  }

  /// Mengubah catatan yang sudah ada di server tanpa menghapusnya lebih dulu.
  Future<StockEntryRecord> updateMovement({
    required String id,
    required StockEntryItem item,
    required StockEntryAction action,
    required double quantity,
    required String reason,
    required DateTime date,
    int? salePrice,
    String? saleChannel,
  }) async {
    final raw = await _request(
      '/api/stock-movements/$id',
      method: 'PUT',
      body: {
        'item_id': item.id,
        'item_type': item.type,
        'action': action.name,
        'quantity': quantity,
        'reason': reason.trim(),
        'occurred_at': date.toUtc().toIso8601String(),
        'sale_price': salePrice,
        'sale_channel': saleChannel ?? 'Tidak dicatat',
      },
    ) as Map<String, dynamic>;
    return StockEntryRecord(
      id: raw['id'] as String,
      itemId: item.id,
      salePrice: raw['sale_price'] as int?,
      saleChannel: raw['sale_channel'] as String?,
      action: action,
      item: item.name,
      itemType: item.type,
      quantity: quantity,
      stockBefore: (raw['stock_before'] as num).toDouble(),
      stockAfter: (raw['stock_after'] as num).toDouble(),
      unit: item.unit,
      reason: reason.trim(),
      date: DateTime.parse(raw['occurred_at'] as String),
    );
  }

  Future<StockEntryRecord> record({
    required StockEntryItem item,
    required StockEntryAction action,
    required double quantity,
    required String reason,
    required DateTime date,
    int? salePrice,
    String? saleChannel,
  }) async {
    final raw = await _request(
      '/api/stock-movements',
      method: 'POST',
      body: {
        'item_id': item.id,
        'item_type': item.type,
        'action': action.name,
        'quantity': quantity,
        'reason': reason.trim(),
        'occurred_at': date.toUtc().toIso8601String(),
        'sale_price': salePrice,
        'sale_channel': saleChannel ?? 'Tidak dicatat',
      },
    ) as Map<String, dynamic>;
    return StockEntryRecord(
      id: raw['id'] as String,
      itemId: item.id,
      salePrice: raw['sale_price'] as int?,
      saleChannel: raw['sale_channel'] as String?,
      action: action,
      item: item.name,
      itemType: item.type,
      quantity: quantity,
      stockBefore: (raw['stock_before'] as num).toDouble(),
      stockAfter: (raw['stock_after'] as num).toDouble(),
      unit: item.unit,
      reason: reason.trim(),
      date: DateTime.parse(raw['occurred_at'] as String),
    );
  }
}
