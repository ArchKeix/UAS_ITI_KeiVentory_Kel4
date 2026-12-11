import '../domain/inventory_snapshot.dart';
import '../../dashboard/data/dashboard_dummy_data.dart';

/// Sumber data inventaris.
///
/// Dipisah dari UI agar mudah diganti sumber data nyata di masa depan. Saat
/// ini hanya simulasi lokal (tanpa backend/database).
abstract interface class InventoryRepository {
  Future<InventorySnapshot> load();
}

/// Implementasi simulasi lokal memakai data dummy yang sama dengan Beranda.
class LocalInventoryRepository implements InventoryRepository {
  LocalInventoryRepository({
    this.delay = const Duration(milliseconds: 280),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Jeda singkat agar indikator memuat terlihat wajar.
  final Duration delay;

  final DateTime Function() _clock;

  @override
  Future<InventorySnapshot> load() async {
    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
    return DashboardDummyData.buildInventory(now: _clock());
  }
}
