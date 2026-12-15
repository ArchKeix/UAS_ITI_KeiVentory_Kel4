import 'package:flutter/foundation.dart';

import '../../master_data/data/master_data_repository.dart';
import '../../stock_entry/data/stock_entry_repository.dart';
import '../data/production_repository.dart';
import '../../inventory/domain/inventory_stock.dart';

@immutable
class ManagedBatch {
  const ManagedBatch({
    required this.id,
    required this.productName,
    required this.target,
    required this.completed,
    required this.status,
    required this.startedAt,
    this.orderId,
  });
  final String id;
  final String productName;
  final int target;
  final int completed;
  final ProductionStatus status;
  final DateTime startedAt;
  final String? orderId;
}

@immutable
class ManagedOrder {
  const ManagedOrder({
    required this.id,
    required this.customerName,
    required this.description,
    required this.quantity,
    required this.deadline,
    required this.status,
    required this.price,
    this.batchId,
  });
  final String id;
  final String customerName;
  final String description;
  final int quantity;
  final DateTime deadline;
  final OrderStatus status;
  final int price;
  final String? batchId;
}

class ProductionOrdersController extends ChangeNotifier {
  ProductionOrdersController({
    ProductionRepository? repository,
    ApiMasterDataRepository? masterRepository,
    StockEntryRepository? stockRepository,
  }) : _repository =
           repository ??
           ProductionRepository(
             baseUrl: const String.fromEnvironment('API_BASE_URL'),
           ),
       _master =
           masterRepository ??
           ApiMasterDataRepository(
             baseUrl: const String.fromEnvironment('API_BASE_URL'),
           ),
       _stock =
           stockRepository ??
           StockEntryRepository(
             baseUrl: const String.fromEnvironment('API_BASE_URL'),
           ) {
    load();
  }
  final ProductionRepository _repository;
  final ApiMasterDataRepository _master;
  final StockEntryRepository _stock;
  List<DashboardProduct> products = [];
  List<DashboardMaterial> materials = [];
  List<ManagedBatch> batches = [];
  List<ManagedOrder> orders = [];
  final Map<String, Map<String, double>> _recipes = {};
  bool loading = true;
  bool saving = false;
  String? error;
  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    loading = true;
    error = null;
    _notify();
    try {
      final master = await _master.load();
      final items = await _stock.loadItems();
      final byId = {for (final item in items) item.id: item};
      products = [
        for (final p in master.products)
          DashboardProduct(
            id: p.id,
            name: p.name,
            category: p.category,
            stock: (byId[p.id]?.stock ?? 0).toInt(),
            minStock: p.minimumStock,
            price: p.price,
          ),
      ];
      materials = [
        for (final m in master.materials)
          DashboardMaterial(
            id: m.id,
            name: m.name,
            unit: MaterialUnit.values.firstWhere(
              (u) => u.name == m.unit,
              orElse: () => MaterialUnit.pcs,
            ),
            stock: byId[m.id]?.stock ?? m.openingStock,
            minStock: m.minimumStock,
          ),
      ];
      _recipes.clear();
      for (final p in master.products) {
        _recipes[p.name] = {
          for (final e in p.recipe.entries)
            if (byId[e.key] != null) byId[e.key]!.name: e.value,
        };
      }
      final bs = await _repository.request('/api/production/batches') as List;
      final os = await _repository.request('/api/production/orders') as List;
      batches = [
        for (final b in bs)
          ManagedBatch(
            id: b['id'],
            productName: b['product_name'],
            target: b['target'],
            completed: b['status'] == 'completed' ? b['target'] : 0,
            status: _batchStatus(b['status']),
            startedAt: DateTime.parse(b['started_at']).toLocal(),
            orderId: b['order_id'],
          ),
      ];
      orders = [
        for (final o in os)
          ManagedOrder(
            id: o['id'],
            customerName: o['customer'],
            description: o['description'],
            quantity: o['quantity'],
            price: o['price'],
            deadline: DateTime.parse(o['deadline']).toLocal(),
            status: _orderStatus(o['status']),
            batchId: o['batch_id'],
          ),
      ];
    } on Object catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
    }
    loading = false;
    _notify();
  }

  ProductionStatus _batchStatus(String s) => switch (s) {
    'planned' => ProductionStatus.direncanakan,
    'in_progress' => ProductionStatus.dikerjakan,
    'completed' => ProductionStatus.selesai,
    'cancelled' => ProductionStatus.dibatalkan,
    _ => throw FormatException('Status batch tidak dikenal: $s'),
  };
  OrderStatus _orderStatus(String s) => switch (s) {
    'new' => OrderStatus.baru,
    'in_progress' => OrderStatus.diproses,
    'ready' => OrderStatus.siap,
    'completed' => OrderStatus.selesai,
    'cancelled' => OrderStatus.selesai,
    _ => throw FormatException('Status pesanan tidak dikenal: $s'),
  };
  int productStock(String name) =>
      products.where((p) => p.name == name).firstOrNull?.stock ?? 0;
  double materialStock(String name) =>
      materials.where((m) => m.name == name).firstOrNull?.stock ?? 0;
  Map<String, double> recipeFor(String product) =>
      Map.unmodifiable(_recipes[product] ?? const {});
  bool hasEnoughMaterials(String product, int target) =>
      recipeFor(product).isNotEmpty &&
      recipeFor(product).entries
          .every((e) => materialStock(e.key) >= e.value * target);
  Future<bool> _save(String path, Object body) async {
    if (saving) return false;
    saving = true;
    error = null;
    _notify();
    try {
      await _repository.request(path, body: body);
      await load();
      return error == null;
    } on Object catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      saving = false;
      _notify();
    }
  }

  Future<bool> createBatch({
    required String product,
    required int target,
    required DateTime start,
    required String orderId,
  }) async {
    final p = products.where((p) => p.name == product).firstOrNull;
    if (p == null || target <= 0) return false;
    return _save('/api/production/batches', {
      'product_id': p.id,
      'target': target,
      'started_at': start.toUtc().toIso8601String(),
      'order_id': orderId.isEmpty ? null : orderId,
    });
  }

  Future<bool> createOrder({
    required String customer,
    required String description,
    required int quantity,
    required int price,
    required DateTime deadline,
  }) => _save('/api/production/orders', {
    'customer': customer,
    'description': description,
    'quantity': quantity,
    'price': price,
    'deadline': deadline.toUtc().toIso8601String(),
  });
  Future<bool> updateBatchStatus(
    String id,
    ProductionStatus status, {
    Map<String, double>? manualUsage,
  }) => _save('/api/production/batches/$id/status', {
    'status': switch (status) {
      ProductionStatus.direncanakan => 'planned',
      ProductionStatus.dikerjakan => 'in_progress',
      ProductionStatus.selesai => 'completed',
      ProductionStatus.dibatalkan => 'cancelled',
    },
  });
  Future<bool> updateOrderStatus(String id, OrderStatus status) =>
      _save('/api/production/orders/$id/status', {
        'status': switch (status) {
          OrderStatus.baru => 'new',
          OrderStatus.diproses => 'in_progress',
          OrderStatus.siap => 'ready',
          OrderStatus.selesai => 'completed',
        },
      });
}
