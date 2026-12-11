import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/kk_status_chip.dart';
import '../../dashboard/domain/dashboard_data.dart';

/// Pemetaan visual untuk status stok, status produksi, status pesanan, dan
/// jenis perubahan stok agar tampilan konsisten di seluruh Monitoring.
abstract final class MonitoringStyles {
  // ------------------------------------------------------------- Stok

  static KkChipTone stockTone(StockStatus status) => switch (status) {
    StockStatus.aman => KkChipTone.teal,
    StockStatus.menipis => KkChipTone.warning,
    StockStatus.habis => KkChipTone.danger,
  };

  static IconData stockIcon(StockStatus status) => switch (status) {
    StockStatus.aman => Icons.check_circle_outline_rounded,
    StockStatus.menipis => Icons.warning_amber_rounded,
    StockStatus.habis => Icons.error_outline_rounded,
  };

  /// Warna batang meter (berare dari label status agar tetap terbaca).
  static Color stockMeterColor(StockStatus status) => switch (status) {
    StockStatus.aman => AppColors.teal,
    StockStatus.menipis => const Color(0xFFE0B100),
    StockStatus.habis => AppColors.danger,
  };

  static Color stockIconBackground(StockStatus status) => switch (status) {
    StockStatus.aman => AppColors.teal.withValues(alpha: 0.10),
    StockStatus.menipis => const Color(0xFFFDF2CF),
    StockStatus.habis => AppColors.danger.withValues(alpha: 0.08),
  };

  static Color stockIconColor(StockStatus status) => switch (status) {
    StockStatus.aman => AppColors.teal,
    StockStatus.menipis => const Color(0xFF8A6100),
    StockStatus.habis => AppColors.danger,
  };

  // ------------------------------------------------------------- Produksi

  static KkChipTone productionTone(ProductionStatus status) =>
      switch (status) {
        ProductionStatus.direncanakan => KkChipTone.neutral,
        ProductionStatus.dikerjakan => KkChipTone.teal,
        ProductionStatus.selesai => KkChipTone.lime,
        ProductionStatus.dibatalkan => KkChipTone.danger,
      };

  static IconData productionIcon(ProductionStatus status) => switch (status) {
    ProductionStatus.direncanakan => Icons.event_outlined,
    ProductionStatus.dikerjakan => Icons.precision_manufacturing_outlined,
    ProductionStatus.selesai => Icons.task_alt_rounded,
    ProductionStatus.dibatalkan => Icons.block_outlined,
  };

  // ------------------------------------------------------------- Pesanan

  static KkChipTone orderTone(OrderStatus status) => switch (status) {
    OrderStatus.baru => KkChipTone.neutral,
    OrderStatus.diproses => KkChipTone.teal,
    OrderStatus.siap => KkChipTone.lime,
    OrderStatus.selesai => KkChipTone.neutral,
  };

  // ------------------------------------------------------------- Riwayat

  static IconData movementIcon(StockMovementType type) => switch (type) {
    StockMovementType.masuk => Icons.south_west_rounded,
    StockMovementType.keluar => Icons.north_east_rounded,
    StockMovementType.penjualan => Icons.point_of_sale_rounded,
    StockMovementType.penyesuaian => Icons.tune_rounded,
  };

  /// Ada pertumbuhan (stok bertambah) → teal; berkurang → forest/danger.
  static Color movementColor(StockMovementType type, {required bool increase}) {
    if (type == StockMovementType.penyesuaian) {
      return increase ? AppColors.teal : AppColors.forest;
    }
    return type == StockMovementType.masuk ? AppColors.teal : AppColors.forest;
  }

  static Color movementBackground(StockMovementType type, {required bool increase}) {
    final Color base = movementColor(type, increase: increase);
    return base.withValues(alpha: 0.10);
  }
}
