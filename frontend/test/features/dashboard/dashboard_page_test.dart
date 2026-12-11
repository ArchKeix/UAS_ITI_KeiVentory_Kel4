import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:keikaicraft_inventory/app/auth_scope.dart';
import 'package:keikaicraft_inventory/app/keikaicraft_app.dart';
import 'package:keikaicraft_inventory/features/auth/application/auth_controller.dart';
import 'package:keikaicraft_inventory/features/auth/data/auth_local_storage.dart';
import 'package:keikaicraft_inventory/features/auth/data/mock_auth_repository.dart';
import 'package:keikaicraft_inventory/features/dashboard/presentation/pages/dashboard_page.dart';

AuthController _authenticatedController() {
  return AuthController(
    repository: MockAuthRepository(
      storage: AuthLocalStorage(),
      networkDelay: Duration.zero,
    ),
  );
}

Future<void> _pumpAuthenticated(
  WidgetTester tester,
  Size size, {
  bool viaApp = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final AuthController controller = _authenticatedController();
  await controller.restoreSession();
  await controller.login(username: 'keikaicraft', password: 'keika123');

  if (viaApp) {
    await tester.pumpWidget(
      KeikaicraftApp(controller: controller, minimumSplash: Duration.zero),
    );
  } else {
    await tester.pumpWidget(
      AuthScope(
        controller: controller,
        child: const MaterialApp(home: DashboardPage()),
      ),
    );
  }
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('dashboard menampilkan ringkasan dan aksi cepat di ponsel', (
    tester,
  ) async {
    await _pumpAuthenticated(tester, const Size(430, 1000));

    expect(find.text('Ringkasan Hari Ini'), findsOneWidget);
    expect(find.text('Aksi Cepat'), findsOneWidget);

    // Empat kartu statistik utama.
    expect(find.text('Total Stok Produk Jadi'), findsOneWidget);
    expect(find.text('Bahan Stok Menipis'), findsOneWidget);
    expect(find.text('Penjualan Hari Ini'), findsOneWidget);
    expect(find.text('Produksi Berjalan'), findsOneWidget);

    // Tiga pintasan aksi cepat.
    expect(find.text('Catat Penjualan'), findsOneWidget);
    expect(find.text('Bahan Masuk'), findsOneWidget);
    expect(find.text('Mulai Produksi'), findsOneWidget);

    // Panel perhatian & grafik.
    expect(find.text('Tren Penjualan'), findsOneWidget);
    expect(find.text('Bahan Perlu Perhatian'), findsOneWidget);
    expect(find.text('Peringatan Stok'), findsOneWidget);
  });

  testWidgets('grafik dapat beralih antara 7 hari dan 30 hari', (tester) async {
    await _pumpAuthenticated(tester, const Size(1440, 1200));

    expect(find.text('Pendapatan 7 hari terakhir'), findsOneWidget);

    await tester.tap(find.text('30 hari'));
    await tester.pumpAndSettle();

    expect(find.text('Pendapatan 30 hari terakhir'), findsOneWidget);
  });

  testWidgets('aksi cepat menampilkan umpan balik', (tester) async {
    await _pumpAuthenticated(tester, const Size(1440, 1200));

    await tester.tap(find.text('Catat Penjualan'));
    await tester.pump();

    expect(find.textContaining('Catat Penjualan: fitur'), findsOneWidget);
  });

  testWidgets('dashboard tampil responsif pada layar desktop', (tester) async {
    await _pumpAuthenticated(tester, const Size(1440, 1200));

    expect(find.text('Dashboard'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('login membuka dashboard lengkap melalui aplikasi', (
    tester,
  ) async {
    await _pumpAuthenticated(
      tester,
      const Size(1280, 1200),
      viaApp: true,
    );

    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Total Stok Produk Jadi'), findsOneWidget);
  });

  testWidgets('dashboard tidak meluap & tanpa error di berbagai lebar layar', (
    tester,
  ) async {
    // Lebar khas ponsel kecil, ponsel, tablet, laptop, dan desktop.
    const List<Size> sizes = <Size>[
      Size(360, 900),
      Size(430, 1000),
      Size(768, 1024),
      Size(1024, 900),
      Size(1440, 1200),
      Size(1920, 1080),
      // Layar pendek (ponsel landscape / jendela browser rendah).
      Size(360, 480),
      Size(640, 400),
      Size(844, 390),
      // Lebar menengah (kartu 2 kolom) dengan tinggi pendek.
      Size(700, 380),
      Size(1024, 360),
      Size(1100, 400),
    ];

    for (final Size size in sizes) {
      await _pumpAuthenticated(tester, size);

      expect(
        tester.takeException(),
        isNull,
        reason: 'Tata letak gagal pada ukuran ${size.width}x${size.height}',
      );
      // Konten inti tetap tersedia di setiap ukuran.
      expect(find.text('Total Stok Produk Jadi'), findsOneWidget);
      expect(find.text('Catat Penjualan'), findsOneWidget);
      expect(find.text('Tren Penjualan'), findsOneWidget);
    }
  });
}
