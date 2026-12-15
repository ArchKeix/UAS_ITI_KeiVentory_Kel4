import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:keikaicraft_inventory/core/data/api_client.dart';

import 'package:keikaicraft_inventory/features/dashboard/data/dashboard_dummy_data.dart';
import 'package:keikaicraft_inventory/features/inventory/application/inventory_controller.dart';
import 'package:keikaicraft_inventory/features/inventory/data/inventory_repository.dart';
import 'package:keikaicraft_inventory/features/inventory/presentation/inventory_scope.dart';
import 'package:keikaicraft_inventory/features/reports/application/reports_controller.dart';
import 'package:keikaicraft_inventory/features/reports/data/reports_repository.dart';
import 'package:keikaicraft_inventory/features/reports/export/report_exporter.dart';
import 'package:keikaicraft_inventory/features/reports/presentation/pages/reports_page.dart';

Future<InventoryController> _pump(
  WidgetTester tester, {
  ReportsRepository? repository,
  ReportFileWriter? writer,
  Size size = const Size(1200, 1600),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final InventoryController inventory = InventoryController(
    repository: LocalInventoryRepository(delay: Duration.zero),
  );
  await inventory.load();
  addTearDown(inventory.dispose);

  await tester.pumpWidget(
    InventoryScope(
      controller: inventory,
      child: MaterialApp(
        home: Scaffold(
          body: ReportsPage(repository: repository, writer: writer),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return inventory;
}

void main() {
  testWidgets('laporan memakai angka backend, termasuk estimasi laba kotor', (
    tester,
  ) async {
    final FakeBundleRepository repo = FakeBundleRepository();
    await _pump(tester, repository: repo);

    expect(repo.calls, 1);
    expect(find.text('Laporan Inventaris'), findsOneWidget);

    await tester.tap(find.text('Penjualan').first);
    await tester.pumpAndSettle();

    expect(find.text('Unit terjual'), findsOneWidget);
    expect(find.text('6 pcs'), findsWidgets);
    expect(find.text('Estimasi laba kotor'), findsOneWidget);
    expect(find.textContaining('90.000'), findsWidgets);
  });

  testWidgets('laporan bahan memakai total pembelian/pemakaian backend', (
    tester,
  ) async {
    await _pump(tester, repository: FakeBundleRepository());

    await tester.tap(find.text('Bahan Baku').first);
    await tester.pumpAndSettle();

    expect(find.text('Benang Nilon'), findsWidgets);
    expect(find.textContaining('Masuk 12.0'), findsOneWidget);
  });

  testWidgets('laporan menampilkan pesan gagal dan tombol coba lagi', (
    tester,
  ) async {
    final FakeBundleRepository repo = FakeBundleRepository(fail: true);
    await _pump(tester, repository: repo);

    expect(find.text('Laporan gagal dimuat.'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);

    repo.fail = false;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(repo.calls, 2);
    expect(find.text('Laporan Inventaris'), findsOneWidget);
  });

  testWidgets('tanpa repository laporan dihitung dari snapshot lokal', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Laporan Inventaris'), findsOneWidget);

    await tester.tap(find.text('Penjualan').first);
    await tester.pumpAndSettle();
    // Mode lokal tidak menghitung HPP, jadi laba kotor ditampilkan "—".
    expect(find.text('Estimasi laba kotor'), findsOneWidget);
    expect(find.text('—'), findsWidgets);
    expect(find.byIcon(Icons.refresh_rounded), findsNothing);
  });

  testWidgets('ekspor CSV menulis empat berkas dan menampilkan konfirmasi', (
    tester,
  ) async {
    final RecordingWriter writer = RecordingWriter();
    await _pump(
      tester,
      repository: FakeBundleRepository(),
      writer: writer,
    );

    await tester.tap(find.text('Ekspor'));
    await tester.pumpAndSettle();
    expect(find.text('CSV'), findsOneWidget);
    expect(find.text('PDF'), findsOneWidget);

    await tester.tap(find.text('CSV'));
    await tester.pumpAndSettle();

    expect(writer.writes.length, 4);
    expect(writer.writes.first.fileName, endsWith('.csv'));
    expect(find.textContaining('CSV disimpan (4 berkas)'), findsOneWidget);
    expect(find.text('Ekspor'), findsOneWidget);
  });

  testWidgets('ekspor PDF menulis satu berkas dan menyebut namanya', (
    tester,
  ) async {
    final RecordingWriter writer = RecordingWriter();
    await _pump(
      tester,
      repository: FakeBundleRepository(),
      writer: writer,
    );

    await tester.tap(find.text('Ekspor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PDF'));
    await tester.pumpAndSettle();

    expect(writer.writes.length, 1);
    expect(writer.writes.single.fileName, endsWith('.pdf'));
    expect(find.textContaining('PDF disimpan:'), findsOneWidget);
  });

  testWidgets('kegagalan menulis berkas menampilkan pesan galat', (
    tester,
  ) async {
    final RecordingWriter writer = RecordingWriter(fail: true);
    await _pump(tester, repository: FakeBundleRepository(), writer: writer);

    await tester.tap(find.text('Ekspor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CSV'));
    await tester.pumpAndSettle();

    expect(writer.writes, isEmpty);
    expect(find.textContaining('Ekspor gagal'), findsOneWidget);
  });

  testWidgets('ekspor tetap tersedia pada mode lokal', (tester) async {
    final RecordingWriter writer = RecordingWriter();
    await _pump(tester, writer: writer);

    await tester.tap(find.text('Ekspor'));
    await tester.pumpAndSettle();
    expect(find.textContaining('(data lokal)'), findsOneWidget);
    await tester.tap(find.text('CSV'));
    await tester.pumpAndSettle();

    expect(writer.writes.length, 4);
  });

  test('controller laporan lokal tetap memakai snapshot yang diinjeksi', () {
    final controller = ReportsController(
      snapshot: DashboardDummyData.buildInventory(now: DateTime(2026, 1, 7)),
    );
    expect(controller.isRemote, isFalse);
    expect(controller.status, ReportsStatus.idle);
    controller.setPeriod(ReportPeriod.harian);
    expect(controller.rangeStart, isNotNull);
  });
}

class RecordingWriter implements ReportFileWriter {
  RecordingWriter({this.fail = false});

  final bool fail;
  final List<({String fileName, List<int> bytes})> writes =
      <({String fileName, List<int> bytes})>[];

  @override
  Future<String> write({
    required String fileName,
    required List<int> bytes,
  }) async {
    if (fail) throw Exception('Folder tidak dapat ditulis');
    writes.add((fileName: fileName, bytes: bytes));
    return '/dokumen/$fileName';
  }
}

class FakeBundleRepository implements ReportsRepository {
  FakeBundleRepository({this.fail = false});

  bool fail;
  int calls = 0;

  @override
  Future<ReportsBundle> load({
    required DateTime start,
    required DateTime end,
  }) async {
    calls++;
    if (fail) throw const ApiException('Laporan gagal dimuat.');
    return const ReportsBundle(
      productStock: 4,
      materialStock: 8.5,
      sales: SalesReportSummary(
        totalPcs: 6,
        totalOmzet: 150000,
        totalHpp: 60000,
        grossProfit: 90000,
        byCategory: <String, int>{'Gelang': 6},
        bestSellers: <String, int>{'Gelang Mutiara': 6},
      ),
      materials: <MaterialReportRow>[
        MaterialReportRow(
          name: 'Benang Nilon',
          unit: 'meter',
          bought: 12,
          used: 4.5,
        ),
      ],
      productions: <ProductionReportRow>[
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
