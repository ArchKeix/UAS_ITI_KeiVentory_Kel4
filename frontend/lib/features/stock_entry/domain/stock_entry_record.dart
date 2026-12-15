import 'package:flutter/foundation.dart';

enum StockEntryAction { bahanMasuk, bahanKeluar, penjualan, stockOpname }

extension StockEntryActionLabel on StockEntryAction {
  String get label => switch (this) {
    StockEntryAction.bahanMasuk => 'Bahan masuk',
    StockEntryAction.bahanKeluar => 'Bahan keluar',
    StockEntryAction.penjualan => 'Penjualan produk',
    StockEntryAction.stockOpname => 'Stock opname',
  };
}

@immutable
class StockEntryRecord {
  const StockEntryRecord({
    required this.id,
    required this.itemId,
    required this.action,
    required this.item,
    required this.itemType,
    required this.quantity,
    required this.stockBefore,
    required this.stockAfter,
    required this.unit,
    required this.reason,
    required this.date,
    this.salePrice,
    this.saleChannel,
  });

  final String id;
  final String itemId;
  final StockEntryAction action;
  final String item;
  final String itemType;
  final double quantity;
  final double stockBefore;
  final double stockAfter;
  final String unit;
  final String reason;
  final DateTime date;
  final int? salePrice;
  final String? saleChannel;
}

@immutable
class StockEntryItem {
  const StockEntryItem({
    required this.id,
    required this.name,
    required this.type,
    required this.unit,
    required this.stock,
    this.price,
  });
  final String id;
  final String name;
  final String type;
  final String unit;
  final double stock;
  final int? price;

  StockEntryItem copyWith({double? stock}) => StockEntryItem(
    id: id,
    name: name,
    type: type,
    unit: unit,
    stock: stock ?? this.stock,
    price: price,
  );
}
