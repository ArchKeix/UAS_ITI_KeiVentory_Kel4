import '../../../core/data/api_client.dart';
import '../../../core/data/api_config.dart';

/// Satu baris laporan pembelian/pemakaian bahan.
class MaterialReportRow {
  const MaterialReportRow({
    required this.name,
    required this.unit,
    required this.bought,
    required this.used,
  });

  final String name;
  final String unit;

  /// Total bahan masuk pada periode.
  final double bought;

  /// Total bahan terpakai (produksi + koreksi keluar) pada periode.
  final double used;
}

/// Satu baris laporan stok (produk atau bahan) beserta nilai asetnya.
class StockReportRow {
  const StockReportRow({
    required this.itemType,
    required this.name,
    required this.category,
    required this.unit,
    required this.stock,
    this.price,
    this.value,
  });

  /// `product` atau `material`.
  final String itemType;
  final String name;
  final String category;
  final String unit;
  final double stock;

  /// Harga satuan; `null` bila harga bahan belum diketahui (mode lokal).
  final int? price;

  /// Nilai aset stok (stok x harga); `null` bila [price] `null`.
  final int? value;

  bool get isProduct => itemType == 'product';
}

/// Penjualan satu produk pada periode laporan.
class SalesProductRow {
  const SalesProductRow({
    required this.name,
    required this.category,
    required this.units,
    this.revenue,
  });

  final String name;
  final String category;
  final int units;

  /// Omzet produk; `null` bila hanya dihitung dari data lokal.
  final int? revenue;
}

/// Ringkasan penjualan satu periode dari backend.
class SalesReportSummary {
  const SalesReportSummary({
    required this.totalPcs,
    required this.totalOmzet,
    required this.totalHpp,
    required this.grossProfit,
    required this.byCategory,
    required this.bestSellers,
    this.productRows = const <SalesProductRow>[],
  });

  final int totalPcs;
  final int totalOmzet;
  final int totalHpp;
  final int grossProfit;

  /// Unit terjual per kategori.
  final Map<String, int> byCategory;

  /// Unit terjual per produk, urut dari terlaris.
  final Map<String, int> bestSellers;

  /// Rincian per produk (termasuk omzet) untuk ekspor.
  final List<SalesProductRow> productRows;
}

/// Satu baris laporan produksi per produk.
class ProductionReportRow {
  const ProductionReportRow({
    required this.productName,
    required this.category,
    required this.batches,
    required this.units,
  });

  final String productName;
  final String category;
  final int batches;
  final int units;
}

/// Data laporan satu periode (stok, penjualan, bahan, produksi).
class ReportsBundle {
  const ReportsBundle({
    required this.productStock,
    required this.materialStock,
    required this.sales,
    required this.materials,
    required this.productions,
    this.stockRows = const <StockReportRow>[],
  });

  final int productStock;
  final double materialStock;
  final SalesReportSummary sales;
  final List<MaterialReportRow> materials;
  final List<ProductionReportRow> productions;

  /// Rincian stok per item (dipakai laporan dan ekspor CSV/PDF).
  final List<StockReportRow> stockRows;
}

/// Sumber data laporan.
abstract interface class ReportsRepository {
  Future<ReportsBundle> load({required DateTime start, required DateTime end});
}

/// Repository default sesuai konfigurasi build; `null` berarti laporan dihitung
/// dari snapshot inventaris lokal.
ReportsRepository? defaultReportsRepository() {
  if (hasApiBaseUrl) {
    return ApiReportsRepository(client: ApiClient(baseUrl: kApiBaseUrl));
  }
  return null;
}

/// Laporan dari backend Rust: query agregasi dijalankan pada database Turso.
class ApiReportsRepository implements ReportsRepository {
  ApiReportsRepository({required this.client});

  final ApiClient client;

  @override
  Future<ReportsBundle> load({
    required DateTime start,
    required DateTime end,
  }) async {
    final String period = 'start_date=${_day(start)}&end_date=${_day(end)}';
    final List<dynamic> stock =
        await client.get('/api/reports/stock') as List<dynamic>;
    final Map<String, dynamic> sales =
        await client.get('/api/reports/sales?$period') as Map<String, dynamic>;
    final List<dynamic> materials =
        await client.get('/api/reports/materials?$period') as List<dynamic>;
    final List<dynamic> productions =
        await client.get('/api/reports/productions?$period') as List<dynamic>;

    int productStock = 0;
    double materialStock = 0;
    final List<StockReportRow> stockRows = <StockReportRow>[];
    for (final dynamic raw in stock) {
      final Map<String, dynamic> row = raw as Map<String, dynamic>;
      final bool isProduct = '${row['item_type']}' == 'product';
      if (isProduct) {
        productStock += _int(row['stok_saat_ini']);
      } else {
        materialStock += _double(row['stok_saat_ini']);
      }
      stockRows.add(
        StockReportRow(
          itemType: '${row['item_type']}',
          name: '${row['name']}',
          category: isProduct ? '${row['category'] ?? '—'}' : 'Bahan Baku',
          unit: '${row['unit'] ?? (isProduct ? 'pcs' : '')}',
          stock: _double(row['stok_saat_ini']),
          price: row['harga_satuan'] == null
              ? null
              : _int(row['harga_satuan']),
          value: row['nilai_total_aset_stok'] == null
              ? null
              : _int(row['nilai_total_aset_stok']),
        ),
      );
    }
    stockRows.sort((a, b) {
      if (a.isProduct != b.isProduct) return a.isProduct ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    return ReportsBundle(
      productStock: productStock,
      materialStock: materialStock,
      sales: SalesReportSummary(
        totalPcs: _int(sales['total_pcs']),
        totalOmzet: _int(sales['total_omzet']),
        totalHpp: _int(sales['total_hpp']),
        grossProfit: _int(sales['estimasi_laba_kotor']),
        byCategory: <String, int>{
          for (final dynamic raw
              in (sales['by_category'] as List<dynamic>? ?? const <dynamic>[]))
            '${(raw as Map<String, dynamic>)['category']}': _int(
              raw['total_pcs'],
            ),
        },
        bestSellers: <String, int>{
          for (final dynamic raw
              in (sales['best_sellers'] as List<dynamic>? ?? const <dynamic>[]))
            '${(raw as Map<String, dynamic>)['name']}': _int(raw['total_pcs']),
        },
        productRows: <SalesProductRow>[
          for (final dynamic raw
              in (sales['best_sellers'] as List<dynamic>? ?? const <dynamic>[]))
            SalesProductRow(
              name: '${(raw as Map<String, dynamic>)['name']}',
              category: '${raw['category'] ?? '—'}',
              units: _int(raw['total_pcs']),
              revenue: _int(raw['total_rupiah']),
            ),
        ],
      ),
      materials: <MaterialReportRow>[
        for (final dynamic raw in materials)
          _materialRow(raw as Map<String, dynamic>),
      ],
      productions: <ProductionReportRow>[
        for (final dynamic raw in productions)
          ProductionReportRow(
            productName: '${(raw as Map<String, dynamic>)['name']}',
            category: '${raw['category'] ?? '—'}',
            batches: _int(raw['jumlah_batch_selesai']),
            units: _int(raw['total_unit_dihasilkan']),
          ),
      ],
      stockRows: stockRows,
    );
  }

  MaterialReportRow _materialRow(Map<String, dynamic> e) => MaterialReportRow(
    name: '${e['name']}',
    unit: '${e['unit']}',
    bought: _double(e['total_pembelian']),
    used:
        _double(e['total_pemakaian_produksi']) +
        _double(e['total_koreksi_keluar']),
  );

  static String _day(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static int _int(Object? value) => value is num ? value.toInt() : 0;

  static double _double(Object? value) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
}
