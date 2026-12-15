import 'package:material_ui/material_ui.dart';

import '../features/auth/application/auth_controller.dart';
import '../features/auth/presentation/pages/login_page.dart';
import 'auth_scope.dart';
import 'home_shell.dart';
import 'widgets/session_error_page.dart';
import 'widgets/splash_page.dart';

/// Memilih layar berdasarkan status sesi.
///
/// - `initial` (masih memulihkan) → Splash
/// - galat restore → pesan galat
/// - tanpa sesi → Login
/// - sesi aktif → [HomeShell] (Beranda + Monitoring)
class AuthGate extends StatelessWidget {
  const AuthGate({
    super.key,
    this.initialDestination = HomeDestination.beranda,
  });

  /// Halaman yang dibuka setelah sesi aktif (dari URL saat aplikasi dimulai).
  final HomeDestination initialDestination;

  @override
  Widget build(BuildContext context) {
    final AuthController auth = AuthScope.watch(context);

    if (auth.fatalError != null) {
      return SessionErrorPage(
        message: auth.fatalError!,
        onRetry: auth.restoreSession,
      );
    }

    return switch (auth.status) {
      AuthStatus.initial => const SplashPage(),
      AuthStatus.unauthenticated => const LoginPage(),
      AuthStatus.authenticated => HomeShell(
        initialDestination: initialDestination,
      ),
    };
  }
}
