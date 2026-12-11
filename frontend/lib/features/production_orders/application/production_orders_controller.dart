import 'package:flutter/foundation.dart';

import '../../dashboard/data/dashboard_dummy_data.dart';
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
  ProductionOrdersController()
    : _products = DashboardDummyData.buildInventory().products,
      _materials = DashboardDummyData.buildInventory().materials,
      batches = DashboardDummyData.buildInventory().production
          .map(
            (b) => ManagedBatch(
              id: b.id,
              productName: b.productName,
              target: b.target,
              completed: b.completed,
              status: b.status,
              startedAt: b.startedAt,
            ),
          )
          .toList(),
      orders = DashboardDummyData.buildInventory().orders
          .map(
            (o) => ManagedOrder(
              id: o.id,
              customerName: o.customerName,
              description: o.description,
              quantity: o.quantity,
              deadline: o.deadline,
              status: o.status,
              price: 0,
            ),
          )
          .toList();

  final List<DashboardProduct> _products;
  final List<DashboardMaterial> _materials;
  final List<ManagedBatch> batches;
  final List<ManagedOrder> orders;
  final Map<String, int> _productStock = {};
  final Map<String, double> _materialStock = {};
  final Map<String, Map<String, double>> _recipes = {
    'Gelang Manik Daun': {'Manik-manik Kaca': 2, 'Benang Nilon': 1},
    'Anting Resin Bunga': {'Resin Epoksi': 12},
  };
  int _nextBatch = 15;
  int _nextOrder = 105;

  List<DashboardProduct> get products => _products;
  List<DashboardMaterial> get materials => _materials;
  int productStock(String name) =>
      _productStock[name] ??
      _products.where((p) => p.name == name).firstOrNull?.stock ??
      0;
  double materialStock(String name) =>
      _materialStock[name] ??
      _materials.where((m) => m.name == name).firstOrNull?.stock ??
      0;
  Map<String, double> recipeFor(String product) =>
      Map.unmodifiable(_recipes[product] ?? const {});
  bool hasEnoughMaterials(String product, int target) =>
      recipeFor(product).entries
          .every((entry) => materialStock(entry.key) >= entry.value * target);

  bool createBatch({
    required String product,
    required int target,
    required DateTime start,
    required String orderId,
  }) {
    if (target <= 0) {
      return false;
    }
    batches.insert(
      0,
      ManagedBatch(
        id: 'PROD-${_nextBatch++}',
        productName: product,
        target: target,
        completed: 0,
        status: ProductionStatus.direncanakan,
        startedAt: start,
      ),
    );
    if (orderId.isNotEmpty) {
      final int orderIndex = orders.indexWhere((order) => order.id == orderId);
      if (orderIndex >= 0) {
        final ManagedOrder order = orders[orderIndex];
        orders[orderIndex] = ManagedOrder(
          id: order.id,
          customerName: order.customerName,
          description: order.description,
          quantity: order.quantity,
          deadline: order.deadline,
          status: order.status,
          price: order.price,
          batchId: batches.first.id,
        );
      }
    }
    notifyListeners();
    return true;
  }

  bool createOrder({
    required String customer,
    required String description,
    required int quantity,
    required int price,
    required DateTime deadline,
  }) {
    if (customer.trim().isEmpty ||
        description.trim().isEmpty ||
        quantity <= 0 ||
        price < 0) {
      return false;
    }
    orders.insert(
      0,
      ManagedOrder(
        id: 'ORD-${_nextOrder++}',
        customerName: customer.trim(),
        description: description.trim(),
        quantity: quantity,
        deadline: deadline,
        status: OrderStatus.baru,
        price: price,
      ),
    );
    notifyListeners();
    return true;
  }

  bool updateBatchStatus(
    String id,
    ProductionStatus status, {
    Map<String, double>? manualUsage,
  }) {
    final int index = batches.indexWhere((batch) => batch.id == id);
    if (index < 0) {
      return false;
    }
    final ManagedBatch batch = batches[index];
    if (status == ProductionStatus.selesai) {
      final Map<String, double> usage =
          manualUsage ??
          {
            for (final entry in recipeFor(batch.productName).entries)
              entry.key: entry.value * batch.target,
          };
      if (usage.entries.any(
        (entry) => materialStock(entry.key) < entry.value,
      )) {
        return false;
      }
      for (final entry in usage.entries) {
        _materialStock[entry.key] = materialStock(entry.key) - entry.value;
      }
      _productStock[batch.productName] =
          productStock(batch.productName) + batch.target;
    }
    batches[index] = ManagedBatch(
      id: batch.id,
      productName: batch.productName,
      target: batch.target,
      completed: status == ProductionStatus.selesai
          ? batch.target
          : batch.completed,
      status: status,
      startedAt: batch.startedAt,
      orderId: batch.orderId,
    );
    for (int i = 0; i < orders.length; i++) {
      if (orders[i].batchId == id && status == ProductionStatus.selesai) {
        final ManagedOrder order = orders[i];
        orders[i] = ManagedOrder(
          id: order.id,
          customerName: order.customerName,
          description: order.description,
          quantity: order.quantity,
          deadline: order.deadline,
          status: OrderStatus.siap,
          price: order.price,
          batchId: order.batchId,
        );
      }
    }
    notifyListeners();
    return true;
  }

  void updateOrderStatus(String id, OrderStatus status) {
    final int index = orders.indexWhere((order) => order.id == id);
    if (index >= 0) {
      final ManagedOrder order = orders[index];
      orders[index] = ManagedOrder(
        id: order.id,
        customerName: order.customerName,
        description: order.description,
        quantity: order.quantity,
        deadline: order.deadline,
        status: status,
        price: order.price,
        batchId: order.batchId,
      );
    }
    notifyListeners();
  }
}
