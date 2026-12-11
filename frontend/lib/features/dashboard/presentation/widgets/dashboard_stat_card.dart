import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/kk_stat_card.dart';

// `KkMeterBar` kini tinggal di core; re-ekspor agar import lama tetap jalan.
export '../../../../core/widgets/kk_meter_bar.dart' show KkMeterBar;

/// Ringkasan statistik Beranda dengan opsi sorotan lime/forest.
///
/// Pembungkus tipis di atas [KkStatCard] agar halaman Beranda cukup memilih
/// varian (`featured` = lime, `dark` = forest).
class DashboardStatCard extends StatelessWidget {
  const DashboardStatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.caption,
    this.footer,
    this.footerTone = KkStatFooterTone.neutral,
    this.featured = false,
    this.dark = false,
    this.onTap,
    this.badge,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? caption;
  final String? footer;
  final KkStatFooterTone footerTone;

  /// Sorotan lime (satu per baris kartu).
  final bool featured;

  /// Varian latar forest dengan teks terang.
  final bool dark;

  final VoidCallback? onTap;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    return KkStatCard(
      icon: icon,
      label: label,
      value: value,
      caption: caption,
      footer: footer,
      footerTone: footerTone,
      tone: dark
          ? KkStatTone.forest
          : featured
          ? KkStatTone.lime
          : KkStatTone.surface,
      onTap: onTap,
      badge: badge,
    );
  }
}
