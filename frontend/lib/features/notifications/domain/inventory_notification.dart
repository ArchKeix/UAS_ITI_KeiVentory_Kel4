import 'package:flutter/foundation.dart';

enum InventoryNotificationType {
  outOfStock('Stok habis'),
  lowStock('Stok menipis'),
  orderReminder('Pengingat pesanan'),
  dailyTransaction('Pengingat transaksi');

  const InventoryNotificationType(this.label);
  final String label;
}

@immutable
class InventoryNotification {
  const InventoryNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.createdAt,
    this.isRead = false,
  });

  final String id;
  final String title;
  final String message;
  final InventoryNotificationType type;
  final DateTime createdAt;
  final bool isRead;

  InventoryNotification copyWith({bool? isRead}) => InventoryNotification(
    id: id,
    title: title,
    message: message,
    type: type,
    createdAt: createdAt,
    isRead: isRead ?? this.isRead,
  );
}
