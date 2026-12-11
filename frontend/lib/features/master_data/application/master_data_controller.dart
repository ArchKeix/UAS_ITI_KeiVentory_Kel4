import 'package:flutter/foundation.dart';

import '../domain/master_models.dart';

class MasterDataController extends ChangeNotifier {
  MasterDataController()
    : products = [
        const MasterProduct(
          id: 'PRD-01',
          name: 'Gelang Manik Daun',
          category: 'Gelang',
          price: 25000,
          minimumStock: 15,
          recipe: {'BHN-01': 2},
        ),
        const MasterProduct(
          id: 'PRD-02',
          name: 'Kalung Kayu Ukir',
          category: 'Kalung',
          price: 45000,
          minimumStock: 10,
        ),
        const MasterProduct(
          id: 'PRD-03',
          name: 'Anting Resin Bunga',
          category: 'Lainnya',
          price: 18000,
          minimumStock: 12,
        ),
      ],
      materials = [
        const MasterMaterial(
          id: 'BHN-01',
          name: 'Manik-manik Kaca',
          unit: 'pak',
          openingStock: 2,
          minimumStock: 5,
          lastPurchasePrice: 18000,
        ),
        const MasterMaterial(
          id: 'BHN-02',
          name: 'Benang Nilon',
          unit: 'meter',
          openingStock: 0,
          minimumStock: 4,
        ),
        const MasterMaterial(
          id: 'BHN-03',
          name: 'Resin Epoksi',
          unit: 'gram',
          openingStock: 180,
          minimumStock: 250,
          lastPurchasePrice: 12000,
        ),
      ];

  final List<MasterProduct> products;
  final List<MasterMaterial> materials;
  int _nextProduct = 4;
  int _nextMaterial = 4;

  void saveProduct({
    String? id,
    required String name,
    required String category,
    required int price,
    required int minimumStock,
    Map<String, double> recipe = const {},
  }) {
    final int index = products.indexWhere((item) => item.id == id);
    if (index >= 0) {
      products[index] = products[index].copyWith(
        name: name,
        category: category,
        price: price,
        minimumStock: minimumStock,
        recipe: recipe,
      );
    } else {
      products.add(
        MasterProduct(
          id: 'PRD-${(_nextProduct++).toString().padLeft(2, '0')}',
          name: name,
          category: category,
          price: price,
          minimumStock: minimumStock,
          recipe: recipe,
        ),
      );
    }
    notifyListeners();
  }

  void archiveProduct(String id) {
    final int index = products.indexWhere((item) => item.id == id);
    if (index >= 0) products[index] = products[index].copyWith(archived: true);
    notifyListeners();
  }

  void saveMaterial({
    String? id,
    required String name,
    required String unit,
    required double openingStock,
    required double minimumStock,
    required int lastPurchasePrice,
  }) {
    final int index = materials.indexWhere((item) => item.id == id);
    if (index >= 0) {
      materials[index] = materials[index].copyWith(
        name: name,
        unit: unit,
        openingStock: openingStock,
        minimumStock: minimumStock,
        lastPurchasePrice: lastPurchasePrice,
      );
    } else {
      materials.add(
        MasterMaterial(
          id: 'BHN-${(_nextMaterial++).toString().padLeft(2, '0')}',
          name: name,
          unit: unit,
          openingStock: openingStock,
          minimumStock: minimumStock,
          lastPurchasePrice: lastPurchasePrice,
        ),
      );
    }
    notifyListeners();
  }

  void archiveMaterial(String id) {
    final int index = materials.indexWhere((item) => item.id == id);
    if (index >= 0) {
      materials[index] = materials[index].copyWith(archived: true);
    }
    notifyListeners();
  }
}
