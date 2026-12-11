import '../domain/dashboard_data.dart';
import 'dashboard_dummy_data.dart';

/// Sumber data Dashboard.
///
/// Dipisah dari UI agar mudah diganti sumber data nyata di masa depan tanpa
/// mengubah halaman. Saat ini hanya simulasi lokal.
abstract interface class DashboardRepository {
  Future<DashboardData> loadDashboard();
}

/// Implementasi simulasi lokal dengan data dummy.
class LocalDashboardRepository implements DashboardRepository {
  LocalDashboardRepository({this.delay = const Duration(milliseconds: 320)});

  /// Jeda singkat agar indikator memuat terlihat wajar.
  final Duration delay;

  @override
  Future<DashboardData> loadDashboard() async {
    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
    return DashboardDummyData.build();
  }
}
