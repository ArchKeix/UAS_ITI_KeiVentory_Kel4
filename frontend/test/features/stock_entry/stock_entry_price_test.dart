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

  test('harga jual otomatis memakai harga produk dari Data Master', () async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{
      'keikaicraft.auth.access_token': 'test-token',
    });

    final List<http.Request> requests = <http.Request>[];
    final http.Client client = MockClient((http.Request request) async {
      requests.add(request);
      if (request.url.path == '/api/master-data') {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'products': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'PRD-1',
                'name': 'Gelang Anyam',
                'category': 'Gelang',
                'price': 25000,
                'minimum_stock': 2,
                'recipe': <String, dynamic>{},
              },
            ],
            'materials': <dynamic>[],
          }),
          200,
        );
      }
      if (request.url.path == '/api/stock-movements' &&
          request.method == 'GET') {
        return http.Response('[]', 200);
      }
      if (request.url.path == '/api/stock-movements' &&
          request.method == 'POST') {
        final Map<String, dynamic> body =
            jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['sale_price'], 25000);
        return http.Response(
          jsonEncode(<String, dynamic>{
            'id': 'MOV-1',
            'stock_before': 5,
            'stock_after': 3,
            'occurred_at': '2026-12-15T00:00:00Z',
            'sale_price': body['sale_price'],
            'sale_channel': body['sale_channel'],
          }),
          200,
        );
      }
      return http.Response('not found', 404);
    });

    final StockEntryController controller = StockEntryController(
      repository: StockEntryRepository(
        baseUrl: 'http://test.local',
        client: client,
      ),
    );
    addTearDown(controller.dispose);
    addTearDown(client.close);

    await controller.load();
    expect(controller.items.single.price, 25000);
    final bool saved = await controller.record(
      itemId: 'PRD-1',
      action: StockEntryAction.penjualan,
      quantity: 2,
      reason: 'Penjualan',
      date: DateTime(2026, 12, 15),
      saleChannel: 'Shopee',
      // harga sengaja tidak diberikan: controller harus mengambil dari master.
    );
    expect(saved, isTrue);
    expect(controller.history.first.salePrice, 25000);

    final Map<String, dynamic> posted = jsonDecode(
      requests.last.body,
    ) as Map<String, dynamic>;
    expect(posted['sale_price'], 25000);
  });
}
