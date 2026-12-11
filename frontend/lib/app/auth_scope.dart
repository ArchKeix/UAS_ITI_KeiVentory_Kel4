import 'package:material_ui/material_ui.dart';

import '../features/auth/application/auth_controller.dart';

/// Penyedia `AuthController` berbasis `InheritedNotifier`.
///
/// Bergantung hanya pada `flutter/widgets`, sehingga daftar dependensi tetap
/// ringan untuk skala aplikasi ini.
class AuthScope extends InheritedNotifier<AuthController> {
  const AuthScope({
    super.key,
    required AuthController controller,
    required super.child,
  }) : super(notifier: controller);

  /// Ambil controller dan berlangganan perubahan (panggil di `build`).
  static AuthController watch(BuildContext context) {
    final AuthScope? scope = context
        .dependOnInheritedWidgetOfExactType<AuthScope>();
    assert(scope != null, 'AuthScope tidak ditemukan di widget tree.');
    return scope!.notifier!;
  }

  /// Versi opsional untuk widget yang juga dapat dipakai secara terisolasi,
  /// misalnya saat preview atau pengujian layout. Alur aplikasi utama tetap
  /// memakai [watch] sehingga provider autentikasi tetap wajib di sana.
  static AuthController? maybeWatch(BuildContext context) {
    final AuthScope? scope = context
        .dependOnInheritedWidgetOfExactType<AuthScope>();
    return scope?.notifier;
  }

  /// Ambil controller tanpa berlangganan (dipanggil dari callback/event).
  static AuthController read(BuildContext context) {
    final AuthScope? scope = context
        .getInheritedWidgetOfExactType<AuthScope>();
    assert(scope != null, 'AuthScope tidak ditemukan di widget tree.');
    return scope!.notifier!;
  }
}
