import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../dashboard/presentation/dashboard_format.dart';
import '../application/reports_controller.dart';
import 'export_table.dart';

/// Karakter tipografis yang tidak tersedia pada font bawaan PDF (Helvetica,
/// WinAnsi) diganti padanan ASCII agar teks tidak rusak atau gagal dicetak.
String pdfSafeText(String value) {
  const Map<String, String> replacements = <String, String>{
    '\u2013': '-',
    '\u2014': '-',
    '\u2018': "'",
    '\u2019': "'",
    '\u201C': '"',
    '\u201D': '"',
    '\u2026': '...',
    '\u00A0': ' ',
  };
  final StringBuffer buffer = StringBuffer();
  for (final int rune in value.runes) {
    final String char = String.fromCharCode(rune);
    final String? replacement = replacements[char];
    if (replacement != null) {
      buffer.write(replacement);
    } else if (rune == 0x09) {
      buffer.write(' ');
    } else if (rune < 0x20) {
      // Karakter kontrol dibuang.
      continue;
    } else if (rune > 0xFF) {
      buffer.write('?');
    } else {
      buffer.write(char);
    }
  }
  return buffer.toString();
}

/// Menyusun PDF laporan (ringkasan + empat tabel) untuk periode aktif.
Future<Uint8List> buildReportPdf(ReportsController controller) async {
  final pw.Document document = pw.Document(
    title: 'Laporan Keikaicraft',
    author: 'Keikaicraft Inventory',
    subject: 'Laporan stok, penjualan, bahan baku, dan produksi',
  );

  final pw.ThemeData theme = pw.ThemeData.withFont(
    base: pw.Font.helvetica(),
    bold: pw.Font.helveticaBold(),
  );
  final List<ExportTable> tables = buildReportTables(controller);

  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      theme: theme,
      margin: const pw.EdgeInsets.fromLTRB(32, 32, 32, 36),
      footer: (pw.Context context) => pw.Container(
        alignment: pw.Alignment.centerRight,
        margin: const pw.EdgeInsets.only(top: 8),
        child: pw.Text(
          'Halaman ${context.pageNumber} dari ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
        ),
      ),
      build: (pw.Context context) => <pw.Widget>[
        pw.Text(
          'Laporan Keikaicraft',
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          pdfSafeText(
            'Periode ${DashboardFormat.dateLong(controller.rangeStart)} '
            's.d. ${DashboardFormat.dateLong(controller.rangeEnd)}',
          ),
          style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
        ),
        pw.Text(
          controller.isRemote
              ? 'Sumber data: server (Turso)'
              : 'Sumber data: data lokal aplikasi',
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
        ),
        pw.SizedBox(height: 14),
        _summaryTable(controller),
        pw.SizedBox(height: 16),
        for (final ExportTable table in tables) ...<pw.Widget>[
          pw.Text(
            pdfSafeText(table.title),
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          if (table.isEmpty)
            pw.Text(
              'Belum ada data pada periode ini.',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: table.headers.map(pdfSafeText).toList(),
              data: <List<String>>[
                for (final List<String> row in table.rows)
                  row.map(pdfSafeText).toList(),
              ],
              headerStyle: pw.TextStyle(
                fontSize: 8,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.grey300,
              ),
              cellAlignment: pw.Alignment.centerLeft,
              cellAlignments: <int, pw.AlignmentGeometry>{
                for (int column = 2; column < table.headers.length; column++)
                  column: pw.Alignment.centerRight,
              },
            ),
          pw.SizedBox(height: 16),
        ],
      ],
    ),
  );

  return document.save();
}

pw.Widget _summaryTable(ReportsController controller) {
  final List<List<String>> rows = <List<String>>[
    <String>['Total stok produk', '${controller.totalProductStock} pcs'],
    <String>[
      'Total stok bahan',
      DashboardFormat.quantity(controller.totalMaterialStock),
    ],
    <String>['Unit terjual', '${controller.salesUnits} pcs'],
    <String>['Omzet penjualan', DashboardFormat.rupiah(controller.salesRevenue)],
    if (controller.isRemote) ...<List<String>>[
      <String>[
        'Estimasi HPP',
        DashboardFormat.rupiah(controller.salesRevenue - controller.grossProfit),
      ],
      <String>['Estimasi laba kotor', DashboardFormat.rupiah(controller.grossProfit)],
    ],
    <String>[
      'Batch produksi selesai',
      '${controller.completedBatches} batch',
    ],
    <String>['Unit diproduksi', '${controller.completedUnits} pcs'],
  ];

  return pw.Container(
    padding: const pw.EdgeInsets.all(10),
    decoration: pw.BoxDecoration(
      color: PdfColors.grey100,
      borderRadius: pw.BorderRadius.circular(4),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: <pw.Widget>[
        for (final List<String> row in rows)
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: <pw.Widget>[
              pw.Text(
                row[0],
                style: const pw.TextStyle(fontSize: 9),
              ),
              pw.Text(
                pdfSafeText(row[1]),
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
      ],
    ),
  );
}
