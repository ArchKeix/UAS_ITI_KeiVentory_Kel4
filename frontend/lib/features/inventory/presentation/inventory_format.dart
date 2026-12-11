import '../../../core/utils/date_formatter.dart';

/// Format kuantitas & perubahan stok untuk Monitoring.
abstract final class InventoryFormat {
  static String dateShort(DateTime value) => DateFormatter.dateShort(value);

  static String dateMedium(DateTime value) => DateFormatter.dateMedium(value);

  static String dateCompact(DateTime value) =>
      DateFormatter.dateCompact(value);

  /// Jumlah tanpa satuan: `7`, `7,5`, `1.250`.
  static String quantity(num value) => DateFormatter.quantity(value.toDouble());

  /// Jumlah + satuan: `7,5 meter`, `180 gram`, `48 pcs`.
  static String quantityWithUnit(num value, String unit) =>
      '${quantity(value)} $unit';

  /// Stok terhadap batas minimum: `48 / 15 pcs`.
  static String stockOverMin(
    num stock,
    num minStock,
    String unit,
  ) => '${quantity(stock)} / ${quantity(minStock)} $unit';

  /// Perubahan bertanda: `+5`, `−3` (memakai minus tipografis).
  static String signedChange(num value) {
    final String magnitude = quantity(value.abs());
    return value < 0 ? '−$magnitude' : '+$magnitude';
  }
}
