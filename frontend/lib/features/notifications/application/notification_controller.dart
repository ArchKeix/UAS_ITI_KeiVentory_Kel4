import 'package:flutter/foundation.dart';

import '../data/notification_repository.dart';
import '../domain/inventory_notification.dart';

/// Status pemuatan pusat notifikasi.
enum NotificationStatus { loading, ready, error }

class NotificationController extends ChangeNotifier {
  NotificationController({required this.repository});

  final NotificationRepository repository;

  NotificationStatus _status = NotificationStatus.loading;
  String? _errorMessage;
  List<InventoryNotification> _notifications = const <InventoryNotification>[];
  NotificationSettings _settings = NotificationSettings.allEnabled;

  NotificationStatus get status => _status;
  String? get errorMessage => _errorMessage;
  NotificationSettings get settings => _settings;

  List<InventoryNotification> get notifications =>
      List<InventoryNotification>.unmodifiable(
        _notifications.where((item) => _settings.isEnabled(item.type)),
      );

  int get unreadCount => notifications.where((item) => !item.isRead).length;
  bool isEnabled(InventoryNotificationType type) => _settings.isEnabled(type);

  Future<void> load() async {
    _status = NotificationStatus.loading;
    _errorMessage = null;
    notifyListeners();
    try {
      final NotificationFeed feed = await repository.load();
      _notifications = feed.notifications;
      _settings = feed.settings;
      _status = NotificationStatus.ready;
    } on Object catch (error) {
      _status = NotificationStatus.error;
      _errorMessage = error is Exception && error.toString().isNotEmpty
          ? error.toString()
          : 'Notifikasi gagal dimuat. Silakan coba lagi.';
    }
    notifyListeners();
  }

  Future<void> markRead(String id) async {
    _update(id, true);
    await repository.markRead(id);
  }

  /// Status "belum dibaca" hanya di memori; backend menyimpan status dibaca.
  void markUnread(String id) => _update(id, false);

  Future<void> markAllRead() async {
    _notifications = _notifications
        .map((item) => item.copyWith(isRead: true))
        .toList();
    notifyListeners();
    await repository.markAllRead();
  }

  Future<void> toggleType(InventoryNotificationType type, bool enabled) async {
    _settings = _settings.copyWith(type, enabled);
    notifyListeners();
    await repository.saveSettings(_settings);
  }

  void _update(String id, bool read) {
    _notifications = _notifications
        .map((item) => item.id == id ? item.copyWith(isRead: read) : item)
        .toList();
    notifyListeners();
  }
}
