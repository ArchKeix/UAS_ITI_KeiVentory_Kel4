import '../../../core/utils/date_formatter.dart';

/// Format khusus Beranda (Beranda → Dashboard).
///
/// Meneruskan ke [DateFormatter] agar format angka & tanggal konsisten dengan
/// Monitoring. Angka mentah dibulatkan untuk tampilan ringkasan.
abstract final class DashboardFormat {
  static String number(num value) => DateFormatter.number(value.round());

  static String quantity(double value) => DateFormatter.quantity(value);

  static String rupiah(num value) => DateFormatter.rupiah(value);

  static String rupiahCompact(num value) => DateFormatter.rupiahCompact(value);

  static String dateShort(DateTime value) => DateFormatter.dateShort(value);

  static String dateDayMonth(DateTime value) =>
      DateFormatter.dateDayMonth(value);

  static String dateLong(DateTime value) => DateFormatter.dateLong(value);

  static String deadline(int days) => DateFormatter.deadline(days);

  static String percent(double ratio) => DateFormatter.percent(ratio);
}
