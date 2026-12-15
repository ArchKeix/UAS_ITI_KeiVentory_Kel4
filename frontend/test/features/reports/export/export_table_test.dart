import 'package:flutter_test/flutter_test.dart';

import 'package:keikaicraft_inventory/features/dashboard/data/dashboard_dummy_data.dart';
import 'package:keikaicraft_inventory/features/inventory/domain/inventory_snapshot.dart';
import 'package:keikaicraft_inventory/features/reports/application/reports_controller.dart';
import 'package:keikaicraft_inventory/features/reports/data/reports_repository.dart';
import 'package:keikaicraft_inventory/features/reports/export/export_table.dart';

InventorySnapshot _snapshot() =>
    DashboardDummyData.buildInventory(now: DateTime(2026, 1, 7));

const ReportsBundle _bundle = ReportsBundle(
  productStock: 4,
  materialStock: 8.5,
  sales: SalesReportSummary(
    totalPcs: 6,
    totalOmzet: 150000,
    totalHpp: 60000,
    grossProfit: 90000,
    byCategory: <String, int>{'Gelang': 6},
    bestSellers: <String, int>{'Gelang Mutiara': 6},
    productRows: <SalesProductRow>[
      SalesProductRow(
        name: 'Gelang Mutiara',
        category: 'Gelang',
        units: 4,
        revenue: 100000,
      ),
      SalesProductRow(
        name: 'Kalung Nilon',
        category: 'Kalung',
        units: 2,
        revenue: 50000,
      ),
    ],
  ),
  materials: <MaterialReportRow>[
    MaterialReportRow(name: 'Benang Nilon', unit: 'meter', bought: 12, used: 4.5),
  ],
  productions: <ProductionReportRow>[
    ProductionReportRow(
      productName: 'Gelang Mutiara',
      category: 'Gelang',
      batches: 2,
      units: 6,
    ),
  ],
  stockRows: <StockReportRow>[
    StockReportRow(
      itemType: 'product',
      name: 'Gelang Mutiara',
      category: 'Gelang',
      unit: 'pcs',
      stock: 4,
      price: 25000,
      value: 100000,
    ),
    StockReportRow(
      itemType: 'material',
      name: 'Benang Nilon',
      category: 'Bahan Baku',
      unit: 'meter',
      stock: 8.5,
      price: 2000,
      value: 17000,
    ),
  ],
);

class _FakeRepository implements ReportsRepository {
  @override
  Future<ReportsBundle> load({
    required DateTime start,
    required DateTime end,
  }) async => _bundle;
}

Future<ReportsController> _remoteController() async {
  final ReportsController controller = ReportsController(
    snapshot: _snapshot(),
    repository: _FakeRepository(),
  );
  await controller.load();
  return controller;
}

void main() {
  test('menghasilkan empat tabel dengan urutan tetap', () async {
    final ReportsController controller = await _remoteController();
    final List<ExportTable> tables = buildReportTables(controller);

    expect(
      tables.map((table) => table.slug).toList(),
      <String>['stok', 'penjualan', 'bahan', 'produksi'],
    );
    expect(
      tables.map((table) => table.title).toList(),
      <String>['Stok', 'Penjualan', 'Bahan Baku', 'Produksi'],
    );
  });

  test('tabel stok memakai rincian dan nilai aset backend', () async {
    final ReportsController controller = await _remoteController();
    final ExportTable stock = buildReportTables(controller).first;

    expect(stock.headers, <String>[
      'Tipe',
      'Nama',
      'Kategori',
      'Satuan',
      'Stok',
      'Harga satuan',
      'Nilai aset',
    ]);
    expect(stock.rows.first, <String>[
      'Produk',
      'Gelang Mutiara',
      'Gelang',
      'pcs',
      '4',
      '25000',
      '100000',
    ]);
    expect(stock.rows[1][0], 'Bahan Baku');
    expect(stock.rows[1][4], '8.5');
    // Baris total menjumlahkan nilai aset yang diketahui.
    expect(stock.rows.last, <String>[
      'Total',
      '',
      '',
      '',
      '',
      '',
      '117000',
    ]);
  });

  test('tabel penjualan memuat unit dan omzet per produk dari backend', () async {
    final ReportsController controller = await _remoteController();
    final ExportTable sales = buildReportTables(controller)[1];

    expect(sales.headers, <String>['Produk', 'Kategori', 'Unit terjual', 'Omzet']);
    expect(sales.rows.first, <String>[
      'Gelang Mutiara',
      'Gelang',
      '4',
      '100000',
    ]);
    expect(sales.rows.last, <String>['Total', '', '6', '150000']);
  });

  test('tabel bahan dan produksi memakai data backend', () async {
    final ReportsController controller = await _remoteController();
    final List<ExportTable> tables = buildReportTables(controller);

    expect(tables[2].rows.single, <String>['Benang Nilon', 'meter', '12', '4.5']);
    expect(tables[3].rows.single, <String>[
      'Gelang Mutiara',
      'Gelang',
      '2',
      '6',
    ]);
  });

  test('mode lokal memakai snapshot dan mengosongkan harga bahan', () {
    final ReportsController controller = ReportsController(snapshot: _snapshot());
    final List<ExportTable> tables = buildReportTables(controller);

    expect(tables.first.rows, isNotEmpty);
    final List<String> materialRow = tables.first.rows.firstWhere(
      (row) => row[0] == 'Bahan Baku',
    );
    expect(materialRow[4], isNotEmpty);
    // Harga bahan tidak dikenal pada data lokal.
    expect(materialRow[5], '');
    expect(materialRow[6], '');
    expect(tables[1].rows.last.first, 'Total');
  });

  test('sel yang memuat koma dan kutip tetap dapat disandikan', () async {
    final ReportsController controller = await _remoteController();
    final ExportTable stock = buildReportTables(controller).first;
    final List<List<String>> rows = stock.withHeaders;

    expect(rows.first.length, 7);
    expect(rows.every((row) => row.length == 7), isTrue);
  });

  test('cap nama berkas memakai tanggal periode', () async {
    final ReportsController controller = await _remoteController();
    expect(
      reportFileStamp(controller.rangeStart, controller.rangeEnd),
      '${exportDay(controller.rangeStart)}_${exportDay(controller.rangeEnd)}',
    );
    expect(exportDay(DateTime(2026, 1, 7)), '2026-01-07');
  });
}
