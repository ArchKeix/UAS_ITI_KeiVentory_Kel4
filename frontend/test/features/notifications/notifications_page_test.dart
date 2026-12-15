import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:keikaicraft_inventory/core/data/api_client.dart';

import 'package:keikaicraft_inventory/features/notifications/data/notification_repository.dart';
import 'package:keikaicraft_inventory/features/notifications/domain/inventory_notification.dart';
import 'package:keikaicraft_inventory/features/notifications/presentation/pages/notifications_page.dart';

Future<void> _pump(
  WidgetTester tester,
  NotificationRepository repository, {
  Size size = const Size(1000, 1400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: NotificationsPage(repository: repository)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('pusat notifikasi menampilkan data backend dan badge', (
    tester,
  ) async {
    final FakeRepository repo = FakeRepository();
    await _pump(tester, repo);

    expect(repo.loads, 1);
    expect(find.text('Pusat Notifikasi'), findsOneWidget);
    expect(find.text('1 belum dibaca'), findsOneWidget);
    expect(find.text('Stok Benang menipis'), findsOneWidget);
    expect(find.text('Tenggat pesanan'), findsOneWidget);
  });

  testWidgets('mengetuk notifikasi menandai dibaca di backend', (tester) async {
    final FakeRepository repo = FakeRepository();
    await _pump(tester, repo);

    await tester.tap(find.text('Stok Benang menipis'));
    await tester.pumpAndSettle();

    expect(repo.readIds, <String>['1']);
    expect(find.text('0 belum dibaca'), findsOneWidget);
  });

  testWidgets('mematikan jenis notifikasi menyimpan pengaturan', (
    tester,
  ) async {
    final FakeRepository repo = FakeRepository();
    await _pump(tester, repo);

    await tester.tap(find.text('Stok habis'));
    await tester.pumpAndSettle();

    expect(repo.saved, isNotNull);
    expect(
      repo.saved!.isEnabled(InventoryNotificationType.outOfStock),
      isFalse,
    );
  });

  testWidgets('tombol muat ulang memanggil backend lagi', (tester) async {
    final FakeRepository repo = FakeRepository();
    await _pump(tester, repo);

    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pumpAndSettle();

    expect(repo.loads, 2);
  });

  testWidgets('kegagalan pemuatan ditampilkan tanpa crash', (tester) async {
    final FakeRepository repo = FakeRepository(fail: true);
    await _pump(tester, repo);

    expect(find.text('Notifikasi gagal dimuat'), findsOneWidget);
    expect(find.text('Notifikasi gagal dimuat.'), findsOneWidget);
  });
}

class FakeRepository implements NotificationRepository {
  FakeRepository({this.fail = false});

  final bool fail;
  int loads = 0;
  final List<String> readIds = <String>[];
  NotificationSettings? saved;

  @override
  Future<NotificationFeed> load() async {
    loads++;
    if (fail) throw const ApiException('Notifikasi gagal dimuat.');
    return NotificationFeed(
      notifications: <InventoryNotification>[
        InventoryNotification(
          id: '1',
          title: 'Stok Benang menipis',
          message: 'Stok mendekati batas minimum.',
          type: InventoryNotificationType.lowStock,
          createdAt: DateTime(2026, 1, 5),
        ),
        InventoryNotification(
          id: '2',
          title: 'Tenggat pesanan',
          message: 'Pesanan custom mendekati tenggat.',
          type: InventoryNotificationType.orderReminder,
          createdAt: DateTime(2026, 1, 4),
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
  Future<void> markAllRead() async {}

  @override
  Future<void> saveSettings(NotificationSettings settings) async =>
      saved = settings;
}
