/// Format tanggal & angka bahasa Indonesia — dipakai bersama Beranda,
/// Monitoring, dan Riwayat Stok.
///
/// Ditulis tanpa dependency tambahan: pemisah ribuan memakai titik sesuai
/// konvensi Indonesia (`1.250`, `Rp25.000`).
abstract final class DateFormatter {
  static const List<String> _months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static const List<String> _monthsFull = <String>[
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static const List<String> _weekdays = <String>[
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  /// `1250` → `1.250`
  static String number(num value) => _groupThousands(value.round());

  /// Angka stok tanpa desimal bila bulat (`7`, bukan `7,0`).
  static String quantity(double value) {
    if (value == value.roundToDouble()) return number(value);
    final int whole = value.floor();
    final String fraction = (value - whole).toStringAsFixed(1).substring(1);
    return '${_groupThousands(whole)}$fraction'.replaceAll('.', ',');
  }

  /// `25000` → `Rp25.000`
  static String rupiah(num value) => 'Rp${number(value)}';

  /// `25000` → `Rp25 rb`, `1250000` → `Rp1,3 jt`.
  static String rupiahCompact(num value) {
    if (value >= 1000000) {
      final String millions = _oneDecimal(value / 1000000);
      return 'Rp$millions jt';
    }
    if (value >= 1000) {
      return 'Rp${number(value / 1000)} rb';
    }
    return rupiah(value);
  }

  /// `11 Des 2026`
  static String dateShort(DateTime value) {
    return '${value.day} ${_months[value.month - 1]} ${value.year}';
  }

  /// `11 Des`
  static String dateDayMonth(DateTime value) {
    return '${value.day} ${_months[value.month - 1]}';
  }

  /// `11 Desember 2026`
  static String dateMedium(DateTime value) {
    return '${value.day} ${_monthsFull[value.month - 1]} ${value.year}';
  }

  /// `Kamis, 11 Desember 2026`
  static String dateLong(DateTime value) {
    return '${_weekdays[value.weekday - 1]}, ${value.day} '
        '${_monthsFull[value.month - 1]} ${value.year}';
  }

  /// `11/12/2026` (gaya ringkas untuk input & rentang).
  static String dateCompact(DateTime value) {
    final String day = value.day.toString().padLeft(2, '0');
    final String month = value.month.toString().padLeft(2, '0');
    return '$day/$month/${value.year}';
  }

  /// `Hari ini`, `Besok`, `3 hari lagi`, atau `Lewat 1 hari`.
  static String deadline(int days) {
    if (days < 0) {
      final int late = -days;
      return late == 1 ? 'Lewat 1 hari' : 'Lewat $late hari';
    }
    if (days == 0) return 'Hari ini';
    if (days == 1) return 'Besok';
    return '$days hari lagi';
  }

  /// Label relatif untuk riwayat (`Hari ini`, `Kemarin`, `3 hari lalu`).
  static String dayRelative(int daysAgo) {
    if (daysAgo <= 0) return 'Hari ini';
    if (daysAgo == 1) return 'Kemarin';
    return '$daysAgo hari lalu';
  }

  /// Persentase tanpa desimal bila bulat: `64%` atau `64,5%`.
  static String percent(double ratio) => '${_oneDecimal(ratio * 100)}%';

  static String _groupThousands(int value) {
    final bool negative = value < 0;
    final String digits = value.abs().toString();
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return '${negative ? '-' : ''}$buffer';
  }

  static String _oneDecimal(double value) {
    final double rounded = (value * 10).roundToDouble() / 10;
    if (rounded == rounded.roundToDouble()) return rounded.round().toString();
    return rounded.toStringAsFixed(1).replaceAll('.', ',');
  }
}
