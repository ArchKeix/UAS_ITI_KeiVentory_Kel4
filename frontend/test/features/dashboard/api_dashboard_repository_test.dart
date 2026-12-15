import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:keikaicraft_inventory/core/data/api_client.dart';
import 'package:keikaicraft_inventory/features/dashboard/data/dashboard_repository.dart';
import 'package:keikaicraft_inventory/features/dashboard/domain/dashboard_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => FlutterSecureStorage.setMockInitialValues(<String, String>{
      'keikaicraft.auth.access_token': 'token-uji',
    }),
  );

  test('menggabungkan snapshot inventaris dengan ringkasan backend', () async {
    final List<String> paths = <String>[];
    final repository = ApiDashboardRepository(
      client: ApiClient(
        baseUrl: 'https://example.test',
        client: MockClient((http.Request request) async {
          paths.add(request.url.path);
          return switch (request.url.path) {
            '/api/master-data' => http.Response(
              jsonEncode(<String, Object?>{
                'products': <Object?>[],
                'materials': <Object?>[],
              }),
              200,
            ),
            '/api/monitoring/stocks' => http.Response(
              jsonEncode(<String, Object?>{
                'products': <Object?>[
                  <String, Object?>{
                    'id': 'PRD-01',
                    'name': 'Gelang Mutiara',
                    'category': 'Gelang',
                    'stok_saat_ini': 2,
                    'stok_min': 3,
                    'harga_jual': 25000,
                    'status_stok': 'Menipis',
                  },
                ],
                'materials': <Object?>[
                  <String, Object?>{
                    'id': 'BHN-01',
                    'name': 'Benang Nilon',
                    'unit': 'meter',
                    'stok_saat_ini': 0,
                    'stok_min': 2,
                    'harga_beli_terakhir': 3000,
                    'status_stok': 'Habis',
                  },
                ],
              }),
              200,
            ),
            '/api/stock-movements' => http.Response('[]', 200),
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
                  'deadline': '2026-12-31T00:00:00Z',
                  'status': 'new',
                  'batch_id': null,
                },
              ]),
              200,
            ),
            '/api/dashboard/summary' => http.Response(
              jsonEncode(<String, Object?>{
                'total_stok_produk': 2,
                'jumlah_bahan_menipis': 1,
                'penjualan_hari_ini_pcs': 3,
                'penjualan_hari_ini_rupiah': 75000,
                'produksi_berjalan': 1,
              }),
              200,
            ),
            '/api/dashboard/sales-trend' => http.Response(
              jsonEncode(<Object?>[
                <String, Object?>{
                  'tanggal': '2026-01-01',
                  'total_pcs': 2,
                  'total_rupiah': 50000,
                },
                <String, Object?>{
                  'tanggal': '2026-01-02',
                  'total_pcs': 3,
                  'total_rupiah': 75000,
                },
              ]),
              200,
            ),
            _ => http.Response('{"error":"tidak dikenal"}', 404),
          };
        }),
      ),
    );

    final DashboardData data = await repository.loadDashboard();

    expect(paths, contains('/api/dashboard/summary'));
    expect(paths, contains('/api/dashboard/sales-trend'));
    expect(data.totalUnitsSoldToday, 3);
    expect(data.totalRevenueToday, 75000);
    expect(data.outOfStockMaterials.single.name, 'Benang Nilon');
    expect(data.productsNeedingAttention.single.name, 'Gelang Mutiara');
    expect(data.runningProductionCount, 1);
    expect(data.customOrders.single.customerName, 'Rina');
    expect(data.salesTrend.length, 2);
    expect(data.trendRevenue(data.trend7), 125000);
  });

  test(
    'tanpa penjualan hari ini tidak membuat titik penjualan kosong',
    () async {
      final repository = ApiDashboardRepository(
        client: ApiClient(
          baseUrl: 'https://example.test',
          client: MockClient((http.Request request) async {
            return switch (request.url.path) {
              '/api/master-data' => http.Response(
                '{"products":[],"materials":[]}',
                200,
              ),
              '/api/monitoring/stocks' => http.Response(
                '{"products":[],"materials":[]}',
                200,
              ),
              '/api/stock-movements' => http.Response('[]', 200),
              '/api/production/batches' => http.Response('[]', 200),
              '/api/production/orders' => http.Response('[]', 200),
              '/api/dashboard/summary' => http.Response(
                '{"penjualan_hari_ini_pcs":0,"penjualan_hari_ini_rupiah":0}',
                200,
              ),
              _ => http.Response('[]', 200),
            };
          }),
        ),
      );

      final DashboardData data = await repository.loadDashboard();
      expect(data.todaySales, isEmpty);
      expect(data.totalRevenueToday, 0);
    },
  );
}
