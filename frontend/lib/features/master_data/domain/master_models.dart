import 'package:flutter/foundation.dart';

@immutable
class MasterProduct {
  const MasterProduct({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.minimumStock,
    this.archived = false,
    this.recipe = const {},
  });
  final String id;
  final String name;
  final String category;
  final int price;
  final int minimumStock;
  final bool archived;
  final Map<String, double> recipe;

  MasterProduct copyWith({
    String? name,
    String? category,
    int? price,
    int? minimumStock,
    bool? archived,
    Map<String, double>? recipe,
  }) => MasterProduct(
    id: id,
    name: name ?? this.name,
    category: category ?? this.category,
    price: price ?? this.price,
    minimumStock: minimumStock ?? this.minimumStock,
    archived: archived ?? this.archived,
    recipe: recipe ?? this.recipe,
  );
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
    this.archived = false,
  });
  final String id;
  final String name;
  final String unit;
  final double openingStock;
  final double minimumStock;
  final int lastPurchasePrice;
  final bool archived;

  MasterMaterial copyWith({
    String? name,
    String? unit,
    double? openingStock,
    double? minimumStock,
    int? lastPurchasePrice,
    bool? archived,
  }) => MasterMaterial(
    id: id,
    name: name ?? this.name,
    unit: unit ?? this.unit,
    openingStock: openingStock ?? this.openingStock,
    minimumStock: minimumStock ?? this.minimumStock,
    lastPurchasePrice: lastPurchasePrice ?? this.lastPurchasePrice,
    archived: archived ?? this.archived,
  );
}
