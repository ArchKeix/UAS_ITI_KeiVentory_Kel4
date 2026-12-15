import 'package:flutter/foundation.dart';

import '../data/stock_entry_repository.dart';
import '../domain/stock_entry_record.dart';

class StockEntryController extends ChangeNotifier {
  StockEntryController({required StockEntryRepository repository})
    : _repository = repository; // ignore: prefer_initializing_formals
  final StockEntryRepository _repository;
  List<StockEntryItem> items = [];
  List<StockEntryRecord> _history = [];
  bool isLoading = true;
  String? error;
  bool saving = false;
  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  StockEntryRecord? get lastRecord => _history.isEmpty ? null : _history.first;
  List<StockEntryRecord> get history => List.unmodifiable(_history);

  Future<void> load() async {
    isLoading = true;
    error = null;
    _notify();
    try {
      items = await _repository.loadItems();
      _history = await _repository.loadHistory({
        for (final item in items) item.id: item,
      });
    } on Object catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
    }
    isLoading = false;
    _notify();
  }

  Future<bool> record({
    required String itemId,
    required StockEntryAction action,
    required double quantity,
    required String reason,
    required DateTime date,
    int? salePrice,
    String? saleChannel,
  }) async {
    if (saving) return false;
    final index = items.indexWhere((item) => item.id == itemId);
    if (index < 0 ||
        !quantity.isFinite ||
        quantity < 0 ||
        (quantity == 0 && action != StockEntryAction.stockOpname) ||
        reason.trim().isEmpty) {
      return false;
    }
    final item = items[index];
    final int? effectiveSalePrice = salePrice ?? item.price;
    if ((action == StockEntryAction.bahanMasuk ||
            action == StockEntryAction.bahanKeluar) &&
        item.type != 'Bahan Baku') {
      return false;
    }
    if (action == StockEntryAction.penjualan && item.type != 'Produk') {
      return false;
    }
    if (item.type == 'Produk' && quantity != quantity.truncateToDouble()) {
      error = 'Jumlah produk harus berupa bilangan bulat.';
      _notify();
      return false;
    }
    if (action == StockEntryAction.penjualan &&
        (effectiveSalePrice == null || effectiveSalePrice < 0)) {
      error = 'Harga produk belum diatur di Data Master.';
      _notify();
      return false;
    }
    saving = true;
    error = null;
    _notify();
    try {
      final saved = await _repository.record(
        item: item,
        action: action,
        quantity: quantity,
        reason: reason,
        date: date,
        salePrice: effectiveSalePrice,
        saleChannel: saleChannel ?? 'Tidak dicatat',
      );
      items[index] = item.copyWith(stock: saved.stockAfter);
      _history.insert(0, saved);
      error = null;
      _notify();
      return true;
    } on Object catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
      _notify();
      return false;
    } finally {
      saving = false;
      _notify();
    }
  }

  Future<bool> delete(String id) async {
    if (saving) return false;
    saving = true;
    error = null;
    _notify();
    try {
      await _repository.deleteMovement(id);
      await load();
      return true;
    } on Object catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
      _notify();
      return false;
    } finally {
      saving = false;
      _notify();
    }
  }

  /// Menyimpan perubahan satu catatan. Catatan lama hanya diganti bila server
  /// berhasil menyimpan versi barunya (satu transaksi), jadi tidak ada data
  /// yang hilang saat penyimpanan gagal.
  Future<bool> update({
    required String id,
    required String itemId,
    required StockEntryAction action,
    required double quantity,
    required String reason,
    required DateTime date,
    int? salePrice,
    String? saleChannel,
  }) async {
    if (saving) return false;
    final item = items.where((item) => item.id == itemId).firstOrNull;
    if (item == null ||
        !quantity.isFinite ||
        quantity < 0 ||
        (quantity == 0 && action != StockEntryAction.stockOpname) ||
        reason.trim().isEmpty) {
      return false;
    }
    if (item.type == 'Produk' && quantity != quantity.truncateToDouble()) {
      error = 'Jumlah produk harus berupa bilangan bulat.';
      _notify();
      return false;
    }
    saving = true;
    error = null;
    _notify();
    try {
      await _repository.updateMovement(
        id: id,
        item: item,
        action: action,
        quantity: quantity,
        reason: reason,
        date: date,
        salePrice: action == StockEntryAction.penjualan
            ? (salePrice ?? item.price)
            : null,
        saleChannel: saleChannel ?? 'Tidak dicatat',
      );
      await load();
      return true;
    } on Object catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
      _notify();
      return false;
    } finally {
      saving = false;
      _notify();
    }
  }

  Future<bool> repeatLast({
    required String reason,
    required DateTime date,
  }) async {
    final prev = lastRecord;
    final item = prev == null
        ? null
        : items
              .where((i) => i.id == prev.itemId && i.type == prev.itemType)
              .firstOrNull;
    if (prev == null || item == null) return false;
    return record(
      itemId: item.id,
      action: prev.action,
      quantity: prev.quantity,
      reason: reason,
      date: date,
      salePrice: prev.salePrice,
      saleChannel: prev.saleChannel,
    );
  }
}
