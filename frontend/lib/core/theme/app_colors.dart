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
  ///
  /// Sebagai ikon (non-teks) rasio 3.4:1 sudah memenuhi 1.4.11. Untuk **teks**
  /// pakai [tealText], karena teal ini hanya 3.42:1 di atas sage.
  static const Color teal = Color(0xFF3B8F7B);

  /// Teal yang digelapkan khusus teks/label: 4.99:1 di sage, 5.67:1 di putih.
  static const Color tealText = Color(0xFF2E7263);

  /// Warna netral untuk kartu/permukaan utama.
  static const Color white = Color(0xFFFFFFFF);

  /// Warna galat (pesan validasi).
  static const Color danger = Color(0xFFB3261E);

  /// Stok bertambah — hijau tua yang tegas: 6.62:1 di putih, 5.82:1 di sage.
  ///
  /// Dipakai khusus angka/ikon kenaikan stok agar mudah dibedakan dari
  /// penurunan (forest) tanpa bergantung pada warna saja (ada tanda + dan chip).
  static const Color success = Color(0xFF0E6B34);

  /// Latar input form.
  static const Color inputBackground = white;

  /// Teks sekunder — 5.92:1 di atas sage dan 6.35:1 di atas putih (WCAG AA).
  static Color get textMuted => forest.withValues(alpha: 0.70);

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
