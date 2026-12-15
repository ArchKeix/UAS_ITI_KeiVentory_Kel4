import 'package:flutter/foundation.dart';

import '../../dashboard/domain/dashboard_data.dart';
import '../../inventory/domain/inventory_snapshot.dart';
import '../../inventory/domain/inventory_stock.dart';
import '../data/reports_repository.dart';

enum ReportPeriod {
  harian('Harian', 1),
  mingguan('Mingguan', 7),
  bulanan('Bulanan', 30);

  const ReportPeriod(this.label, this.days);
  final String label;
  final int days;
}

/// Status pemuatan laporan API.
enum ReportsStatus { idle, loading, ready, error }

/// State holder Laporan.
///
/// Tanpa [repository] seluruh angka dihitung dari [snapshot] (mode lokal).
/// Dengan [repository] angka penjualan, bahan, dan produksi diambil dari
/// endpoint laporan backend untuk periode yang dipilih, sedangkan daftar stok
/// yang perlu perhatian tetap berasal dari snapshot yang sama dengan Monitoring.
class ReportsController extends ChangeNotifier {
  ReportsController({required this.snapshot, this.repository});

  final InventorySnapshot snapshot;
  final ReportsRepository? repository;

  ReportPeriod _period = ReportPeriod.mingguan;
  ReportsStatus _status = ReportsStatus.idle;
  String? _errorMessage;
  ReportsBundle? _bundle;

  ReportPeriod get period => _period;
  ReportsStatus get status => _status;
  String? get errorMessage => _errorMessage;
  bool get isLoading => _status == ReportsStatus.loading;

  /// `true` bila laporan dihitung dari backend.
  bool get isRemote => repository != null;

  /// Rentang tanggal laporan yang sedang dipilih (inklusif).
  DateTime get rangeStart =>
      snapshot.updateTime.subtract(Duration(days: _period.days - 1));

  DateTime get rangeEnd => snapshot.updateTime;

  void setPeriod(ReportPeriod value) {
    if (_period == value) return;
    _period = value;
    notifyListeners();
    if (repository != null) load();
  }

  /// Memuat ulang data laporan dari backend untuk periode aktif.
  Future<void> load() async {
    final ReportsRepository? repository = this.repository;
    if (repository == null) return;
    _status = ReportsStatus.loading;
    _errorMessage = null;
    notifyListeners();
    try {
      _bundle = await repository.load(start: rangeStart, end: rangeEnd);
      _status = ReportsStatus.ready;
    } on Object catch (error) {
      _status = ReportsStatus.error;
      _errorMessage = error is Exception && error.toString().isNotEmpty
          ? error.toString()
          : 'Laporan gagal dimuat. Silakan coba lagi.';
    }
    notifyListeners();
  }

  // ------------------------------------------------------------- Penjualan

  List<SalesPoint> get salesPoints {
    final DateTime start = rangeStart;
    return snapshot.salesTrend
        .where((point) => !point.date.isBefore(start))
        .toList();
  }

  int get salesUnits =>
      _bundle?.sales.totalPcs ??
      salesPoints.fold(0, (sum, point) => sum + point.units);

  int get salesRevenue =>
      _bundle?.sales.totalOmzet ??
      salesPoints.fold(0, (sum, point) => sum + point.revenue);

  /// Estimasi laba kotor (omzet − HPP). Hanya dihitung backend.
  int get grossProfit => _bundle?.sales.grossProfit ?? 0;

  Map<String, int> get salesByProduct {
    final Map<String, int>? remote = _bundle?.sales.bestSellers;
    if (remote != null) return remote;
    final Map<String, int> result = <String, int>{};
    for (final movement in snapshot.stockHistory) {
      if (movement.type == StockMovementType.penjualan) {
        result[movement.item] =
            (result[movement.item] ?? 0) + movement.magnitude.toInt();
      }
    }
    return result;
  }

  /// Rincian penjualan per produk untuk ekspor; omzet hanya dari backend.
  List<SalesProductRow> get salesProductRows {
    final List<SalesProductRow> remote =
        _bundle?.sales.productRows ?? const <SalesProductRow>[];
    if (remote.isNotEmpty) return remote;
    final Map<String, int> perProduct = salesByProduct;
    final List<SalesProductRow> rows = <SalesProductRow>[
      for (final MapEntry<String, int> entry in perProduct.entries)
        SalesProductRow(
          name: entry.key,
          category: snapshot.products
              .where((product) => product.name == entry.key)
              .map((product) => product.category)
              .firstOrNull ?? '—',
          units: entry.value,
        ),
    ]..sort((a, b) => b.units.compareTo(a.units));
    return rows;
  }

  Map<String, int> get salesByCategory {
    final Map<String, int>? remote = _bundle?.sales.byCategory;
    if (remote != null) return remote;
    final Map<String, int> result = <String, int>{};
    for (final product in snapshot.products) {
      final int units = salesByProduct[product.name] ?? 0;
      result[product.category] = (result[product.category] ?? 0) + units;
    }
    return result;
  }

  // ------------------------------------------------------------------ Stok

  int get totalProductStock =>
      _bundle?.productStock ??
      snapshot.products.fold(0, (sum, product) => sum + product.stock);

  double get totalMaterialStock =>
      _bundle?.materialStock ??
      snapshot.materials.fold(0, (sum, material) => sum + material.stock);

  /// Rincian stok per item: dari backend bila ada, jika tidak dari snapshot.
  List<StockReportRow> get stockRows {
    final List<StockReportRow> remote = _bundle?.stockRows ?? const <StockReportRow>[];
    if (remote.isNotEmpty) return remote;
    return <StockReportRow>[
      for (final DashboardProduct product in snapshot.products)
        StockReportRow(
          itemType: 'product',
          name: product.name,
          category: product.category,
          unit: 'pcs',
          stock: product.stock.toDouble(),
          price: product.price,
          value: product.stockValue,
        ),
      for (final DashboardMaterial material in snapshot.materials)
        StockReportRow(
          itemType: 'material',
          name: material.name,
          category: 'Bahan Baku',
          unit: material.unit.label,
          stock: material.stock,
        ),
    ];
  }

  List<DashboardProduct> get attentionProducts =>
      snapshot.products.where((item) => item.needsAttention).toList();

  List<DashboardMaterial> get attentionMaterials =>
      snapshot.materials.where((item) => item.needsAttention).toList();

  // ------------------------------------------------------------ Bahan baku

  /// Ringkasan pembelian & pemakaian per bahan pada periode aktif.
  List<MaterialReportRow> get materialRows {
    final List<MaterialReportRow>? remote = _bundle?.materials;
    if (remote != null) return remote;
    return <MaterialReportRow>[
      for (final DashboardMaterial material in snapshot.materials)
        MaterialReportRow(
          name: material.name,
          unit: material.unit.label,
          bought: totalMaterialIn(material.name),
          used: totalMaterialUsed(material.name),
        ),
    ];
  }

  List<StockMovement> get materialHistory => snapshot.stockHistory
      .where((movement) => movement.itemType == StockItemType.bahan)
      .toList();

  double totalMaterialIn(String item) => materialHistory
      .where(
        (movement) =>
            movement.item == item && movement.type == StockMovementType.masuk,
      )
      .fold(0, (sum, movement) => sum + movement.magnitude);

  double totalMaterialUsed(String item) => materialHistory
      .where(
        (movement) =>
            movement.item == item && movement.type == StockMovementType.keluar,
      )
      .fold(0, (sum, movement) => sum + movement.magnitude);

  // -------------------------------------------------------------- Produksi

  int get completedBatches {
    final List<ProductionReportRow>? rows = _bundle?.productions;
    if (rows != null) return rows.fold(0, (sum, row) => sum + row.batches);
    return snapshot.production.where((batch) => batch.isDone).length;
  }

  int get completedUnits {
    final List<ProductionReportRow>? rows = _bundle?.productions;
    if (rows != null) return rows.fold(0, (sum, row) => sum + row.units);
    return snapshot.production
        .where((batch) => batch.isDone)
        .fold(0, (sum, batch) => sum + batch.completed);
  }

  /// Rekap produksi selesai per produk: dari backend, jika tidak dari snapshot.
  List<ProductionReportRow> get productionRows {
    final List<ProductionReportRow> remote =
        _bundle?.productions ?? const <ProductionReportRow>[];
    if (remote.isNotEmpty) return remote;
    final Map<String, ProductionReportRow> grouped =
        <String, ProductionReportRow>{};
    for (final ProductionBatch batch in snapshot.production) {
      if (!batch.isDone) continue;
      final ProductionReportRow? previous = grouped[batch.productName];
      grouped[batch.productName] = ProductionReportRow(
        productName: batch.productName,
        category:
            snapshot.products
                .where((product) => product.name == batch.productName)
                .map((product) => product.category)
                .firstOrNull ??
            '—',
        batches: (previous?.batches ?? 0) + 1,
        units: (previous?.units ?? 0) + batch.completed,
      );
    }
    return grouped.values.toList()
      ..sort((a, b) => b.units.compareTo(a.units));
  }
}
