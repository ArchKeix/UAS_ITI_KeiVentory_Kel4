import '../../../core/data/api_client.dart';
import '../../../core/data/api_config.dart';
import '../../inventory/data/inventory_repository.dart';
import '../domain/dashboard_data.dart';
import 'dashboard_dummy_data.dart';

/// Sumber data Dashboard.
///
/// Dipisah dari UI agar sumber data nyata bisa dipakai tanpa mengubah halaman.
abstract interface class DashboardRepository {
  Future<DashboardData> loadDashboard();
}

/// Repository default sesuai konfigurasi build.
DashboardRepository defaultDashboardRepository() {
  if (hasApiBaseUrl) {
    return ApiDashboardRepository(client: ApiClient(baseUrl: kApiBaseUrl));
  }
  return LocalDashboardRepository();
}

/// Sumber data nyata: ringkasan dihitung dari backend.
///
/// Daftar produk/bahan/produksi/pesanan memakai snapshot inventaris yang sama
/// dengan halaman Monitoring; penjualan hari ini dan tren diambil dari
/// endpoint dashboard.
class ApiDashboardRepository implements DashboardRepository {
  ApiDashboardRepository({required ApiClient client, ApiClient? inventory})
    : _client = client,
      _inventory = inventory ?? client;

  final ApiClient _client;
  final ApiClient _inventory;

  @override
  Future<DashboardData> loadDashboard() async {
    final snapshot = await ApiInventoryRepository(client: _inventory).load();
    final Map<String, dynamic> summary =
        await _client.get('/api/dashboard/summary') as Map<String, dynamic>;
    final List<dynamic> trend = await _client.get(
      '/api/dashboard/sales-trend?days=30',
    ) as List<dynamic>;

    final DateTime now = DateTime.now();
    final int todayUnits = _int(summary['penjualan_hari_ini_pcs']);
    final int todayRevenue = _int(summary['penjualan_hari_ini_rupiah']);

    return DashboardData(
      products: snapshot.products,
      materials: snapshot.materials,
      todaySales: <SalesPoint>[
        if (todayUnits > 0 || todayRevenue > 0)
          SalesPoint(date: now, units: todayUnits, revenue: todayRevenue),
      ],
      runningProduction: snapshot.production,
      customOrders: snapshot.orders,
      salesTrend: <SalesPoint>[
        for (final dynamic raw in trend) _point(raw as Map<String, dynamic>),
      ],
      serverTime: now,
    );
  }

  SalesPoint _point(Map<String, dynamic> e) => SalesPoint(
    date: DateTime.tryParse('${e['tanggal']}') ?? DateTime.now(),
    units: _int(e['total_pcs']),
    revenue: _int(e['total_rupiah']),
  );

  static int _int(Object? value) => value is num ? value.toInt() : 0;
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
