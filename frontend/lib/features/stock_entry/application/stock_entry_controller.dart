import 'package:flutter/foundation.dart';

import '../../inventory/domain/inventory_snapshot.dart';
import '../../inventory/domain/inventory_stock.dart';
import '../domain/stock_entry_record.dart';

class StockEntryController extends ChangeNotifier {
  StockEntryController(InventorySnapshot snapshot)
    : items = [
        for (final product in snapshot.products)
          StockEntryItem(
            id: product.id,
            name: product.name,
            type: 'Produk',
            unit: 'pcs',
            stock: product.stock.toDouble(),
          ),
        for (final material in snapshot.materials)
          StockEntryItem(
            id: material.id,
            name: material.name,
            type: 'Bahan Baku',
            unit: material.unit.label,
            stock: material.stock,
          ),
      ];

  final List<StockEntryItem> items;
  final List<StockEntryRecord> _history = [];
  int _nextId = 1;
  StockEntryRecord? _last;

  List<StockEntryRecord> get history => List.unmodifiable(_history);
  StockEntryRecord? get lastRecord => _last;

  bool record({
    required String itemId,
    required StockEntryAction action,
    required double quantity,
    required String reason,
    required DateTime date,
  }) {
    final int index = items.indexWhere((item) => item.id == itemId);
    if (index < 0 || quantity <= 0 || reason.trim().isEmpty) {
      return false;
    }
    final StockEntryItem item = items[index];
    if ((action == StockEntryAction.bahanMasuk ||
            action == StockEntryAction.bahanKeluar) &&
        item.type != 'Bahan Baku') {
      return false;
    }
    if (action == StockEntryAction.penjualan && item.type != 'Produk') {
      return false;
    }

    final double nextStock = switch (action) {
      StockEntryAction.bahanMasuk => item.stock + quantity,
      StockEntryAction.bahanKeluar ||
      StockEntryAction.penjualan => item.stock - quantity,
      StockEntryAction.stockOpname => quantity,
    };
    if (nextStock < 0) {
      return false;
    }
    items[index] = item.copyWith(stock: nextStock);
    final StockEntryRecord entry = StockEntryRecord(
      id: 'TRX-${(_nextId++).toString().padLeft(4, '0')}',
      action: action,
      item: item.name,
      itemType: item.type,
      quantity: quantity,
      stockBefore: item.stock,
      stockAfter: nextStock,
      unit: item.unit,
      reason: reason.trim(),
      date: date,
    );
    _history.insert(0, entry);
    _last = entry;
    notifyListeners();
    return true;
  }

  bool repeatLast({required String reason, required DateTime date}) {
    final StockEntryRecord? previous = _last;
    if (previous == null) return false;
    final StockEntryItem? item = items
        .where((value) => value.name == previous.item)
        .firstOrNull;
    if (item == null) return false;
    return record(
      itemId: item.id,
      action: previous.action,
      quantity: previous.quantity,
      reason: reason,
      date: date,
    );
  }

  List<StockMovement> get stockMovements => [
    for (final record in _history)
      StockMovement(
        id: record.id,
        date: record.date,
        type: switch (record.action) {
          StockEntryAction.bahanMasuk => StockMovementType.masuk,
          StockEntryAction.bahanKeluar ||
          StockEntryAction.penjualan => StockMovementType.keluar,
          StockEntryAction.stockOpname => StockMovementType.penyesuaian,
        },
        item: record.item,
        itemType: record.itemType == 'Produk'
            ? StockItemType.produk
            : StockItemType.bahan,
        change: switch (record.action) {
          StockEntryAction.bahanMasuk => record.quantity,
          StockEntryAction.stockOpname =>
            record.stockAfter - record.stockBefore,
          _ => -record.quantity,
        },
        resultingStock: record.stockAfter,
        unit: record.unit,
        note: record.reason,
      ),
  ];
}
