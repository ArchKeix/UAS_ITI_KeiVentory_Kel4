import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:keikaicraft_inventory/core/data/api_client.dart';
import 'package:keikaicraft_inventory/features/inventory/data/inventory_repository.dart';
import 'package:keikaicraft_inventory/features/inventory/domain/inventory_stock.dart';

const String _tokenKey = 'keikaicraft.auth.access_token';

Map<String, Object?> _master() => <String, Object?>{
  'products': <Object?>[
    <String, Object?>{
      'id': 'PRD-01',
      'name': 'Gelang Mutiara',
      'category': 'Gelang',
      'price': 25000,
      'minimum_stock': 3,
      'recipe': <String, Object?>{'BHN-01': 1.5},
    },
  ],
  'materials': <Object?>[
    <String, Object?>{
      'id': 'BHN-01',
      'name': 'Benang Nilon',
      'unit': 'meter',
      'opening_stock': 10.0,
      'minimum_stock': 2.0,
      'last_purchase_price': 3000,
    },
  ],
};

Map<String, Object?> _stocks() => <String, Object?>{
  'products': <Object?>[
    <String, Object?>{
      'id': 'PRD-01',
      'name': 'Gelang Mutiara',
      'category': 'Gelang',
      'stok_saat_ini': 4,
      'stok_min': 3,
      'harga_jual': 25000,
      'photo': null,
      'status_stok': 'Aman',
    },
  ],
  'materials': <Object?>[
    <String, Object?>{
      'id': 'BHN-01',
      'name': 'Benang Nilon',
      'unit': 'meter',
      'stok_saat_ini': 8.0,
      'stok_min': 2.0,
      'harga_beli_terakhir': 3000,
      'status_stok': 'Aman',
    },
  ],
};

List<Object?> _movements() => <Object?>[
  <String, Object?>{
    'id': 'TRX-1',
    'item_id': 'BHN-01',
    'item_type': 'Bahan Baku',
    'action': 'bahanMasuk',
    'quantity': 2.5,
    'stock_before': 10.0,
    'stock_after': 12.5,
    'reason': 'Beli di pasar',
    'occurred_at': '2026-01-02T09:00:00Z',
    'sale_price': null,
    'sale_channel': null,
  },
  <String, Object?>{
    'id': 'TRX-2',
    'item_id': 'PRD-01',
    'item_type': 'Produk',
    'action': 'penjualan',
    'quantity': 1.0,
    'stock_before': 5.0,
    'stock_after': 4.0,
    'reason': 'Shopee',
    'occurred_at': '2026-01-03T09:00:00Z',
    'sale_price': 25000,
    'sale_channel': 'Shopee',
  },
];

ApiClient _client(MockClient mock) =>
    ApiClient(baseUrl: 'https://example.test', client: mock);

InventoryRepository _repository({MockClient? mock}) => ApiInventoryRepository(
  client: _client(
    mock ??
        MockClient((http.Request request) async {
          return switch (request.url.path) {
            '/api/master-data' => http.Response(jsonEncode(_master()), 200),
            '/api/monitoring/stocks' => http.Response(
              jsonEncode(_stocks()),
              200,
            ),
            '/api/stock-movements' => http.Response(
              jsonEncode(_movements()),
              200,
            ),
            '/api/production/batches' => http.Response(
              jsonEncode(<Object?>[
                <String, Object?>{
                  'id': 'BATCH-1',
                  'product_id': 'PRD-01',
                  'product_name': 'Gelang Mutiara',
                  'target': 5,
                  'status': 'in_progress',
                  'started_at': '2026-01-04T08:00:00Z',
                  'completed_at': null,
                  'order_id': null,
                },
              ]),
              200,
            ),
            '/api/production/orders' => http.Response(
              jsonEncode(<Object?>[
                <String, Object?>{
                  'id': 'ORDER-1',
                  'customer': 'Rina',
                  'description': 'Kalung custom',
                  'quantity': 2,
                  'price': 50000,
                  'deadline': '2026-01-10T00:00:00Z',
                  'status': 'ready',
                  'batch_id': 'BATCH-1',
                },
              ]),
              200,
            ),
            _ => http.Response('{"error":"tidak dikenal"}', 404),
          };
        }),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => FlutterSecureStorage.setMockInitialValues(<String, String>{
      _tokenKey: 'token-uji',
    }),
  );

  test('memetakan stok, riwayat, batch, dan pesanan dari backend', () async {
    final snapshot = await _repository().load();

    expect(snapshot.products.single.id, 'PRD-01');
    expect(snapshot.products.single.stock, 4);
    expect(snapshot.products.single.status, StockStatus.aman);
    expect(snapshot.materials.single.unit, MaterialUnit.meter);
    expect(snapshot.materials.single.stock, 8.0);

    expect(snapshot.stockHistory.length, 2);
    final StockMovement masuk = snapshot.stockHistory.last;
    expect(masuk.type, StockMovementType.masuk);
    expect(masuk.item, 'Benang Nilon');
    expect(masuk.itemType, StockItemType.bahan);
    expect(masuk.change, 2.5);
    expect(masuk.resultingStock, 12.5);
    expect(masuk.unit, 'meter');
    expect(masuk.note, 'Beli di pasar');

    final StockMovement jual = snapshot.stockHistory.first;
    expect(jual.type, StockMovementType.penjualan);
    expect(jual.item, 'Gelang Mutiara');
    expect(jual.itemType, StockItemType.produk);
    expect(jual.change, -1.0);
    expect(jual.unit, 'pcs');

    expect(snapshot.production.single.status, ProductionStatus.dikerjakan);
    expect(snapshot.orders.single.status, OrderStatus.siap);
    expect(snapshot.orders.single.customerName, 'Rina');
  });

  test('meneruskan pesan kesalahan API dan memakai Bearer token', () async {
    final List<String> authorized = <String>[];
    final InventoryRepository repository = _repository(
      mock: MockClient((http.Request request) async {
        authorized.add(request.headers['Authorization'] ?? '');
        return http.Response('{"error":"Sesi tidak valid."}', 401);
      }),
    );

    await expectLater(
      repository.load(),
      throwsA(predicate((e) => e.toString().contains('Sesi tidak valid.'))),
    );
    expect(authorized.first, 'Bearer token-uji');
  });

  test('tanpa token tidak memanggil jaringan', () async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    bool called = false;
    final InventoryRepository repository = _repository(
      mock: MockClient((http.Request request) async {
        called = true;
        return http.Response('{}', 200);
      }),
    );

    await expectLater(
      repository.load(),
      throwsA(predicate((e) => e.toString().contains('Sesi tidak ditemukan'))),
    );
    expect(called, isFalse);
  });
}
