import 'package:material_ui/material_ui.dart';

import '../application/inventory_controller.dart';

/// Penyedia [InventoryController] berbasis `InheritedNotifier`.
///
/// Dipasang di shell aplikasi agar state filter & data Monitoring bertahan
/// saat pengguna berpindah ke Beranda lalu kembali.
class InventoryScope extends InheritedNotifier<InventoryController> {
  const InventoryScope({
    super.key,
    required InventoryController controller,
    required super.child,
  }) : super(notifier: controller);

  /// Ambil controller dan berlangganan perubahan (panggil di `build`).
  static InventoryController watch(BuildContext context) {
    final InventoryScope? scope = context
        .dependOnInheritedWidgetOfExactType<InventoryScope>();
    assert(scope != null, 'InventoryScope tidak ditemukan di widget tree.');
    return scope!.notifier!;
  }

  /// Ambil controller tanpa berlangganan (dipanggil dari callback/event).
  static InventoryController read(BuildContext context) {
    final InventoryScope? scope = context
        .getInheritedWidgetOfExactType<InventoryScope>();
    assert(scope != null, 'InventoryScope tidak ditemukan di widget tree.');
    return scope!.notifier!;
  }

  /// Versi [read] yang mengembalikan `null` bila scope tidak terpasang.
  static InventoryController? maybeRead(BuildContext context) => context
      .getInheritedWidgetOfExactType<InventoryScope>()
      ?.notifier;

  /// Versi [watch] yang mengembalikan `null` bila scope tidak terpasang
  /// (mis. pada pengujian satu halaman).
  static InventoryController? maybeWatch(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<InventoryScope>()
      ?.notifier;
}
