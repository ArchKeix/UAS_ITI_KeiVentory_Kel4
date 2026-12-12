import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:keikaicraft_inventory/app/keikaicraft_app.dart';
import 'package:keikaicraft_inventory/features/auth/application/auth_controller.dart';
import 'package:keikaicraft_inventory/features/auth/data/auth_local_storage.dart';
import 'package:keikaicraft_inventory/features/auth/data/mock_auth_repository.dart';

AuthController _controller() {
  return AuthController(
    repository: MockAuthRepository(
      storage: AuthLocalStorage(),
      networkDelay: Duration.zero,
    ),
  );
}

Future<void> _pumpApp(WidgetTester tester, AuthController controller) async {
  tester.view.physicalSize = const Size(430, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    KeikaicraftApp(controller: controller, minimumSplash: Duration.zero),
  );
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first,
  matching: find.byType(EditableText),
);

Future<void> _loginDemo(WidgetTester tester) async {
  await tester.tap(find.text('Isi kredensial demo'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Masuk'));
  await tester.pumpAndSettle();
}

/// Membuka menu akun di Dashboard lalu memilih [item].
Future<void> _openAccountMenu(WidgetTester tester, String item) async {
  await tester.tap(find.byTooltip('Menu akun'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(item).last);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('username tersimpan terpisah dari sesi login', () async {
    await AuthLocalStorage.saveUsername('admin');
    expect(await AuthLocalStorage.readUsername(), 'admin');

    await AuthLocalStorage.saveUsername(null);
    expect(await AuthLocalStorage.readUsername(), isNull);
  });

  testWidgets('layar login tampil dengan dua field input', (tester) async {
    await _pumpApp(tester, _controller());

    expect(find.text('Masuk ke akun'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
  });

  testWidgets('validasi field kosong tampil', (tester) async {
    await _pumpApp(tester, _controller());

    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    expect(find.text('Username wajib diisi.'), findsOneWidget);
    expect(find.text('Password wajib diisi.'), findsOneWidget);
  });

  testWidgets('toggle password menyembunyikan dan menampilkan teks', (
    tester,
  ) async {
    await _pumpApp(tester, _controller());

    expect(find.byTooltip('Tampilkan password'), findsOneWidget);

    await tester.tap(find.byTooltip('Tampilkan password'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Sembunyikan password'), findsOneWidget);
    expect(find.byTooltip('Tampilkan password'), findsNothing);
  });

  testWidgets('login salah menampilkan pesan kesalahan', (tester) async {
    await _pumpApp(tester, _controller());

    await tester.enterText(_field('Username'), 'keikaicraft');
    await tester.enterText(_field('Password'), 'passwordkeliru');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    expect(
      find.text('Username atau password salah. Silakan periksa kembali.'),
      findsOneWidget,
    );
    expect(find.text('Masuk ke akun'), findsOneWidget);
  });

  testWidgets('indikator loading tampil selama proses login', (tester) async {
    final AuthController controller = AuthController(
      repository: MockAuthRepository(
        storage: AuthLocalStorage(),
        networkDelay: const Duration(milliseconds: 500),
      ),
    );
    await _pumpApp(tester, controller);

    await tester.tap(find.text('Isi kredensial demo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masuk'));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.textContaining('Halo, Keikaicraft'), findsOneWidget);
  });

  testWidgets('login benar membuka dashboard, logout perlu konfirmasi', (
    tester,
  ) async {
    await _pumpApp(tester, _controller());
    await _loginDemo(tester);

    expect(find.textContaining('Halo, Keikaicraft'), findsOneWidget);
    expect(find.text('Dashboard'), findsOneWidget);

    // Batal: sesi tetap aktif.
    await _openAccountMenu(tester, 'Keluar');
    expect(find.text('Keluar dari akun?'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('Dashboard'), findsOneWidget);

    // Konfirmasi: kembali ke layar login dan sesi terhapus.
    await _openAccountMenu(tester, 'Keluar');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Keluar'));
    await tester.pumpAndSettle();
    expect(find.text('Masuk ke akun'), findsOneWidget);

    final MockAuthRepository fresh = MockAuthRepository(
      storage: AuthLocalStorage(),
      networkDelay: Duration.zero,
    );
    expect(await fresh.currentUser(), isNull);
  });

  testWidgets('sesi tersimpan langsung membuka dashboard saat aplikasi dibuka', (
    tester,
  ) async {
    final AuthController first = _controller();
    await first.restoreSession();
    await first.login(username: 'keikaicraft', password: 'keika123');

    // Aplikasi "dibuka ulang" dengan controller baru.
    await _pumpApp(tester, _controller());

    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.textContaining('Halo, Keikaicraft'), findsOneWidget);
  });

  testWidgets('ganti password menolak password lama salah', (tester) async {
    await _pumpApp(tester, _controller());
    await _loginDemo(tester);

    await _openAccountMenu(tester, 'Ganti password');

    await tester.enterText(_field('Password lama'), 'salah1234');
    await tester.enterText(_field('Password baru'), 'baru1234');
    await tester.enterText(_field('Konfirmasi password baru'), 'baru1234');
    await tester.tap(find.text('Simpan password baru'));
    await tester.pumpAndSettle();

    expect(find.text('Password lama tidak sesuai.'), findsOneWidget);
  });

  testWidgets('ganti password berhasil lalu kembali ke dashboard', (
    tester,
  ) async {
    await _pumpApp(tester, _controller());
    await _loginDemo(tester);

    await _openAccountMenu(tester, 'Ganti password');

    await tester.enterText(_field('Password lama'), 'keika123');
    await tester.enterText(_field('Password baru'), 'baru1234');
    await tester.enterText(_field('Konfirmasi password baru'), 'baru1234');
    await tester.tap(find.text('Simpan password baru'));
    await tester.pumpAndSettle();

    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Password berhasil diubah.'), findsOneWidget);
  });
}
