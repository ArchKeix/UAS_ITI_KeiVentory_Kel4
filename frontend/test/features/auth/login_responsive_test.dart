import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:keikaicraft_inventory/core/theme/app_theme.dart';
import 'package:keikaicraft_inventory/features/auth/data/auth_repository.dart';
import 'package:keikaicraft_inventory/features/auth/data/mock_auth_repository.dart';
import 'package:keikaicraft_inventory/features/auth/application/auth_controller.dart';
import 'package:keikaicraft_inventory/features/auth/data/auth_local_storage.dart';
import 'package:keikaicraft_inventory/features/auth/presentation/pages/login_page.dart';
import 'package:keikaicraft_inventory/app/auth_scope.dart';

void main() {
  testWidgets('login responsif pada lebar ponsel dan lebar desktop', (
    tester,
  ) async {
    final AuthController controller = AuthController(
      repository: MockAuthRepository(
        storage: AuthLocalStorage(),
        networkDelay: Duration.zero,
      ),
    );

    for (final Size size in const [Size(360, 740), Size(1440, 900)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        AuthScope(
          controller: controller,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const LoginPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke akun'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    addTearDown(tester.view.reset);
  });

  test('repo interface dapat digunakan sebagai tipe abstrak', () {
    final AuthRepository repo = MockAuthRepository(
      storage: AuthLocalStorage(),
      networkDelay: Duration.zero,
    );
    expect(repo, isA<AuthRepository>());
  });
}
