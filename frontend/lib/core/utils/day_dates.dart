/// Utilitas tanggal berbasis hari (tanpa jam) untuk data dummy.
///
/// Dipakai bersama agar rentang tanggal pada Beranda, Monitoring, dan Riwayat
/// Stok selalu dihitung dengan cara yang sama.
abstract final class DayDates {
  static DateTime dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  /// Tanggal hari ini menurut jam perangkat.
  static DateTime today() => dateOnly(DateTime.now());

  /// Jumlah hari dari [from] ke [to] (boleh negatif).
  static int daysBetween(DateTime from, DateTime to) {
    return dateOnly(to).difference(dateOnly(from)).inDays;
  }

  /// Apakah [date] berada dalam rentang inklusif [from]–[to].
  static bool isWithin(DateTime date, DateTime from, DateTime to) {
    final DateTime d = dateOnly(date);
    return !d.isBefore(dateOnly(from)) && !d.isAfter(dateOnly(to));
  }

  /// Nama hari singkat Indonesia (Sen, Sel, ...).
  static String weekdayShort(DateTime value) => _weekdaysShort[value.weekday - 1];

  static const List<String> _weekdaysShort = <String>[
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];
}
