import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:keikaicraft_inventory/core/data/api_client.dart';
import 'package:keikaicraft_inventory/features/dashboard/data/dashboard_dummy_data.dart';
import 'package:keikaicraft_inventory/features/reports/application/reports_controller.dart';
import 'package:keikaicraft_inventory/features/reports/data/reports_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => FlutterSecureStorage.setMockInitialValues(<String, String>{
      'keikaicraft.auth.access_token': 'token-uji',
    }),
  );

  test(
    'memuat laporan stok, penjualan, bahan, dan produksi satu periode',
    () async {
      final List<Uri> urls = <Uri>[];
      final repository = ApiReportsRepository(
        client: ApiClient(
          baseUrl: 'https://example.test',
          client: MockClient((http.Request request) async {
            urls.add(request.url);
            return switch (request.url.path) {
              '/api/reports/stock' => http.Response(
                jsonEncode(<Object?>[
                  <String, Object?>{
                    'item_type': 'product',
                    'item_id': 'PRD-01',
                    'name': 'Gelang Mutiara',
                    'category': 'Gelang',
                    'unit': 'pcs',
                    'stok_saat_ini': 4,
                    'harga_satuan': 25000,
                    'nilai_total_aset_stok': 100000,
                  },
                  <String, Object?>{
                    'item_type': 'material',
                    'item_id': 'BHN-01',
                    'name': 'Benang Nilon',
                    'category': null,
                    'unit': 'meter',
                    'stok_saat_ini': 8.5,
                    'harga_satuan': 3000,
                    'nilai_total_aset_stok': 25500,
                  },
                ]),
                200,
              ),
              '/api/reports/sales' => http.Response(
                jsonEncode(<String, Object?>{
                  'total_pcs': 6,
                  'total_omzet': 150000,
                  'total_hpp': 60000,
                  'estimasi_laba_kotor': 90000,
                  'by_category': <Object?>[
                    <String, Object?>{
                      'category': 'Gelang',
                      'total_pcs': 6,
                      'total_rupiah': 150000,
                    },
                  ],
                  'best_sellers': <Object?>[
                    <String, Object?>{
                      'name': 'Gelang Mutiara',
                      'category': 'Gelang',
                      'total_pcs': 6,
                      'total_rupiah': 150000,
                    },
                  ],
                }),
                200,
              ),
              '/api/reports/materials' => http.Response(
                jsonEncode(<Object?>[
                  <String, Object?>{
                    'id': 'BHN-01',
                    'name': 'Benang Nilon',
                    'unit': 'meter',
                    'total_pembelian': 12.0,
                    'total_pemakaian_produksi': 3.5,
                    'total_koreksi_keluar': 1.0,
                  },
                ]),
                200,
              ),
              '/api/reports/productions' => http.Response(
                jsonEncode(<Object?>[
                  <String, Object?>{
                    'product_id': 'PRD-01',
                    'name': 'Gelang Mutiara',
                    'category': 'Gelang',
                    'jumlah_batch_selesai': 2,
                    'total_unit_dihasilkan': 6,
                  },
                ]),
                200,
              ),
              _ => http.Response('{"error":"tidak dikenal"}', 404),
            };
          }),
        ),
      );

      final ReportsBundle bundle = await repository.load(
        start: DateTime(2026, 1, 1),
        end: DateTime(2026, 1, 7),
      );

      expect(bundle.productStock, 4);
      expect(bundle.materialStock, 8.5);
      expect(bundle.sales.totalPcs, 6);
      expect(bundle.sales.totalOmzet, 150000);
      expect(bundle.sales.grossProfit, 90000);
      expect(bundle.sales.bestSellers['Gelang Mutiara'], 6);
      expect(bundle.sales.byCategory['Gelang'], 6);
      expect(bundle.materials.single.bought, 12.0);
      expect(bundle.materials.single.used, 4.5);
      expect(bundle.productions.single.batches, 2);

      final Uri salesUrl = urls.firstWhere(
        (uri) => uri.path == '/api/reports/sales',
      );
      expect(salesUrl.queryParameters['start_date'], '2026-01-01');
      expect(salesUrl.queryParameters['end_date'], '2026-01-07');
    },
  );

  test(
    'controller memakai angka backend dan memuat ulang saat periode berubah',
    () async {
      final FakeReportsRepository fake = FakeReportsRepository();
      final controller = ReportsController(
        snapshot: DashboardDummyData.buildInventory(now: DateTime(2026, 1, 7)),
        repository: fake,
      );

      expect(controller.isRemote, isTrue);
      await controller.load();
      expect(controller.status, ReportsStatus.ready);
      expect(controller.salesUnits, fake.units);
      expect(controller.salesRevenue, 150000);
      expect(controller.grossProfit, 90000);
      expect(controller.totalProductStock, 4);
      expect(controller.completedBatches, 2);
      expect(controller.completedUnits, 6);
      expect(controller.materialRows.single.used, 4.5);

      final int before = fake.calls;
      controller.setPeriod(ReportPeriod.bulanan);
      await Future<void>.delayed(Duration.zero);
      expect(fake.calls, before + 1);
      expect(fake.lastStart, controller.rangeStart);
    },
  );

  test('controller lokal tetap menghitung dari snapshot', () async {
    final snapshot = DashboardDummyData.buildInventory(now: DateTime(2026, 1, 7));
    final controller = ReportsController(snapshot: snapshot);
    expect(controller.isRemote, isFalse);
    expect(controller.status, ReportsStatus.idle);
    expect(controller.grossProfit, 0);
    expect(controller.materialRows, isNotEmpty);
    // Rekap produksi lokal dibentuk dari batch selesai pada snapshot.
    final doneBatches = snapshot.production.where((batch) => batch.isDone);
    expect(controller.productionRows, isNotEmpty);
    expect(
      controller.productionRows.fold<int>(0, (sum, row) => sum + row.batches),
      doneBatches.length,
    );
    expect(
      controller.productionRows.fold<int>(0, (sum, row) => sum + row.units),
      doneBatches.fold<int>(0, (sum, batch) => sum + batch.completed),
    );
    expect(
      controller.productionRows.fold<int>(0, (sum, row) => sum + row.units),
      controller.completedUnits,
    );
    expect(controller.stockRows, isNotEmpty);
    expect(
      controller.stockRows.any((row) => row.isProduct),
      isTrue,
    );
  });

  test('controller melaporkan kegagalan laporan', () async {
    final controller = ReportsController(
      snapshot: DashboardDummyData.buildInventory(now: DateTime(2026, 1, 7)),
      repository: FakeReportsRepository(fail: true),
    );
    await controller.load();
    expect(controller.status, ReportsStatus.error);
    expect(controller.errorMessage, contains('gagal'));
  });
}

class FakeReportsRepository implements ReportsRepository {
  FakeReportsRepository({this.fail = false});

  final bool fail;
  int calls = 0;
  DateTime? lastStart;
  final int units = 6;

  @override
  Future<ReportsBundle> load({
    required DateTime start,
    required DateTime end,
  }) async {
    calls++;
    lastStart = start;
    if (fail) throw const ApiException('Laporan gagal dimuat.');
    return ReportsBundle(
      productStock: 4,
      materialStock: 8.5,
      sales: SalesReportSummary(
        totalPcs: units,
        totalOmzet: 150000,
        totalHpp: 60000,
        grossProfit: 90000,
        byCategory: const <String, int>{'Gelang': 6},
        bestSellers: const <String, int>{'Gelang Mutiara': 6},
      ),
      materials: const <MaterialReportRow>[
        MaterialReportRow(
          name: 'Benang Nilon',
          unit: 'meter',
          bought: 12,
          used: 4.5,
        ),
      ],
      productions: const <ProductionReportRow>[
        ProductionReportRow(
          productName: 'Gelang Mutiara',
          category: 'Gelang',
          batches: 2,
          units: 6,
        ),
      ],
    );
  }
}
