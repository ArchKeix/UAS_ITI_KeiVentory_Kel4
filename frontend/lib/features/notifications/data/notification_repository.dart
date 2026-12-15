import '../../../core/data/api_client.dart';
import '../../../core/data/api_config.dart';
import '../../inventory/domain/inventory_snapshot.dart';
import '../domain/inventory_notification.dart';
import 'notification_dummy_data.dart';

/// Preferensi jenis notifikasi (FR-64) beserta jam pengingat harian.
class NotificationSettings {
  const NotificationSettings({
    this.enabled = const <InventoryNotificationType, bool>{},
    this.dailyReminderTime = '20:00',
  });

  final Map<InventoryNotificationType, bool> enabled;
  final String dailyReminderTime;

  static const NotificationSettings allEnabled = NotificationSettings();

  bool isEnabled(InventoryNotificationType type) => enabled[type] ?? true;

  NotificationSettings copyWith(InventoryNotificationType type, bool value) =>
      NotificationSettings(
        enabled: <InventoryNotificationType, bool>{...enabled, type: value},
        dailyReminderTime: dailyReminderTime,
      );
}

/// Hasil pemuatan pusat notifikasi.
class NotificationFeed {
  const NotificationFeed({
    required this.notifications,
    required this.unreadCount,
    required this.settings,
  });

  final List<InventoryNotification> notifications;
  final int unreadCount;
  final NotificationSettings settings;
}

/// Sumber data pusat notifikasi.
abstract interface class NotificationRepository {
  Future<NotificationFeed> load();
  Future<void> markRead(String id);
  Future<void> markAllRead();
  Future<void> saveSettings(NotificationSettings settings);
}

/// Repository default sesuai konfigurasi build.
///
/// Tanpa `API_BASE_URL` (mis. pengujian) notifikasi disusun dari snapshot
/// lokal; `null` bila snapshot belum tersedia.
NotificationRepository? defaultNotificationRepository({
  InventorySnapshot? snapshot,
}) {
  if (hasApiBaseUrl) {
    return ApiNotificationRepository(client: ApiClient(baseUrl: kApiBaseUrl));
  }
  if (snapshot == null) return null;
  return LocalNotificationRepository(snapshot: snapshot);
}

/// Pusat notifikasi dari backend: pemeriksaan stok/tenggat dilakukan server
/// (`/api/notifications/check-alerts`) sehingga status baca dan preferensi
/// tersimpan di database.
class ApiNotificationRepository implements NotificationRepository {
  ApiNotificationRepository({required this.client});

  final ApiClient client;

  @override
  Future<NotificationFeed> load() async {
    // Pemeriksaan server boleh gagal tanpa menggagalkan daftar notifikasi.
    try {
      await client.post(
        '/api/notifications/check-alerts',
        fallback: 'Pemeriksaan notifikasi gagal.',
      );
    } on ApiException {
      /* daftar notifikasi tetap ditampilkan */
    }

    final Map<String, dynamic> data =
        await client.get('/api/notifications') as Map<String, dynamic>;
    final Map<String, dynamic> settings =
        await client.get('/api/notifications/settings') as Map<String, dynamic>;

    final List<InventoryNotification> items = <InventoryNotification>[
      for (final dynamic raw
          in (data['notifications'] as List<dynamic>? ?? const <dynamic>[]))
        _notification(raw as Map<String, dynamic>),
    ];

    return NotificationFeed(
      notifications: items,
      unreadCount: items.where((item) => !item.isRead).length,
      settings: _settings(settings),
    );
  }

  @override
  Future<void> markRead(String id) async {
    final int? numeric = int.tryParse(id);
    if (numeric == null) return;
    await client.post(
      '/api/notifications/read',
      body: <String, Object?>{'id': numeric},
    );
  }

  @override
  Future<void> markAllRead() => client
      .post('/api/notifications/read', body: <String, Object?>{'all': true})
      .then((_) {});

  @override
  Future<void> saveSettings(NotificationSettings settings) => client
      .post(
        '/api/notifications/settings',
        body: <String, Object?>{
          'notif_stok_menipis': settings.isEnabled(
            InventoryNotificationType.lowStock,
          ),
          'notif_stok_habis': settings.isEnabled(
            InventoryNotificationType.outOfStock,
          ),
          'notif_tenggat_custom': settings.isEnabled(
            InventoryNotificationType.orderReminder,
          ),
          'notif_pengingat_harian': settings.isEnabled(
            InventoryNotificationType.dailyTransaction,
          ),
          'jam_pengingat_harian': settings.dailyReminderTime,
        },
      )
      .then((_) {});

  InventoryNotification _notification(Map<String, dynamic> e) {
    final InventoryNotificationType type = _type('${e['type']}');
    return InventoryNotification(
      id: '${e['id']}',
      title: '${e['message']}'.trim(),
      message: _hint(type),
      type: type,
      createdAt: DateTime.tryParse('${e['created_at']}') ?? DateTime.now(),
      isRead: e['is_read'] == true,
    );
  }

  NotificationSettings _settings(Map<String, dynamic> e) =>
      NotificationSettings(
        enabled: <InventoryNotificationType, bool>{
          InventoryNotificationType.lowStock: e['notif_stok_menipis'] != false,
          InventoryNotificationType.outOfStock: e['notif_stok_habis'] != false,
          InventoryNotificationType.orderReminder:
              e['notif_tenggat_custom'] != false,
          InventoryNotificationType.dailyTransaction:
              e['notif_pengingat_harian'] == true,
        },
        dailyReminderTime: '${e['jam_pengingat_harian'] ?? '20:00'}',
      );

  static InventoryNotificationType _type(String value) {
    if (value.startsWith('custom_order')) {
      return InventoryNotificationType.orderReminder;
    }
    if (value.endsWith('_habis')) return InventoryNotificationType.outOfStock;
    if (value.endsWith('_menipis')) return InventoryNotificationType.lowStock;
    return InventoryNotificationType.dailyTransaction;
  }

  static String _hint(InventoryNotificationType type) => switch (type) {
    InventoryNotificationType.outOfStock =>
      'Stok sudah habis. Segera catat pengadaan agar produksi tidak berhenti.',
    InventoryNotificationType.lowStock =>
      'Stok mendekati batas minimum. Siapkan pembelian berikutnya.',
    InventoryNotificationType.orderReminder =>
      'Pesanan custom mendekati tenggat. Periksa batch produksinya.',
    InventoryNotificationType.dailyTransaction =>
      'Catat transaksi hari ini agar data inventaris tetap akurat.',
  };
}

/// Sumber notifikasi lokal yang disusun dari snapshot inventaris.
class LocalNotificationRepository implements NotificationRepository {
  LocalNotificationRepository({required InventorySnapshot snapshot})
    : _notifications = NotificationDummyData.build(snapshot);

  final List<InventoryNotification> _notifications;

  @override
  Future<NotificationFeed> load() async => NotificationFeed(
    notifications: List<InventoryNotification>.unmodifiable(_notifications),
    unreadCount: _notifications.where((item) => !item.isRead).length,
    settings: NotificationSettings.allEnabled,
  );

  @override
  Future<void> markRead(String id) async {}

  @override
  Future<void> markAllRead() async {}

  @override
  Future<void> saveSettings(NotificationSettings settings) async {}
}
