import '../../../core/utils/stock_rules.dart';
import '../../inventory/domain/inventory_stock.dart';

// Tipe inti (produk, bahan, produksi, pesanan, status, dsb.) didefinisikan di
// `inventory/domain` sebagai sumber data bersama. Re-ekspor di sini agar import
// Beranda yang sudah ada tetap bekerja tanpa duplikasi model.
export '../../inventory/domain/inventory_stock.dart';

/// Menghitung [StockStatus] dari stok aktual terhadap batas minimum.
StockStatus resolveStockStatus({
  required num stock,
  required num minStock,
}) {
  return stockStatusOf(stock: stock, minStock: minStock);
}

/// Meringkas produk, bahan, produksi, pesanan, dan tren menjadi data Beranda.
///
/// Semua angka dihitung dari snapshot inventaris yang sama dengan halaman
/// Monitoring, sehingga Dashboard dan Monitoring selalu konsisten.
class DashboardData {
  const DashboardData({
    required this.products,
    required this.materials,
    required this.todaySales,
    required this.runningProduction,
    required this.customOrders,
    required this.salesTrend,
    required this.serverTime,
  });

  final List<DashboardProduct> products;
  final List<DashboardMaterial> materials;

  /// Penjualan hari ini (dari tanggal [serverTime]).
  final List<SalesPoint> todaySales;

  final List<ProductionBatch> runningProduction;
  final List<CustomOrder> customOrders;

  /// Tren penjualan harian terbaru (urutan kronologis naik).
  final List<SalesPoint> salesTrend;

  /// Waktu "sekarang" dari data dummy (bukan jam perangkat).
  final DateTime serverTime;

  // ------------------------------------------------------------------ Totals

  int get totalProductStock => products.fold(0, (sum, p) => sum + p.stock);

  int get totalUnitsSoldToday => todaySales.fold(0, (sum, s) => sum + s.units);

  int get totalRevenueToday =>
      todaySales.fold(0, (sum, s) => sum + s.revenue);

  int get runningProductionCount =>
      runningProduction.where((b) => b.isRunning).length;

  int get plannedProductionCount =>
      runningProduction.where((b) => b.status == ProductionStatus.direncanakan)
          .length;

  List<DashboardMaterial> get lowStockMaterials =>
      materials.where((m) => m.status == StockStatus.menipis).toList();

  List<DashboardMaterial> get outOfStockMaterials =>
      materials.where((m) => m.status == StockStatus.habis).toList();

  int get lowStockCount => lowStockMaterials.length;

  int get outOfStockCount => outOfStockMaterials.length;

  /// Bahan yang perlu perhatian: habis lebih dulu, lalu menipis.
  List<DashboardMaterial> get attentionMaterials => <DashboardMaterial>[
    ...outOfStockMaterials,
    ...lowStockMaterials,
  ];

  /// Pesanan custom yang mendekati tenggat (≤ 3 hari), terdekat di atas.
  List<CustomOrder> get upcomingOrders {
    return customOrders.where((o) => o.isUrgent(serverTime)).toList()
      ..sort((a, b) => a.deadline.compareTo(b.deadline));
  }

  /// Produk jadi yang menipis atau habis.
  List<DashboardProduct> get productsNeedingAttention =>
      products.where((p) => p.status != StockStatus.aman).toList();

  /// Tren 7 hari terakhir (7 titik terakhir).
  List<SalesPoint> get trend7 {
    if (salesTrend.length <= 7) return salesTrend;
    return salesTrend.sublist(salesTrend.length - 7);
  }

  /// Tren 30 hari terakhir (maksimal 30 titik terakhir).
  List<SalesPoint> get trend30 {
    if (salesTrend.length <= 30) return salesTrend;
    return salesTrend.sublist(salesTrend.length - 30);
  }

  int trendRevenue(List<SalesPoint> points) =>
      points.fold(0, (sum, p) => sum + p.revenue);

  int trendUnits(List<SalesPoint> points) =>
      points.fold(0, (sum, p) => sum + p.units);
}
