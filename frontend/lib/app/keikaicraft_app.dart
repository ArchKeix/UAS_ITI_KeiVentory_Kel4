import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/feedback.dart';
import '../features/auth/application/auth_controller.dart';
import 'auth_gate.dart';
import 'home_router.dart';
import 'auth_scope.dart';

/// Akar aplikasi Keikaicraft Inventory.
class KeikaicraftApp extends StatefulWidget {
  const KeikaicraftApp({
    super.key,
    required this.controller,
    this.initialDestination = HomeDestination.beranda,
    this.minimumSplash = const Duration(milliseconds: 600),
  });

  final AuthController controller;

  /// Halaman yang dibuka setelah login, dibaca dari URL saat aplikasi dimulai.
  final HomeDestination initialDestination;

  /// Durasi minimum splash agar tidak berkedip saat restore sesi cepat.
  final Duration minimumSplash;

  @override
  State<KeikaicraftApp> createState() => _KeikaicraftAppState();
}

class _KeikaicraftAppState extends State<KeikaicraftApp> {
  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await Future.wait<void>([
      widget.controller.restoreSession(),
      Future<void>.delayed(widget.minimumSplash),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return AuthScope(
      controller: widget.controller,
      child: MaterialApp(
        title: 'Keikaicraft Inventory',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        scrollBehavior: const _NoOverscrollBehavior(),
        home: _WelcomeOnLogin(
          child: AuthGate(initialDestination: widget.initialDestination),
        ),
      ),
    );
  }
}

/// Menampilkan sapaan sekali setelah login berhasil (lewat ScaffoldMessenger
/// milik [MaterialApp]).
class _WelcomeOnLogin extends StatefulWidget {
  const _WelcomeOnLogin({required this.child});

  final Widget child;

  @override
  State<_WelcomeOnLogin> createState() => _WelcomeOnLoginState();
}

class _WelcomeOnLoginState extends State<_WelcomeOnLogin> {
  bool _wasAuthenticated = false;

  @override
  Widget build(BuildContext context) {
    final AuthController auth = AuthScope.watch(context);

    if (auth.isAuthenticated && !_wasAuthenticated) {
      _wasAuthenticated = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !auth.isAuthenticated) return;
        final String name = auth.user?.displayName ?? '';
        context.showAppSnackBar(
          name.isEmpty ? 'Selamat datang!' : 'Selamat datang, $name!',
        );
      });
    } else if (!auth.isAuthenticated) {
      _wasAuthenticated = false;
    }

    return widget.child;
  }
}

/// Scroll behavior yang nyaman di web & Android.
class _NoOverscrollBehavior extends MaterialScrollBehavior {
  const _NoOverscrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
