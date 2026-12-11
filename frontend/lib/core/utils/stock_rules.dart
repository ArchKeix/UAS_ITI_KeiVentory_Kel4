import '../../features/inventory/domain/inventory_stock.dart';

/// Aturan status stok yang dipakai bersama oleh Beranda dan Monitoring.
///
/// - stok ≤ 0 → [StockStatus.habis]
/// - stok ≤ batas minimum → [StockStatus.menipis]
/// - selain itu → [StockStatus.aman]
StockStatus stockStatusOf({required num stock, required num minStock}) {
  if (stock <= 0) return StockStatus.habis;
  if (stock <= minStock) return StockStatus.menipis;
  return StockStatus.aman;
}
