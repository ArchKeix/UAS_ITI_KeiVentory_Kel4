/// Penyandi CSV sederhana tanpa dependensi tambahan.
///
/// Dipakai ekspor Laporan (FR-74): hasilnya bisa dibuka Excel maupun Google
/// Sheets di Android.
library;

/// Pemisah kolom bawaan.
const String kCsvDelimiter = ',';

/// Byte order mark UTF-8 agar Excel mengenali huruf non-ASCII.
const String kCsvBom = '\uFEFF';

/// Akhir baris CRLF sesuai kebiasaan berkas CSV di Windows/Excel.
const String kCsvLineEnding = '\r\n';

/// Satu sel CSV; tanda kutip hanya dipakai bila isinya memerlukannya.
String csvCell(String value, {String delimiter = kCsvDelimiter}) {
  final bool needsQuotes =
      value.contains('"') ||
      value.contains(delimiter) ||
      value.contains('\n') ||
      value.contains('\r');
  if (!needsQuotes) return value;
  return '"${value.replaceAll('"', '""')}"';
}

/// Teks CSV lengkap: BOM, baris dipisah CRLF, diakhiri satu CRLF.
String encodeCsv(List<List<String>> rows, {String delimiter = kCsvDelimiter}) {
  final StringBuffer buffer = StringBuffer(kCsvBom);
  for (final List<String> row in rows) {
    buffer.write(
      row.map((cell) => csvCell(cell, delimiter: delimiter)).join(delimiter),
    );
    buffer.write(kCsvLineEnding);
  }
  return buffer.toString();
}

/// Angka untuk CSV: tanpa pemisah ribuan, desimal memakai titik agar aman
/// terhadap pemisah kolom koma.
String csvNumber(num value) {
  if (value is int || value == value.roundToDouble()) {
    return value.round().toString();
  }
  return value.toString();
}

/// Sel opsional: `null` menjadi sel kosong.
String csvOptionalNumber(num? value) =>
    value == null ? '' : csvNumber(value);
