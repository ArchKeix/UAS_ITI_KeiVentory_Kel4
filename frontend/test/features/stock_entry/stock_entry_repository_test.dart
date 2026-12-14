import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:keikaicraft_inventory/features/stock_entry/application/stock_entry_controller.dart';
import 'package:keikaicraft_inventory/features/stock_entry/data/stock_entry_repository.dart';
import 'package:keikaicraft_inventory/features/stock_entry/domain/stock_entry_record.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => FlutterSecureStorage.setMockInitialValues({
      'keikaicraft.auth.access_token': 'test-token',
    }),
  );

  test(
    'saldo terbaru dipakai dan penjualan dikirim dengan harga dan saluran',
    () async {
      final movements = [
        {
          'id': '2',
          'item_id': 'PRD-01',
          'item_type': 'Produk',
          'action': 'stockOpname',
          'quantity': 8,
          'stock_before': 0,
          'stock_after': 8,
          'reason': 'hitung',
          'occurred_at': '2025-01-01T00:00:00Z',
          'sale_price': null,
          'sale_channel': null,
        },
        {
          'id': '1',
          'item_id': 'PRD-01',
          'item_type': 'Produk',
          'action': 'stockOpname',
          'quantity': 4,
          'stock_before': 0,
          'stock_after': 4,
          'reason': 'hitung',
          'occurred_at': '2026-01-01T00:00:00Z',
          'sale_price': null,
          'sale_channel': null,
        },
      ];
      final repo = StockEntryRepository(
        baseUrl: 'https://example.test',
        client: MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer test-token');
          if (request.url.path == '/api/master-data') {
            return http.Response(
              jsonEncode({
                'products': [
                  {'id': 'PRD-01', 'name': 'Gelang'},
                ],
                'materials': [],
              }),
              200,
            );
          }
          if (request.method == 'POST') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['sale_price'], 5000);
            expect(body['sale_channel'], 'Toko');
            return http.Response(
              jsonEncode({
                ...body,
                'id': '3',
                'stock_before': 8,
                'stock_after': 6,
              }),
              200,
            );
          }
          return http.Response(jsonEncode(movements), 200);
        }),
      );
      final controller = StockEntryController(repository: repo);
      await controller.load();
      expect(controller.items.single.stock, 8);
      expect(
        await controller.record(
          itemId: 'PRD-01',
          action: StockEntryAction.penjualan,
          quantity: 2,
          reason: 'jual',
          date: DateTime.utc(2025),
          salePrice: 5000,
          saleChannel: 'Toko',
        ),
        isTrue,
      );
      expect(controller.items.single.stock, 6);
      expect(controller.history.first.salePrice, 5000);
      controller.dispose();
    },
  );
}
