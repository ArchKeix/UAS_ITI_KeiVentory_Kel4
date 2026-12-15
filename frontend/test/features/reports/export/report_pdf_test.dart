import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:keikaicraft_inventory/features/dashboard/data/dashboard_dummy_data.dart';
import 'package:keikaicraft_inventory/features/reports/application/reports_controller.dart';
import 'package:keikaicraft_inventory/features/reports/data/reports_repository.dart';
import 'package:keikaicraft_inventory/features/reports/export/report_pdf.dart';

ReportsController _controller({ReportsRepository? repository}) => ReportsController(
  snapshot: DashboardDummyData.buildInventory(now: DateTime(2026, 1, 7)),
  repository: repository,
);

void main() {
  test('PDF dimulai dengan tanda berkas PDF dan diakhiri penutup', () async {
    final Uint8List bytes = await buildReportPdf(_controller());
    final String head = String.fromCharCodes(bytes.take(5));

    expect(head, '%PDF-');
    expect(bytes.length, greaterThan(2000));
    expect(String.fromCharCodes(bytes.sublist(bytes.length - 8)), contains('EOF'));
  });

  test('PDF memuat semua tabel sehingga berkas lebih besar dari ringkasan saja', () async {
    final Uint8List local = await buildReportPdf(_controller());
    final Uint8List remote = await buildReportPdf(
      _controller(
        repository: _FakeRepository(),
      ),
    );

    // Ringkasan backend menambah baris HPP dan laba kotor.
    expect(remote.length, isNot(local.length));
    expect(remote.length, greaterThan(2000));
  });

  test('karakter tipografis dinormalisasi agar font bawaan aman', () {
    expect(pdfSafeText('Gelang – Mutiara'), 'Gelang - Mutiara');
    expect(pdfSafeText('“Premium” & ‘Baru’'), '"Premium" & \'Baru\'');
    expect(pdfSafeText('Tunggu…'), 'Tunggu...');
    expect(pdfSafeText('a\u0000b\tc'), 'ab c');
    expect(pdfSafeText('emoji 😀 selesai'), 'emoji ? selesai');
    expect(pdfSafeText('Aman'), 'Aman');
  });
}

class _FakeRepository implements ReportsRepository {
  @override
  Future<ReportsBundle> load({
    required DateTime start,
    required DateTime end,
  }) async => const ReportsBundle(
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
          units: 6,
          revenue: 150000,
        ),
      ],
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
        batches: 1,
        units: 6,
      ),
    ],
  );
}
