import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:keikaicraft_inventory/features/dashboard/data/dashboard_dummy_data.dart';
import 'package:keikaicraft_inventory/features/reports/application/reports_controller.dart';
import 'package:keikaicraft_inventory/features/reports/data/reports_repository.dart';
import 'package:keikaicraft_inventory/features/reports/export/report_exporter.dart';

class _RecordingWriter implements ReportFileWriter {
  _RecordingWriter({this.fail = false});

  final bool fail;
  final List<({String fileName, List<int> bytes})> writes =
      <({String fileName, List<int> bytes})>[];

  @override
  Future<String> write({
    required String fileName,
    required List<int> bytes,
  }) async {
    if (fail) throw const FileSystemException('Folder tidak dapat ditulis');
    writes.add((fileName: fileName, bytes: bytes));
    return '${Directory.systemTemp.path}${Platform.pathSeparator}$fileName';
  }
}

ReportsController _controller({ReportsRepository? repository}) => ReportsController(
  snapshot: DashboardDummyData.buildInventory(now: DateTime(2026, 1, 7)),
  repository: repository,
);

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
  ],
);

class _FakeRepository implements ReportsRepository {
  @override
  Future<ReportsBundle> load({
    required DateTime start,
    required DateTime end,
  }) async => _bundle;
}

void main() {
  test('ekspor CSV menulis empat berkas dengan nama berisi periode', () async {
    final _RecordingWriter writer = _RecordingWriter();
    final ReportsController controller = _controller(
      repository: _FakeRepository(),
    );
    await controller.load();

    final ReportExportResult result = await exportCsvReport(
      controller: controller,
      writer: writer,
    );

    expect(result.count, 4);
    expect(
      writer.writes.map((write) => write.fileName).toList(),
      <String>[
        'keikaicraft-stok-2026-01-01_2026-01-07.csv',
        'keikaicraft-penjualan-2026-01-01_2026-01-07.csv',
        'keikaicraft-bahan-2026-01-01_2026-01-07.csv',
        'keikaicraft-produksi-2026-01-01_2026-01-07.csv',
      ],
    );
    expect(result.folder, Directory.systemTemp.path);
  });

  test('berkas CSV berisi header, BOM, dan angka backend', () async {
    final _RecordingWriter writer = _RecordingWriter();
    final ReportsController controller = _controller(
      repository: _FakeRepository(),
    );
    await controller.load();

    await exportCsvReport(controller: controller, writer: writer);

    final List<int> stockBytes = writer.writes.first.bytes;
    expect(stockBytes.take(3).toList(), <int>[0xEF, 0xBB, 0xBF]);
    final String stock = utf8.decode(stockBytes.sublist(3));
    expect(stock.startsWith('Tipe,Nama,Kategori,Satuan,Stok'), isTrue);
    expect(stock, contains('Gelang Mutiara,Gelang,pcs,4,25000,100000'));
    expect(stock, contains('\r\n'));

    final String sales = utf8.decode(writer.writes[1].bytes.sublist(3));
    expect(sales, contains('Total,,6,150000'));

    final String materials = utf8.decode(writer.writes[2].bytes.sublist(3));
    expect(materials, contains('Benang Nilon,meter,12,4.5'));
  });

  test('ekspor PDF menulis satu berkas PDF', () async {
    final _RecordingWriter writer = _RecordingWriter();
    final ReportsController controller = _controller(
      repository: _FakeRepository(),
    );
    await controller.load();

    final ReportExportResult result = await exportPdfReport(
      controller: controller,
      writer: writer,
    );

    expect(result.count, 1);
    expect(writer.writes.single.fileName, 'keikaicraft-laporan-2026-01-01_2026-01-07.pdf');
    expect(
      String.fromCharCodes(writer.writes.single.bytes.take(5)),
      '%PDF-',
    );
  });

  test('mode lokal tetap dapat diekspor', () async {
    final _RecordingWriter writer = _RecordingWriter();
    final ReportsController controller = _controller();

    final ReportExportResult result = await exportCsvReport(
      controller: controller,
      writer: writer,
    );

    expect(result.count, 4);
    expect(writer.writes.length, 4);
  });

  test('penulis dokumen aplikasi membuat folder dan berkas nyata', () async {
    final Directory base = await Directory.systemTemp.createTemp('kk_ekspor');
    addTearDown(() => base.delete(recursive: true));
    final AppDocumentsReportWriter writer = AppDocumentsReportWriter(
      directoryProvider: () async => base,
    );
    final ReportsController controller = _controller();

    final ReportExportResult result = await exportCsvReport(
      controller: controller,
      writer: writer,
    );

    expect(result.count, 4);
    expect(
      result.folder.replaceAll(Platform.pathSeparator, '/'),
      contains('Keikaicraft/Laporan'),
    );
    for (final String path in result.files) {
      final File file = File(path);
      expect(file.existsSync(), isTrue);
      expect(file.readAsBytesSync().take(3).toList(), <int>[0xEF, 0xBB, 0xBF]);
    }
  });

  test('kegagalan menulis berkas diteruskan ke pemanggil', () async {
    final ReportsController controller = _controller();

    await expectLater(
      exportPdfReport(
        controller: controller,
        writer: _RecordingWriter(fail: true),
      ),
      throwsA(isA<FileSystemException>()),
    );
  });
}
