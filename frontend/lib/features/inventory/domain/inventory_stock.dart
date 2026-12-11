import 'package:flutter/foundation.dart';

import '../../../core/utils/day_dates.dart';
import '../../../core/utils/stock_rules.dart';

/// Status ketersediaan stok (produk maupun bahan baku).
enum StockStatus {
  aman('Aman', 'Stok di atas batas minimum.'),
  menipis('Menipis', 'Stok mendekati/sama dengan batas minimum.'),
  habis('Habis', 'Stok kosong, perlu segera diisi ulang.');

  const StockStatus(this.label, this.description);

  /// Label singkat berbahasa Indonesia (`Aman`, `Menipis`, `Habis`).
  final String label;

  /// Keterangan singkat untuk tooltip/detail.
  final String description;
}

/// Satuan bahan baku.
enum MaterialUnit {
  pcs('pcs', 'pcs'),
  gram('gram', 'gr'),
  meter('meter', 'm'),
  pak('pak', 'pak');

  const MaterialUnit(this.label, this.shortLabel);

  /// Nama satuan lengkap (`gram`, `meter`).
  final String label;

  /// Singkatan satuan untuk ruang sempit (`gr`, `m`).
  final String shortLabel;
}

/// Jenis item yang tercatat pada riwayat stok.
enum StockItemType {
  produk('Produk'),
  bahan('Bahan Baku');

  const StockItemType(this.label);

  final String label;
}

/// Jenis perubahan stok.
enum StockMovementType {
  masuk('Masuk'),
  keluar('Keluar'),
  penjualan('Penjualan'),
  penyesuaian('Penyesuaian');

  const StockMovementType(this.label);

  final String label;
}

/// Status batch produksi.
enum ProductionStatus {
  direncanakan('Direncanakan'),
  dikerjakan('Dikerjakan'),
  selesai('Selesai'),
  dibatalkan('Dibatalkan');

  const ProductionStatus(this.label);

  final String label;
}

/// Status pesanan custom.
enum OrderStatus {
  baru('Baru'),
  diproses('Diproses'),
  siap('Siap'),
  selesai('Selesai');

  const OrderStatus(this.label);

  final String label;
}

/* ------------------------------------------------------------------------- */
/* Produk jadi                                                               */
/* ------------------------------------------------------------------------- */

/// Produk jadi yang dijual Keikaicraft.
@immutable
class DashboardProduct {
  const DashboardProduct({
    required this.id,
    required this.name,
    required this.category,
    required this.stock,
    required this.minStock,
    required this.price,
  });

  final String id;
  final String name;
  final String category;
  final int stock;

  /// Batas minimum stok sebelum dianggap [StockStatus.menipis].
  final int minStock;

  /// Harga jual satuan (rupiah).
  final int price;

  StockStatus get status =>
      stockStatusOf(stock: stock, minStock: minStock);

  /// Nilai total stok (harga × stok).
  int get stockValue => stock * price;

  /// Apakah produk perlu perhatian (menipis atau habis).
  bool get needsAttention => status != StockStatus.aman;

  /// Isi meter relatif terhadap 2× batas minimum (1.0 = penuh).
  double get fillRatio {
    if (minStock <= 0) return stock > 0 ? 1 : 0;
    return (stock / (minStock * 2)).clamp(0.0, 1.0);
  }
}

/* ------------------------------------------------------------------------- */
/* Bahan baku                                                                */
/* ------------------------------------------------------------------------- */

/// Bahan baku mentah untuk produksi.
@immutable
class DashboardMaterial {
  const DashboardMaterial({
    required this.id,
    required this.name,
    required this.unit,
    required this.stock,
    required this.minStock,
  });

  final String id;
  final String name;
  final MaterialUnit unit;

  /// Stok saat ini (boleh desimal, mis. `7,5 meter`).
  final double stock;

  /// Batas minimum stok.
  final double minStock;

  StockStatus get status =>
      stockStatusOf(stock: stock, minStock: minStock);

  bool get needsAttention => status != StockStatus.aman;

  /// Isi meter relatif terhadap 2× batas minimum (1.0 = penuh).
  double get fillRatio {
    if (minStock <= 0) return stock > 0 ? 1 : 0;
    return (stock / (minStock * 2)).clamp(0.0, 1.0);
  }
}

/* ------------------------------------------------------------------------- */
/* Penjualan                                                                 */
/* ------------------------------------------------------------------------- */

/// Satu titik data penjualan (per hari atau per transaksi harian).
@immutable
class SalesPoint {
  const SalesPoint({
    required this.date,
    required this.units,
    required this.revenue,
  });

  final DateTime date;

  /// Jumlah unit terjual.
  final int units;

  /// Pendapatan (rupiah).
  final int revenue;

  /// Nilai rata-rata per unit.
  double get averagePrice => units == 0 ? 0 : revenue / units;
}

/* ------------------------------------------------------------------------- */
/* Produksi                                                                  */
/* ------------------------------------------------------------------------- */

/// Satu batch produksi produk jadi.
@immutable
class ProductionBatch {
  const ProductionBatch({
    required this.id,
    required this.productName,
    required this.target,
    required this.completed,
    required this.status,
    required this.startedAt,
  });

  final String id;
  final String productName;

  /// Target unit yang ingin diproduksi.
  final int target;

  /// Unit yang sudah selesai.
  final int completed;

  final ProductionStatus status;

  /// Tanggal mulai (tanggal rencana untuk status direncanakan).
  final DateTime startedAt;

  /// Persentase penyelesaian 0–1.
  double get progress {
    if (target <= 0) return 0;
    return (completed / target).clamp(0.0, 1.0);
  }

  /// Sisa unit yang belum selesai.
  int get remaining => (target - completed).clamp(0, target);

  bool get isRunning => status == ProductionStatus.dikerjakan;

  bool get isDone => status == ProductionStatus.selesai;
}

/* ------------------------------------------------------------------------- */
/* Pesanan custom                                                            */
/* ------------------------------------------------------------------------- */

/// Pesanan custom dari pelanggan.
@immutable
class CustomOrder {
  const CustomOrder({
    required this.id,
    required this.customerName,
    required this.description,
    required this.quantity,
    required this.deadline,
    required this.status,
  });

  final String id;
  final String customerName;
  final String description;

  /// Jumlah unit yang dipesan.
  final int quantity;

  /// Tenggat pengiriman.
  final DateTime deadline;

  final OrderStatus status;

  /// Selisih hari hingga [deadline] dari [today] (negatif = lewat).
  int daysUntil(DateTime today) => DayDates.daysBetween(today, deadline);

  /// Mendekati tenggat: ≤ 3 hari (termasuk yang sudah lewat).
  bool isUrgent(DateTime today) => daysUntil(today) <= 3;
}

/* ------------------------------------------------------------------------- */
/* Riwayat stok                                                              */
/* ------------------------------------------------------------------------- */

/// Satu catatan perubahan stok.
@immutable
class StockMovement {
  const StockMovement({
    required this.id,
    required this.date,
    required this.type,
    required this.item,
    required this.itemType,
    required this.change,
    required this.resultingStock,
    required this.unit,
    this.note,
  });

  final String id;
  final DateTime date;
  final StockMovementType type;

  /// Nama produk/bahan yang berubah.
  final String item;

  final StockItemType itemType;

  /// Perubahan bertanda (`+4`, `-120`).
  final double change;

  /// Stok setelah perubahan.
  final double resultingStock;

  /// Satuan (`pcs`, `gram`, `meter`, `pak`).
  final String unit;

  /// Keterangan opsional (sumber perubahan).
  final String? note;

  bool get isIncrease => change > 0;

  double get magnitude => change.abs();
}
