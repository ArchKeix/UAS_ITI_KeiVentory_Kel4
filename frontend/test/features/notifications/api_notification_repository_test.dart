import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:keikaicraft_inventory/core/data/api_client.dart';
import 'package:keikaicraft_inventory/features/notifications/application/notification_controller.dart';
import 'package:keikaicraft_inventory/features/notifications/data/notification_repository.dart';
import 'package:keikaicraft_inventory/features/notifications/domain/inventory_notification.dart';

const String _tokenKey = 'keikaicraft.auth.access_token';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => FlutterSecureStorage.setMockInitialValues(<String, String>{
      _tokenKey: 'token-uji',
    }),
  );

  test('memeriksa alert lalu memetakan notifikasi dan pengaturan', () async {
    final List<String> calls = <String>[];
    final repository = ApiNotificationRepository(
      client: ApiClient(
        baseUrl: 'https://example.test',
        client: MockClient((http.Request request) async {
          calls.add('${request.method} ${request.url.path}');
          return switch (request.url.path) {
            '/api/notifications/check-alerts' => http.Response(
              '{"created":1}',
              200,
            ),
            '/api/notifications' => http.Response(
              jsonEncode(<String, Object?>{
                'notifications': <Object?>[
                  <String, Object?>{
                    'id': 7,
                    'type': 'material_habis',
                    'item_id': null,
                    'message': 'Stok Benang Nilon HABIS',
                    'is_read': false,
                    'created_at': '2026-01-05T10:00:00Z',
                  },
                  <String, Object?>{
                    'id': 8,
                    'type': 'custom_order_due_today',
                    'item_id': null,
                    'message': 'Tenggat pesanan Rina (ORDER-1)',
                    'is_read': true,
                    'created_at': '2026-01-05T11:00:00Z',
                  },
                ],
                'unread_count': 1,
              }),
              200,
            ),
            '/api/notifications/settings' => http.Response(
              jsonEncode(<String, Object?>{
                'notif_stok_menipis': true,
                'notif_stok_habis': false,
                'notif_tenggat_custom': true,
                'notif_pengingat_harian': true,
                'jam_pengingat_harian': '19:30',
              }),
              200,
            ),
            _ => http.Response('', 204),
          };
        }),
      ),
    );

    final feed = await repository.load();

    expect(calls.first, 'POST /api/notifications/check-alerts');
    expect(feed.notifications.length, 2);
    expect(feed.notifications.first.type, InventoryNotificationType.outOfStock);
    expect(feed.notifications.first.title, 'Stok Benang Nilon HABIS');
    expect(feed.notifications.first.isRead, isFalse);
    expect(
      feed.notifications.last.type,
      InventoryNotificationType.orderReminder,
    );
    expect(feed.unreadCount, 1);
    expect(
      feed.settings.isEnabled(InventoryNotificationType.outOfStock),
      isFalse,
    );
    expect(feed.settings.dailyReminderTime, '19:30');
  });

  test('menandai dibaca dan menyimpan pengaturan ke backend', () async {
    final List<Map<String, Object?>> bodies = <Map<String, Object?>>[];
    final repository = ApiNotificationRepository(
      client: ApiClient(
        baseUrl: 'https://example.test',
        client: MockClient((http.Request request) async {
          if (request.body.isNotEmpty) {
            bodies.add(jsonDecode(request.body) as Map<String, Object?>);
          }
          return http.Response('', 204);
        }),
      ),
    );

    await repository.markRead('7');
    await repository.markAllRead();
    await repository.saveSettings(
      const NotificationSettings().copyWith(
        InventoryNotificationType.dailyTransaction,
        true,
      ),
    );

    expect(bodies.first, <String, Object?>{'id': 7});
    expect(bodies[1], <String, Object?>{'all': true});
    expect(bodies[2]['notif_pengingat_harian'], isTrue);
    expect(bodies[2]['jam_pengingat_harian'], '20:00');
  });

  test(
    'controller memuat, menandai semua dibaca, dan menyimpan toggle',
    () async {
      final FakeNotificationRepository fake = FakeNotificationRepository();
      final NotificationController controller = NotificationController(
        repository: fake,
      );

      await controller.load();
      expect(controller.status, NotificationStatus.ready);
      expect(controller.notifications.length, 2);
      expect(controller.unreadCount, 1);

      await controller.markRead('1');
      expect(fake.readIds, <String>['1']);
      expect(controller.unreadCount, 0);

      await controller.markAllRead();
      expect(fake.markAllCalls, 1);

      await controller.toggleType(InventoryNotificationType.lowStock, false);
      expect(fake.saved, isNotNull);
      expect(controller.notifications.length, 1);
      expect(controller.isEnabled(InventoryNotificationType.lowStock), isFalse);
    },
  );

  test('controller melaporkan kegagalan pemuatan', () async {
    final NotificationController controller = NotificationController(
      repository: FakeNotificationRepository(fail: true),
    );
    await controller.load();
    expect(controller.status, NotificationStatus.error);
    expect(controller.errorMessage, contains('gagal'));
  });
}

class FakeNotificationRepository implements NotificationRepository {
  FakeNotificationRepository({this.fail = false});

  final bool fail;
  final List<String> readIds = <String>[];
  int markAllCalls = 0;
  NotificationSettings? saved;

  @override
  Future<NotificationFeed> load() async {
    if (fail) throw const ApiException('Notifikasi gagal dimuat.');
    return NotificationFeed(
      notifications: <InventoryNotification>[
        InventoryNotification(
          id: '1',
          title: 'Stok Benang menipis',
          message: 'Segera beli',
          type: InventoryNotificationType.lowStock,
          createdAt: DateTime.utc(2026, 1, 5),
        ),
        InventoryNotification(
          id: '2',
          title: 'Tenggat pesanan',
          message: 'H-2',
          type: InventoryNotificationType.orderReminder,
          createdAt: DateTime.utc(2026, 1, 4),
          isRead: true,
        ),
      ],
      unreadCount: 1,
      settings: NotificationSettings.allEnabled,
    );
  }

  @override
  Future<void> markRead(String id) async => readIds.add(id);

  @override
  Future<void> markAllRead() async => markAllCalls++;

  @override
  Future<void> saveSettings(NotificationSettings settings) async =>
      saved = settings;
}
