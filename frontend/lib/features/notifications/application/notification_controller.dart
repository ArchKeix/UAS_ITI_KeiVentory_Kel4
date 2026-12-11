import 'package:flutter/foundation.dart';

import '../../inventory/domain/inventory_snapshot.dart';
import '../data/notification_dummy_data.dart';
import '../domain/inventory_notification.dart';

class NotificationController extends ChangeNotifier {
  NotificationController({required InventorySnapshot snapshot})
    : _notifications = NotificationDummyData.build(snapshot);

  List<InventoryNotification> _notifications;
  final Set<InventoryNotificationType> _enabledTypes =
      Set<InventoryNotificationType>.of(InventoryNotificationType.values);

  List<InventoryNotification> get notifications => List.unmodifiable(
    _notifications.where((item) => _enabledTypes.contains(item.type)),
  );
  int get unreadCount => notifications.where((item) => !item.isRead).length;
  bool isEnabled(InventoryNotificationType type) => _enabledTypes.contains(type);

  void markRead(String id) => _update(id, true);
  void markUnread(String id) => _update(id, false);
  void markAllRead() {
    _notifications = _notifications.map((item) => item.copyWith(isRead: true)).toList();
    notifyListeners();
  }

  void toggleType(InventoryNotificationType type, bool enabled) {
    if (enabled) {
      _enabledTypes.add(type);
    } else {
      _enabledTypes.remove(type);
    }
    notifyListeners();
  }

  void _update(String id, bool read) {
    _notifications = _notifications
        .map((item) => item.id == id ? item.copyWith(isRead: read) : item)
        .toList();
    notifyListeners();
  }
}
