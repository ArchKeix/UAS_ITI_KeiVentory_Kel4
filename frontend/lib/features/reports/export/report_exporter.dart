import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../application/reports_controller.dart';
import 'csv_encoder.dart';
import 'export_table.dart';
import 'report_pdf.dart';

/// Hasil satu kali ekspor: daftar path berkas yang berhasil ditulis.
class ReportExportResult {
  const ReportExportResult({required this.files});

  final List<String> files;

  int get count => files.length;

  /// Folder tempat berkas ditulis (path berkas pertama).
  String get folder {
    if (files.isEmpty) return '';
    final String path = files.first;
    final int index = path.lastIndexOf(Platform.pathSeparator);
    return index <= 0 ? path : path.substring(0, index);
  }

  String get fileNames => files
      .map((path) {
        final int index = path.lastIndexOf(Platform.pathSeparator);
        return index < 0 ? path : path.substring(index + 1);
      })
      .join('\n');
}

/// Penulis berkas yang bisa diganti saat pengujian (tanpa plugin platform).
abstract interface class ReportFileWriter {
  Future<String> write({required String fileName, required List<int> bytes});
}

/// Menyimpan berkas di folder dokumen aplikasi (`Keikaicraft/Laporan`),
/// sehingga tidak memerlukan izin penyimpanan pada Android.
class AppDocumentsReportWriter implements ReportFileWriter {
  const AppDocumentsReportWriter({this.directoryProvider});

  /// Folder induk; dapat diinjeksi pada pengujian agar tidak memakai plugin.
  final Future<Directory> Function()? directoryProvider;

  static const String folderName = 'Keikaicraft/Laporan';

  @override
  Future<String> write({
    required String fileName,
    required List<int> bytes,
  }) async {
    final Directory documents = await (directoryProvider ??
        getApplicationDocumentsDirectory)();
    final Directory folder = Directory(
      '${documents.path}${Platform.pathSeparator}'
      '${folderName.replaceAll('/', Platform.pathSeparator)}',
    );
    await folder.create(recursive: true);
    final File file = File('${folder.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }
}

/// Ekspor empat tabel laporan sebagai berkas CSV terpisah.
Future<ReportExportResult> exportCsvReport({
  required ReportsController controller,
  required ReportFileWriter writer,
}) async {
  final String stamp = reportFileStamp(
    controller.rangeStart,
    controller.rangeEnd,
  );
  final List<String> files = <String>[];
  for (final ExportTable table in buildReportTables(controller)) {
    final Uint8List bytes = Uint8List.fromList(
      utf8.encode(encodeCsv(table.withHeaders)),
    );
    files.add(
      await writer.write(
        fileName: 'keikaicraft-${table.slug}-$stamp.csv',
        bytes: bytes,
      ),
    );
  }
  return ReportExportResult(files: files);
}

/// Ekspor satu berkas PDF berisi ringkasan dan seluruh tabel laporan.
Future<ReportExportResult> exportPdfReport({
  required ReportsController controller,
  required ReportFileWriter writer,
}) async {
  final Uint8List bytes = await buildReportPdf(controller);
  final String stamp = reportFileStamp(
    controller.rangeStart,
    controller.rangeEnd,
  );
  final String path = await writer.write(
    fileName: 'keikaicraft-laporan-$stamp.pdf',
    bytes: bytes,
  );
  return ReportExportResult(files: <String>[path]);
}
