import 'package:flutter/foundation.dart';

@immutable
class MasterProduct {
  const MasterProduct({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.minimumStock,
    this.recipe = const {},
  });
  final String id;
  final String name;
  final String category;
  final int price;
  final int minimumStock;
  final Map<String, double> recipe;
}

@immutable
class MasterMaterial {
  const MasterMaterial({
    required this.id,
    required this.name,
    required this.unit,
    required this.openingStock,
    required this.minimumStock,
    this.lastPurchasePrice = 0,
  });
  final String id;
  final String name;
  final String unit;
  final double openingStock;
  final double minimumStock;
  final int lastPurchasePrice;
}
