import '../application/reports_controller.dart';
import '../data/reports_repository.dart';
import 'csv_encoder.dart';

/// Satu tabel laporan yang bisa dicetak ke CSV atau PDF.
class ExportTable {
  const ExportTable({
    required this.title,
    required this.slug,
    required this.headers,
    required this.rows,
  });

  /// Judul manusiawi (`Stok`, `Penjualan`, ...).
  final String title;

  /// Nama pendek untuk nama berkas (`stok`, `penjualan`, ...).
  final String slug;

  final List<String> headers;
  final List<List<String>> rows;

  /// Header + isi, siap disandikan menjadi CSV.
  List<List<String>> get withHeaders => <List<String>>[headers, ...rows];

  bool get isEmpty => rows.isEmpty;
}

/// Tanggal ringkas `YYYY-MM-DD` untuk nama berkas.
String exportDay(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

/// Cap periode `awal_akhir` untuk nama berkas ekspor.
String reportFileStamp(DateTime start, DateTime end) =>
    '${exportDay(start)}_${exportDay(end)}';

String _typeLabel(StockReportRow row) => row.isProduct ? 'Produk' : 'Bahan Baku';

/// Empat tabel laporan (stok, penjualan, bahan baku, produksi) untuk periode
/// yang sedang aktif di halaman Laporan.
List<ExportTable> buildReportTables(ReportsController controller) {
  final List<StockReportRow> stockRows = controller.stockRows;
  final int? totalAsset = stockRows
      .map((row) => row.value)
      .whereType<int>()
      .fold<int?>(null, (sum, value) => (sum ?? 0) + value);

  final List<SalesProductRow> salesRows = controller.salesProductRows;

  return <ExportTable>[
    ExportTable(
      title: 'Stok',
      slug: 'stok',
      headers: const <String>[
        'Tipe',
        'Nama',
        'Kategori',
        'Satuan',
        'Stok',
        'Harga satuan',
        'Nilai aset',
      ],
      rows: <List<String>>[
        for (final StockReportRow row in stockRows)
          <String>[
            _typeLabel(row),
            row.name,
            row.category,
            row.unit,
            csvNumber(row.stock),
            csvOptionalNumber(row.price),
            csvOptionalNumber(row.value),
          ],
        if (totalAsset != null)
          <String>['Total', '', '', '', '', '', csvNumber(totalAsset)],
      ],
    ),
    ExportTable(
      title: 'Penjualan',
      slug: 'penjualan',
      headers: const <String>['Produk', 'Kategori', 'Unit terjual', 'Omzet'],
      rows: <List<String>>[
        for (final SalesProductRow row in salesRows)
          <String>[
            row.name,
            row.category,
            csvNumber(row.units),
            csvOptionalNumber(row.revenue),
          ],
        <String>[
          'Total',
          '',
          csvNumber(controller.salesUnits),
          csvNumber(controller.salesRevenue),
        ],
      ],
    ),
    ExportTable(
      title: 'Bahan Baku',
      slug: 'bahan',
      headers: const <String>[
        'Bahan',
        'Satuan',
        'Total pembelian',
        'Total pemakaian',
      ],
      rows: <List<String>>[
        for (final MaterialReportRow row in controller.materialRows)
          <String>[
            row.name,
            row.unit,
            csvNumber(row.bought),
            csvNumber(row.used),
          ],
      ],
    ),
    ExportTable(
      title: 'Produksi',
      slug: 'produksi',
      headers: const <String>[
        'Produk',
        'Kategori',
        'Batch selesai',
        'Unit dihasilkan',
      ],
      rows: <List<String>>[
        for (final ProductionReportRow row in controller.productionRows)
          <String>[
            row.productName,
            row.category,
            csvNumber(row.batches),
            csvNumber(row.units),
          ],
      ],
    ),
  ];
}
