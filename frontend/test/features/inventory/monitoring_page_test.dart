import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:keikaicraft_inventory/app/home_shell.dart';
import 'package:keikaicraft_inventory/features/inventory/application/inventory_controller.dart';
import 'package:keikaicraft_inventory/features/inventory/data/inventory_repository.dart';
import 'package:keikaicraft_inventory/features/inventory/presentation/inventory_scope.dart';
import 'package:keikaicraft_inventory/features/inventory/presentation/pages/monitoring_page.dart';
import 'package:keikaicraft_inventory/features/inventory/presentation/widgets/monitoring_page_header.dart';

/// Membungkus [MonitoringPage] dengan controller siap pakai (tanpa jeda).
Future<InventoryController> _pumpMonitoring(
  WidgetTester tester,
  Size size, {
  MonitoringTab initialTab = MonitoringTab.produk,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final InventoryController controller = InventoryController(
    repository: LocalInventoryRepository(delay: Duration.zero),
  );
  await controller.load();
  addTearDown(controller.dispose);

  await tester.pumpWidget(
    InventoryScope(
      controller: controller,
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MonitoringPage(
              initialTab: initialTab,
              key: const ValueKey<String>('monitoring-under-test'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  testWidgets('Monitoring menampilkan header, ringkasan, dan modul produk', (
    tester,
  ) async {
    await _pumpMonitoring(tester, const Size(1440, 1200));

    expect(find.text('Pemantauan Inventaris'), findsOneWidget);
    expect(find.text('Produk'), findsWidgets);
    expect(find.text('Bahan Baku'), findsWidgets);
    expect(find.text('Riwayat Stok'), findsWidgets);
    expect(find.text('Produksi'), findsWidgets);

    // Tab Produk aktif secara default.
    expect(find.text('Daftar Produk'), findsOneWidget);
    expect(find.text('Detail Produk'), findsOneWidget);
    expect(find.text('Gelang Manik Daun'), findsWidgets);
  });

  testWidgets('filter status produk menyaring daftar', (tester) async {
    await _pumpMonitoring(tester, const Size(1440, 1400));

    expect(find.text('Pouch Rajut Kecil'), findsWidgets);

    // Pilih chip status "Habis" pada toolbar filter.
    await tester.tap(find.text('Habis').first);
    await tester.pumpAndSettle();

    expect(find.text('Reset filter'), findsWidgets);
    expect(find.text('Pouch Rajut Kecil'), findsWidgets);
    // Produk aman tersembunyi dari daftar.
    expect(find.text('Gantungan Kunci Aksara'), findsNothing);
  });

  testWidgets('berpindah modul menampilkan bahan baku', (tester) async {
    await _pumpMonitoring(tester, const Size(1440, 1400));

    await tester.tap(find.text('Bahan Baku').first);
    await tester.pumpAndSettle();

    expect(find.text('Daftar Bahan Baku'), findsOneWidget);
    expect(find.text('Detail Bahan'), findsOneWidget);
    expect(find.text('Manik-manik Kaca'), findsWidgets);
  });

  testWidgets('riwayat stok menampilkan ringkasan dan entri', (tester) async {
    await _pumpMonitoring(
      tester,
      const Size(1440, 1600),
      initialTab: MonitoringTab.riwayat,
    );

    expect(find.text('Jenis perubahan'), findsOneWidget);
    // Minimal satu entri riwayat tampil.
    expect(
      find.textContaining('Penjualan').evaluate().isNotEmpty,
      isTrue,
    );
  });

  testWidgets('produksi menampilkan batch dan pesanan custom', (tester) async {
    await _pumpMonitoring(
      tester,
      const Size(1440, 1600),
      initialTab: MonitoringTab.produksi,
    );

    expect(find.text('Batch Produksi'), findsOneWidget);
    expect(find.text('Pesanan Custom'), findsOneWidget);
    expect(find.text('Anting Resin Bunga'), findsWidgets);
    expect(find.text('Sinta Instagram'), findsOneWidget);
  });

  testWidgets('shell menampilkan navigasi Beranda dan Monitoring', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final InventoryController controller = InventoryController(
      repository: LocalInventoryRepository(delay: Duration.zero),
    );
    await controller.load();

    await tester.pumpWidget(
      MaterialApp(
        home: HomeShell(
          inventoryController: controller,
          initialDestination: HomeDestination.monitoring,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pemantauan Inventaris'), findsOneWidget);
    expect(find.text('Beranda'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Monitoring tidak meluap & tanpa error di berbagai ukuran', (
    tester,
  ) async {
    const List<Size> sizes = <Size>[
      Size(360, 900),
      Size(430, 1000),
      Size(768, 1024),
      Size(1024, 900),
      Size(1440, 1200),
      Size(1920, 1080),
      Size(360, 480),
      Size(844, 390),
      Size(700, 380),
    ];

    for (final MonitoringTab tab in MonitoringTab.values) {
      for (final Size size in sizes) {
        await _pumpMonitoring(tester, size, initialTab: tab);
        expect(
          tester.takeException(),
          isNull,
          reason:
              'Tata letak gagal pada modul ${tab.label} di ukuran '
              '${size.width}x${size.height}',
        );
      }
    }
  });
}
