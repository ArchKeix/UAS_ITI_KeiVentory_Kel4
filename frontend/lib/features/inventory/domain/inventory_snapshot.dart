import 'package:flutter/foundation.dart';

import '../../dashboard/domain/dashboard_data.dart';
import '../domain/inventory_stock.dart';

/// Snapshot tunggal inventaris Keikaicraft.
///
/// Menjadi satu-satunya sumber data lokal (tanpa backend/database). Beranda
/// dan Monitoring membaca objek yang sama, sehingga ringkasan di Dashboard
/// selalu konsisten dengan daftar riwayat dan status di Monitoring.
@immutable
class InventorySnapshot {
  const InventorySnapshot({
    required this.products,
    required this.materials,
    required this.production,
    required this.orders,
    required this.stockHistory,
    required this.todaySales,
    required this.salesTrend,
    required this.updateTime,
  });

  final List<DashboardProduct> products;
  final List<DashboardMaterial> materials;
  final List<ProductionBatch> production;
  final List<CustomOrder> orders;

  /// Riwayat perubahan stok (terbaru → terlama).
  final List<StockMovement> stockHistory;

  final List<SalesPoint> todaySales;
  final List<SalesPoint> salesTrend;

  /// Waktu pembaruan data (tanggal saja).
  final DateTime updateTime;

  /// Semua kategori produk yang ada, terurut alfabetis.
  List<String> get productCategories {
    final List<String> categories = products
        .map((p) => p.category)
        .toSet()
        .toList()
      ..sort();
    return categories;
  }
}
