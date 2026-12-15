// Uji lapisan data frontend terhadap backend + database sungguhan.
//
// Dijalankan manual saat backend hidup:
//   flutter test test/live/live_api_test.dart \
//     -d LIVE_API_BASE_URL=http://127.0.0.1:3000 \
//     -d LIVE_USER=smoke_e2e -d LIVE_PASSWORD=...
//
// Tanpa `LIVE_API_BASE_URL` seluruh tes dilewati sehingga `flutter test` biasa
// tetap hermetis (tanpa jaringan).

import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:keikaicraft_inventory/core/data/api_client.dart';
import 'package:keikaicraft_inventory/features/dashboard/data/dashboard_repository.dart';
import 'package:keikaicraft_inventory/features/dashboard/domain/dashboard_data.dart';
import 'package:keikaicraft_inventory/features/inventory/data/inventory_repository.dart';
import 'package:keikaicraft_inventory/features/inventory/domain/inventory_snapshot.dart';
import 'package:keikaicraft_inventory/features/notifications/data/notification_repository.dart';
import 'package:keikaicraft_inventory/features/notifications/domain/inventory_notification.dart';
import 'package:keikaicraft_inventory/features/reports/application/reports_controller.dart';
import 'package:keikaicraft_inventory/features/reports/data/reports_repository.dart';
import 'package:keikaicraft_inventory/features/reports/export/report_exporter.dart';

const String liveBaseUrl = String.fromEnvironment('LIVE_API_BASE_URL');
const String liveUser = String.fromEnvironment('LIVE_USER');
const String livePassword = String.fromEnvironment('LIVE_PASSWORD');
const String tokenKey = 'keikaicraft.auth.access_token';

/// `true` saat dijalankan tepat setelah smoke test membuat data `SMOKE-*`,
/// sehingga keberadaan data tersebut diwajibkan.
const bool requireSmokeData = bool.fromEnvironment('LIVE_SMOKE');

class _MemoryWriter implements ReportFileWriter {
  final List<String> names = <String>[];
  final List<List<int>> bytes = <List<int>>[];

  @override
  Future<String> write({
    required String fileName,
    required List<int> bytes,
  }) async {
    names.add(fileName);
    this.bytes.add(bytes);
    return '/uji/$fileName';
  }
}

void main() {
  final bool skip = liveBaseUrl.trim().isEmpty;

  test('backend menerbitkan token untuk sesi nyata', () async {
    final http.Response res = await http.post(
      Uri.parse('$liveBaseUrl/api/auth/login'),
      headers: <String, String>{'Content-Type': 'application/json'},
      body: jsonEncode(<String, String>{
        'username': liveUser,
        'password': livePassword,
      }),
    );
    expect(res.statusCode, 200, reason: res.body);
    final String token =
        (jsonDecode(res.body) as Map<String, dynamic>)['access_token'] as String;
    FlutterSecureStorage.setMockInitialValues(<String, String>{
      tokenKey: token,
    });
  }, skip: skip);

  test('Monitoring membaca stok, riwayat, batch, dan pesanan nyata', () async {
    final InventorySnapshot snapshot = await ApiInventoryRepository(
      client: ApiClient(baseUrl: liveBaseUrl),
    ).load();

    expect(snapshot.products, isNotEmpty);
    expect(snapshot.materials, isNotEmpty);
    expect(snapshot.stockHistory, isNotEmpty);
    expect(snapshot.products.every((p) => p.stock >= 0), isTrue);
    expect(snapshot.updateTime.year, greaterThan(2000));

    final smoke = snapshot.products.where(
      (p) => p.name == 'Smoke Gelang' || p.id.startsWith('SMOKE-P-'),
    );
    if (requireSmokeData) expect(smoke, isNotEmpty);
    if (smoke.isNotEmpty) {
      expect(smoke.first.stock, 1);
    }
    final material = snapshot.materials.where(
      (m) => m.id.startsWith('SMOKE-M-'),
    );
    if (requireSmokeData) expect(material, isNotEmpty);
    if (material.isNotEmpty) {
      expect(material.first.stock, 9.0);
      expect(material.first.unit.label, 'gram');
    }
    expect(
      snapshot.stockHistory.any((h) => h.itemType.name.isNotEmpty),
      isTrue,
    );
  }, skip: skip);

  test('Beranda konsisten dengan Monitoring dan ringkasan backend', () async {
    final ApiClient client = ApiClient(baseUrl: liveBaseUrl);
    final DashboardData data = await ApiDashboardRepository(
      client: client,
    ).loadDashboard();

    // Angka Beranda harus berasal dari snapshot yang sama dengan Monitoring.
    final int monitored = data.products.fold(0, (sum, p) => sum + p.stock);
    expect(data.totalProductStock, monitored);
    expect(data.totalProductStock, greaterThanOrEqualTo(0));
    expect(data.salesTrend.length, greaterThan(0));
    expect(data.trend30.length, lessThanOrEqualTo(30));
    expect(data.totalRevenueToday, greaterThanOrEqualTo(0));

    // Penjualan hari ini dari backend tidak boleh melebihi tren 7 hari.
    expect(
      data.totalUnitsSoldToday,
      lessThanOrEqualTo(data.trendUnits(data.trend7)),
    );
  }, skip: skip);

  test('Laporan backend cocok dengan Monitoring dan menghitung HPP', () async {
    final ApiClient client = ApiClient(baseUrl: liveBaseUrl);
    final InventorySnapshot snapshot = await ApiInventoryRepository(
      client: client,
    ).load();
    final DateTime end = DateTime.now();
    final ReportsBundle bundle = await ApiReportsRepository(
      client: client,
    ).load(start: end.subtract(const Duration(days: 1)), end: end);

    final int monitoredStock = snapshot.products.fold(
      0,
      (sum, p) => sum + p.stock,
    );
    expect(bundle.productStock, monitoredStock);
    expect(bundle.sales.totalOmzet, greaterThanOrEqualTo(0));
    expect(
      bundle.sales.grossProfit,
      bundle.sales.totalOmzet - bundle.sales.totalHpp,
    );

    final smoke = bundle.sales.bestSellers.entries.where(
      (e) => e.key.startsWith('Smoke '),
    );
    if (requireSmokeData) expect(smoke, isNotEmpty);
    if (smoke.isNotEmpty) {
      expect(smoke.first.value, greaterThan(0));
      expect(bundle.sales.totalHpp, greaterThan(0));
    }
    for (final MaterialReportRow row in bundle.materials) {
      expect(row.bought, greaterThanOrEqualTo(0));
      expect(row.used, greaterThanOrEqualTo(0));
    }
  }, skip: skip);

  test('Ekspor CSV/PDF memakai angka server yang sedang aktif', () async {
    final ApiClient client = ApiClient(baseUrl: liveBaseUrl);
    final InventorySnapshot snapshot = await ApiInventoryRepository(
      client: client,
    ).load();
    final ReportsController controller = ReportsController(
      snapshot: snapshot,
      repository: ApiReportsRepository(client: client),
    )..setPeriod(ReportPeriod.bulanan);
    await controller.load();
    expect(controller.status, ReportsStatus.ready);

    final _MemoryWriter writer = _MemoryWriter();
    final ReportExportResult csv = await exportCsvReport(
      controller: controller,
      writer: writer,
    );
    expect(csv.count, 4);

    final String salesCsv = utf8.decode(writer.bytes[1].sublist(3));
    expect(salesCsv, startsWith('Produk,Kategori,Unit terjual,Omzet'));

    // Angka ringkasan CSV harus sama dengan angka backend.
    final String totalRow = salesCsv
        .split('\r\n')
        .firstWhere((row) => row.startsWith('Total,'));
    expect(totalRow, 'Total,,${controller.salesUnits},${controller.salesRevenue}');

    if (requireSmokeData) {
      expect(salesCsv, contains('Smoke Gelang'));
    }

    final ReportExportResult pdf = await exportPdfReport(
      controller: controller,
      writer: writer,
    );
    expect(pdf.count, 1);
    expect(String.fromCharCodes(writer.bytes.last.take(5)), '%PDF-');
  }, skip: skip);

  test('Notifikasi dan pengaturannya tersimpan di backend', () async {
    final ApiNotificationRepository repository = ApiNotificationRepository(
      client: ApiClient(baseUrl: liveBaseUrl),
    );
    final NotificationFeed feed = await repository.load();

    expect(feed.notifications.every((n) => n.title.isNotEmpty), isTrue);
    expect(feed.unreadCount, greaterThanOrEqualTo(0));
    expect(
      feed.settings.isEnabled(InventoryNotificationType.lowStock),
      isNotNull,
    );

    if (feed.notifications.isNotEmpty) {
      await repository.markRead(feed.notifications.first.id);
    }
    final NotificationFeed after = await repository.load();
    expect(after.notifications.length, feed.notifications.length);
  }, skip: skip);
}
