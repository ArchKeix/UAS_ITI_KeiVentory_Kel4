import 'package:material_ui/material_ui.dart';

/// Palet warna resmi Keikaicraft (design.md §2) beserta turunan netral.
///
/// Desain Minimalist & Modern: hanya empat warna utama, ditambah turunan
/// netral (garis, permukaan, teks sekunder) yang tetap berasal dari palet
/// tersebut — tanpa menambah warna aksen baru.
abstract final class AppColors {
  /// Lime Green — aksen utama (tombol, indikator pilihan).
  static const Color lime = Color(0xFFA7F432);

  /// Deep Forest — teks utama, judul, dan elemen kontras tinggi.
  static const Color forest = Color(0xFF0F1F16);

  /// Soft Sage — latar halaman dan permukaan lembut.
  static const Color sage = Color(0xFFEAF3E7);

  /// Teal Green — warna sekunder: ikon, tautan, elemen pendukung.
  static const Color teal = Color(0xFF3B8F7B);

  /// Warna netral untuk kartu/permukaan utama.
  static const Color white = Color(0xFFFFFFFF);

  /// Warna galat (pesan validasi).
  static const Color danger = Color(0xFFB3261E);

  /// Latar input form.
  static const Color inputBackground = white;

  /// Teks sekunder — tetap memenuhi kontras WCAG AA di atas putih/sage.
  static Color get textMuted => forest.withValues(alpha: 0.58);

  /// Garis pemisah dan border tipis.
  static Color get hairline => forest.withValues(alpha: 0.10);

  /// Border input dalam keadaan normal.
  static Color get border => forest.withValues(alpha: 0.14);

  /// Latar lembut untuk label/badge pendukung.
  static Color get surfaceMuted => sage.withValues(alpha: 0.7);

  /// Latar hover untuk baris/tile interaktif.
  static Color get fieldHover => sage.withValues(alpha: 0.55);

  /// Bayangan lembut (blur) untuk kartu.
  static List<BoxShadow> get softShadow => [
    BoxShadow(
      color: forest.withValues(alpha: 0.06),
      blurRadius: 24,
      offset: const Offset(0, 12),
    ),
    BoxShadow(
      color: forest.withValues(alpha: 0.04),
      blurRadius: 4,
      offset: const Offset(0, 2),
    ),
  ];

  /// Bayangan lembut untuk tombol.
  static List<BoxShadow> get buttonShadow => [
    BoxShadow(
      color: lime.withValues(alpha: 0.32),
      blurRadius: 16,
      offset: const Offset(0, 6),
    ),
  ];
}
