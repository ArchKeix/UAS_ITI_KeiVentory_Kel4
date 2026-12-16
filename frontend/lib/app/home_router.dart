import 'package:material_ui/material_ui.dart';

/// Tujuan navigasi utama, sekaligus alamat URL-nya (mis. `#/laporan`).
///
/// Alamat pada URL membuat halaman yang sedang dibuka tetap sama setelah
/// halaman web dimuat ulang atau tautannya dibagikan.
///
/// Sidebar hanya memuat empat tujuan ini. Pencatatan stok dan produksi/pesanan
/// bukan menu tersendiri: keduanya menjadi tab di dalam Data Master, sehingga
/// tetap dapat dibuka dari Beranda (aksi cepat) maupun dari Data Master.
enum HomeDestination {
  beranda(
    'Beranda',
    'beranda',
    Icons.space_dashboard_outlined,
    Icons.space_dashboard_rounded,
  ),
  monitoring(
    'Monitoring',
    'monitoring',
    Icons.monitor_heart_outlined,
    Icons.monitor_heart_rounded,
  ),
  reports(
    'Laporan',
    'laporan',
    Icons.assessment_outlined,
    Icons.assessment_rounded,
  ),
  masterData(
    'Data Master',
    'data-master',
    Icons.dataset_outlined,
    Icons.dataset_rounded,
  );

  const HomeDestination(this.label, this.slug, this.icon, this.activeIcon);

  final String label;

  /// Potongan URL yang mewakili halaman ini.
  final String slug;

  final IconData icon;
  final IconData activeIcon;

  /// Alamat halaman ini di aplikasi.
  Uri get uri => Uri(path: '/$slug');

  /// Alamat lama yang tidak lagi menjadi menu sendiri, dipetakan ke tujuan
  /// barunya agar tautan lama tetap membuka halaman yang masuk akal.
  static const Map<String, String> _legacySlugs = <String, String>{
    'notifikasi': 'beranda',
    'notifications': 'beranda',
    'catat-stok': 'data-master',
    'stock-entry': 'data-master',
    'produksi': 'data-master',
    'production': 'data-master',
  };

  /// Halaman yang dituju [uri].
  ///
  /// Bagian path maupun fragment (`#/laporan`) dibaca, karena web memakai
  /// strategi hash secara default. [fallback] dipakai bila alamat tidak
  /// dikenali, mis. saat aplikasi dibuka di perangkat non-web.
  static HomeDestination fromLocation(
    Uri uri, {
    HomeDestination fallback = HomeDestination.beranda,
  }) {
    final List<String> segments = <String>[
      ...uri.pathSegments,
      ...uri.fragment.split('/'),
    ].where((String segment) => segment.isNotEmpty).toList();

    for (final String segment in segments.reversed) {
      final String candidate = Uri.decodeComponent(segment).toLowerCase();
      final String resolved = _legacySlugs[candidate] ?? candidate;
      for (final HomeDestination destination in HomeDestination.values) {
        if (destination.slug == resolved) return destination;
      }
    }
    return fallback;
  }
}