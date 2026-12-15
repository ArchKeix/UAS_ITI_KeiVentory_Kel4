import '../../dashboard/data/dashboard_dummy_data.dart';
import '../../dashboard/domain/dashboard_data.dart';
import '../../../core/data/api_client.dart';
import '../../../core/data/api_config.dart';
import '../domain/inventory_snapshot.dart';
import '../domain/inventory_stock.dart';

/// Sumber data inventaris.
///
/// Implementasi dipilih di `HomeShell`: [ApiInventoryRepository] bila aplikasi
/// dijalankan dengan `API_BASE_URL`, atau [LocalInventoryRepository] untuk
/// simulasi lokal (dipakai pengujian).
abstract interface class InventoryRepository {
  Future<InventorySnapshot> load();
}

/// Repository default sesuai konfigurasi build.
InventoryRepository defaultInventoryRepository() {
  if (hasApiBaseUrl) {
    return ApiInventoryRepository(client: ApiClient(baseUrl: kApiBaseUrl));
  }
  return LocalInventoryRepository();
}

/// Sumber data nyata: membaca stok, riwayat mutasi, batch, dan pesanan dari
/// backend Rust (Turso). Dashboard dan Laporan memakai snapshot yang sama
/// sehingga angkanya konsisten dengan Monitoring.
class ApiInventoryRepository implements InventoryRepository {
  ApiInventoryRepository({required this.client});

  final ApiClient client;

  @override
  Future<InventorySnapshot> load() async {
    final Map<String, dynamic> master =
        await client.get('/api/master-data') as Map<String, dynamic>;
    final Map<String, dynamic> stocks =
        await client.get('/api/monitoring/stocks') as Map<String, dynamic>;
    final List<dynamic> movements =
        await client.get('/api/stock-movements') as List<dynamic>;
    final List<dynamic> batches =
        await client.get('/api/production/batches') as List<dynamic>;
    final List<dynamic> orders =
        await client.get('/api/production/orders') as List<dynamic>;

    final List<DashboardProduct> products = <DashboardProduct>[
      for (final dynamic raw
          in (stocks['products'] as List<dynamic>? ?? const <dynamic>[]))
        _product(raw as Map<String, dynamic>),
    ];
    final List<DashboardMaterial> materials = <DashboardMaterial>[
      for (final dynamic raw
          in (stocks['materials'] as List<dynamic>? ?? const <dynamic>[]))
        _material(raw as Map<String, dynamic>),
    ];

    // Bahan mentah yang belum punya mutasi/status tetap ditampilkan; nama
    // diambil dari Data Master sebagai cadangan.
    final Map<String, String> productNames = <String, String>{
      for (final dynamic raw
          in (master['products'] as List<dynamic>? ?? const <dynamic>[]))
        (raw as Map<String, dynamic>)['id'] as String: raw['name'] as String,
      for (final DashboardProduct p in products) p.id: p.name,
    };
    final Map<String, String> materialNames = <String, String>{
      for (final dynamic raw
          in (master['materials'] as List<dynamic>? ?? const <dynamic>[]))
        (raw as Map<String, dynamic>)['id'] as String: raw['name'] as String,
      for (final DashboardMaterial m in materials) m.id: m.name,
    };
    final Map<String, String> materialUnits = <String, String>{
      for (final dynamic raw
          in (master['materials'] as List<dynamic>? ?? const <dynamic>[]))
        (raw as Map<String, dynamic>)['id'] as String: raw['unit'] as String,
      for (final DashboardMaterial m in materials) m.id: m.unit.label,
    };

    final List<StockMovement> history = <StockMovement>[
      for (final dynamic raw in movements)
        _movement(
          raw as Map<String, dynamic>,
          productNames: productNames,
          materialNames: materialNames,
          materialUnits: materialUnits,
        ),
    ]..sort((a, b) => b.date.compareTo(a.date));

    return InventorySnapshot(
      products: products,
      materials: materials,
      production: <ProductionBatch>[
        for (final dynamic raw in batches) _batch(raw as Map<String, dynamic>),
      ],
      orders: <CustomOrder>[
        for (final dynamic raw in orders) _order(raw as Map<String, dynamic>),
      ],
      stockHistory: history,
      todaySales: const <SalesPoint>[],
      salesTrend: const <SalesPoint>[],
      updateTime: DateTime.now(),
    );
  }

  DashboardProduct _product(Map<String, dynamic> e) => DashboardProduct(
    id: e['id'] as String,
    name: e['name'] as String,
    category: (e['category'] as String?) ?? 'Lainnya',
    stock: _int(e['stok_saat_ini']),
    minStock: _int(e['stok_min']),
    price: _int(e['harga_jual']),
  );

  DashboardMaterial _material(Map<String, dynamic> e) => DashboardMaterial(
    id: e['id'] as String,
    name: e['name'] as String,
    unit: _unit(e['unit'] as String?),
    stock: _double(e['stok_saat_ini']),
    minStock: _double(e['stok_min']),
  );

  StockMovement _movement(
    Map<String, dynamic> e, {
    required Map<String, String> productNames,
    required Map<String, String> materialNames,
    required Map<String, String> materialUnits,
  }) {
    final String id = '${e['item_id']}';
    final bool isProduct =
        '${e['item_type']}'.toLowerCase() == 'product' ||
        '${e['item_type']}' == 'Produk';
    final double before = _double(e['stock_before']);
    final double after = _double(e['stock_after']);
    final double signed = after - before;
    final String? reason = (e['reason'] as String?)?.trim();
    return StockMovement(
      id: '${e['id']}',
      date: DateTime.tryParse('${e['occurred_at']}') ?? DateTime.now(),
      type: _movementType('${e['action']}'),
      item: isProduct ? productNames[id] ?? id : materialNames[id] ?? id,
      itemType: isProduct ? StockItemType.produk : StockItemType.bahan,
      change: signed == 0 ? _double(e['quantity']) : signed,
      resultingStock: after,
      unit: isProduct ? 'pcs' : materialUnits[id] ?? 'pcs',
      note: reason == null || reason.isEmpty ? null : reason,
    );
  }

  ProductionBatch _batch(Map<String, dynamic> e) {
    final int target = _int(e['target']);
    final ProductionStatus status = switch ('${e['status']}') {
      'planned' => ProductionStatus.direncanakan,
      'in_progress' => ProductionStatus.dikerjakan,
      'completed' => ProductionStatus.selesai,
      _ => ProductionStatus.dibatalkan,
    };
    return ProductionBatch(
      id: '${e['id']}',
      productName: '${e['product_name']}',
      target: target,
      completed: status == ProductionStatus.selesai ? target : 0,
      status: status,
      startedAt: DateTime.tryParse('${e['started_at']}') ?? DateTime.now(),
    );
  }

  CustomOrder _order(Map<String, dynamic> e) => CustomOrder(
    id: '${e['id']}',
    customerName: '${e['customer']}',
    description: '${e['description']}',
    quantity: _int(e['quantity']),
    deadline: DateTime.tryParse('${e['deadline']}') ?? DateTime.now(),
    status: switch ('${e['status']}') {
      'in_progress' => OrderStatus.diproses,
      'ready' => OrderStatus.siap,
      'completed' => OrderStatus.selesai,
      // Backend belum punya status batal terpisah di domain UI.
      'cancelled' => OrderStatus.selesai,
      _ => OrderStatus.baru,
    },
  );

  static StockMovementType _movementType(String action) => switch (action) {
    'bahanMasuk' || 'in' => StockMovementType.masuk,
    'bahanKeluar' || 'out' => StockMovementType.keluar,
    'penjualan' || 'sale' => StockMovementType.penjualan,
    _ => StockMovementType.penyesuaian,
  };

  static MaterialUnit _unit(String? value) {
    final String needle = (value ?? '').trim().toLowerCase();
    for (final MaterialUnit unit in MaterialUnit.values) {
      if (unit.label.toLowerCase() == needle ||
          unit.shortLabel.toLowerCase() == needle) {
        return unit;
      }
    }
    return MaterialUnit.pcs;
  }

  static int _int(Object? value) => value is num ? value.toInt() : 0;

  static double _double(Object? value) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
}

/// Implementasi simulasi lokal memakai data dummy.
class LocalInventoryRepository implements InventoryRepository {
  LocalInventoryRepository({
    this.delay = const Duration(milliseconds: 280),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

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
