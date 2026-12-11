import 'package:flutter/foundation.dart';

import '../../inventory/domain/inventory_snapshot.dart';
import '../../inventory/domain/inventory_stock.dart';

enum ReportPeriod {
  harian('Harian', 1),
  mingguan('Mingguan', 7),
  bulanan('Bulanan', 30);

  const ReportPeriod(this.label, this.days);
  final String label;
  final int days;
}

class ReportsController extends ChangeNotifier {
  ReportsController({required this.snapshot});
  final InventorySnapshot snapshot;
  ReportPeriod _period = ReportPeriod.mingguan;

  ReportPeriod get period => _period;
  void setPeriod(ReportPeriod value) {
    if (_period == value) return;
    _period = value;
    notifyListeners();
  }

  List<SalesPoint> get salesPoints {
    final DateTime start = snapshot.updateTime.subtract(
      Duration(days: _period.days - 1),
    );
    return snapshot.salesTrend
        .where((point) => !point.date.isBefore(start))
        .toList();
  }

  int get salesUnits => salesPoints.fold(0, (sum, point) => sum + point.units);
  int get salesRevenue =>
      salesPoints.fold(0, (sum, point) => sum + point.revenue);
  int get totalProductStock =>
      snapshot.products.fold(0, (sum, product) => sum + product.stock);
  double get totalMaterialStock =>
      snapshot.materials.fold(0, (sum, material) => sum + material.stock);
  List<DashboardProduct> get attentionProducts =>
      snapshot.products.where((item) => item.needsAttention).toList();
  List<DashboardMaterial> get attentionMaterials =>
      snapshot.materials.where((item) => item.needsAttention).toList();
  int get completedBatches =>
      snapshot.production.where((batch) => batch.isDone).length;
  int get completedUnits =>
      snapshot.production.fold(0, (sum, batch) => sum + batch.completed);

  Map<String, int> get salesByProduct {
    final Map<String, int> result = {};
    for (final movement in snapshot.stockHistory) {
      if (movement.type == StockMovementType.penjualan) {
        result[movement.item] =
            (result[movement.item] ?? 0) + movement.magnitude.toInt();
      }
    }
    return result;
  }

  Map<String, int> get salesByCategory {
    final Map<String, int> result = {};
    for (final product in snapshot.products) {
      final int units = salesByProduct[product.name] ?? 0;
      result[product.category] = (result[product.category] ?? 0) + units;
    }
    return result;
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
}
