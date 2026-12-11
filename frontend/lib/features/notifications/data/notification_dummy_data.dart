import '../../inventory/domain/inventory_snapshot.dart';
import '../../inventory/domain/inventory_stock.dart';
import '../domain/inventory_notification.dart';

class NotificationDummyData {
  const NotificationDummyData._();

  static List<InventoryNotification> build(InventorySnapshot snapshot) {
    final DateTime today = snapshot.updateTime;
    final List<InventoryNotification> notifications = [];

    for (final DashboardStockEntry entry in _stockEntries(snapshot)) {
      if (entry.stock <= 0) {
        notifications.add(InventoryNotification(
          id: 'habis-${entry.id}',
          title: 'Stok ${entry.name} habis',
          message: 'Stok saat ini 0 ${entry.unit}. Segera lakukan pengadaan.',
          type: InventoryNotificationType.outOfStock,
          createdAt: today,
        ));
      } else if (entry.stock <= entry.minimum) {
        notifications.add(InventoryNotification(
          id: 'menipis-${entry.id}',
          title: 'Stok ${entry.name} menipis',
          message: 'Tersisa ${entry.stock} ${entry.unit}; batas minimum ${entry.minimum} ${entry.unit}.',
          type: InventoryNotificationType.lowStock,
          createdAt: today,
          isRead: entry.stock > entry.minimum * 0.75,
        ));
      }
    }

    for (final CustomOrder order in snapshot.orders) {
      final int daysLeft = order.daysUntil(today);
      if (daysLeft == 2 || daysLeft == 0) {
        notifications.add(InventoryNotification(
          id: 'pesanan-${order.id}',
          title: daysLeft == 0 ? 'Pesanan jatuh tempo hari ini' : 'Pesanan jatuh tempo H-2',
          message: '${order.customerName} · ${order.description} (${order.quantity} pcs).',
          type: InventoryNotificationType.orderReminder,
          createdAt: today,
          isRead: daysLeft == 2,
        ));
      }
    }

    notifications.add(InventoryNotification(
      id: 'transaksi-harian',
      title: 'Jangan lupa catat transaksi',
      message: 'Perbarui catatan transaksi hari ini agar data inventaris tetap akurat.',
      type: InventoryNotificationType.dailyTransaction,
      createdAt: today,
      isRead: true,
    ));

    notifications.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(notifications);
  }

  static Iterable<DashboardStockEntry> _stockEntries(InventorySnapshot snapshot) sync* {
    for (final product in snapshot.products) {
      yield DashboardStockEntry(product.id, product.name, product.stock.toDouble(), product.minStock.toDouble(), 'pcs');
    }
    for (final material in snapshot.materials) {
      yield DashboardStockEntry(material.id, material.name, material.stock, material.minStock, material.unit.label);
    }
  }
}

class DashboardStockEntry {
  const DashboardStockEntry(this.id, this.name, this.stock, this.minimum, this.unit);
  final String id;
  final String name;
  final double stock;
  final double minimum;
  final String unit;
}
