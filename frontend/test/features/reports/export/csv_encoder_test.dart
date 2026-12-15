import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:keikaicraft_inventory/features/reports/export/csv_encoder.dart';

void main() {
  group('csvCell', () {
    test('teks biasa dibiarkan apa adanya', () {
      expect(csvCell('Benang Nilon'), 'Benang Nilon');
    });

    test('koma membungkus sel dengan tanda kutip', () {
      expect(csvCell('Gelang, Mutiara'), '"Gelang, Mutiara"');
    });

    test('tanda kutip di dalam sel digandakan', () {
      expect(csvCell('Gelang "Premium"'), '"Gelang ""Premium"""');
    });

    test('baris baru membungkus sel', () {
      expect(csvCell('baris 1\nbaris 2'), '"baris 1\nbaris 2"');
    });

    test('pemisah titik koma ikut diperhitungkan', () {
      expect(csvCell('a;b', delimiter: ';'), '"a;b"');
      expect(csvCell('a;b'), 'a;b');
    });

    test('sel kosong tetap kosong', () {
      expect(csvCell(''), '');
    });
  });

  group('encodeCsv', () {
    test('diawali BOM dan memakai CRLF', () {
      final String csv = encodeCsv(<List<String>>[
        <String>['Nama', 'Stok'],
        <String>['Gelang', '2'],
      ]);
      expect(csv, '${kCsvBom}Nama,Stok\r\nGelang,2\r\n');
    });

    test('tanpa baris hanya berisi BOM tanpa baris tambahan', () {
      expect(encodeCsv(const <List<String>>[]), kCsvBom);
    });

    test('isi berkas berawalan byte BOM UTF-8', () {
      final List<int> bytes = utf8.encode(
        encodeCsv(const <List<String>>[
          <String>['Nama'],
        ]),
      );
      expect(bytes.take(3).toList(), <int>[0xEF, 0xBB, 0xBF]);
      expect(utf8.decode(bytes.sublist(3)), 'Nama\r\n');
    });

    test('pemisah dapat diganti titik koma', () {
      final String csv = encodeCsv(const <List<String>>[
        <String>['a', 'b'],
      ], delimiter: ';');
      expect(csv, '${kCsvBom}a;b\r\n');
    });
  });

  group('csvNumber', () {
    test('bilangan bulat dicetak tanpa desimal', () {
      expect(csvNumber(25000.0), '25000');
      expect(csvNumber(9), '9');
    });

    test('desimal memakai titik agar tidak bentrok dengan pemisah', () {
      expect(csvNumber(7.5), '7.5');
      expect(csvNumber(0.25), '0.25');
    });

    test('sel opsional null menjadi sel kosong', () {
      expect(csvOptionalNumber(null), '');
      expect(csvOptionalNumber(12), '12');
    });
  });
}
