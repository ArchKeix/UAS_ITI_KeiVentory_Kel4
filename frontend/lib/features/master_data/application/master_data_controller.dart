import 'package:flutter/foundation.dart';

import '../data/master_data_repository.dart';
import '../domain/master_models.dart';

class MasterDataController extends ChangeNotifier {
  MasterDataController({ApiMasterDataRepository? repository})
    : _repository =
          repository ??
          ApiMasterDataRepository(
            baseUrl: const String.fromEnvironment('API_BASE_URL'),
          ) {
    load();
  }
  final ApiMasterDataRepository _repository;
  final List<MasterProduct> products = [];
  final List<MasterMaterial> materials = [];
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

  /// Kode bisnis yang mudah dibaca pengguna. Nomor tidak memakai jumlah item
  /// karena data bisa dihapus dan kode lama tidak boleh terpakai ulang.
  String _nextCode(String prefix, Iterable<String> existingIds) {
    var next = 0;
    for (final id in existingIds) {
      final number = id.startsWith('$prefix-')
          ? int.tryParse(id.substring(prefix.length + 1))
          : null;
      if (number != null && number > next) next = number;
    }
    return '$prefix-${(next + 1).toString().padLeft(3, '0')}';
  }

  Future<void> load() async {
    loading = true;
    error = null;
    _notify();
    try {
      final snapshot = await _repository.load();
      products
        ..clear()
        ..addAll(snapshot.products);
      materials
        ..clear()
        ..addAll(snapshot.materials);
    } on Object catch (e) {
      error = e is MasterDataException
          ? e.message
          : 'Data master tidak dapat dimuat.';
    }
    loading = false;
    _notify();
  }

  Future<bool> _save(
    Future<void> Function() action,
    void Function() apply,
  ) async {
    if (saving || loading) return false;
    saving = true;
    error = null;
    _notify();
    try {
      await action();
      apply();
      return true;
    } on Object catch (e) {
      error = e is MasterDataException
          ? e.message
          : 'Data master gagal disimpan.';
      return false;
    } finally {
      saving = false;
      _notify();
    }
  }

  Future<bool> saveProduct({
    String? id,
    required String name,
    required String category,
    required int price,
    required int minimumStock,
    Map<String, double> recipe = const {},
  }) {
    final index = products.indexWhere((item) => item.id == id);
    final product = MasterProduct(
      id: id ?? _nextCode('PRD', products.map((item) => item.id)),
      name: name,
      category: category,
      price: price,
      minimumStock: minimumStock,
      recipe: Map.of(recipe),
    );
    return _save(() => _repository.saveProduct(product), () {
      if (index >= 0) {
        products[index] = product;
      } else {
        products.add(product);
      }
    });
  }

  Future<bool> deleteProduct(String id) {
    if (!products.any((item) => item.id == id)) return Future.value(false);
    return _save(
      () => _repository.deleteProduct(id),
      () => products.removeWhere((item) => item.id == id),
    );
  }

  Future<bool> saveMaterial({
    String? id,
    required String name,
    required String unit,
    required double openingStock,
    required double minimumStock,
    required int lastPurchasePrice,
  }) {
    final index = materials.indexWhere((item) => item.id == id);
    final material = MasterMaterial(
      id: id ?? _nextCode('BHN', materials.map((item) => item.id)),
      name: name,
      unit: unit,
      openingStock: index >= 0 ? materials[index].openingStock : openingStock,
      minimumStock: minimumStock,
      lastPurchasePrice: lastPurchasePrice,
    );
    return _save(() => _repository.saveMaterial(material), () {
      if (index >= 0) {
        materials[index] = material;
      } else {
        materials.add(material);
      }
    });
  }

  Future<bool> deleteMaterial(String id) {
    if (!materials.any((item) => item.id == id)) return Future.value(false);
    return _save(
      () => _repository.deleteMaterial(id),
      () => materials.removeWhere((item) => item.id == id),
    );
  }
}
