import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';

/// Membagi dua area: daftar dan panel detail/meta.
///
/// - Lebar ≥ [breakpoint]: dua kolom berdampingan (detail di kanan).
/// - Lebih sempit: hanya daftar; bagian [secondary] ditampilkan sebagai
///   "baris ringkas" di atas bilah filter bila [stackSecondary] = true.
class KkMasterDetailLayout extends StatelessWidget {
  const KkMasterDetailLayout({
    super.key,
    required this.primary,
    required this.secondary,
    this.compactSecondary,
    this.breakpoint = 1080,
    this.primaryFlex = 3,
    this.secondaryFlex = 2,
    this.gap = AppSpacing.lg,
  });

  final Widget primary;
  final Widget secondary;

  /// Versi ringkas dari [secondary] untuk layar sempit (opsional).
  final Widget? compactSecondary;

  final double breakpoint;
  final int primaryFlex;
  final int secondaryFlex;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= breakpoint || compactSecondary == null) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: primaryFlex, child: primary),
              SizedBox(width: gap),
              Expanded(flex: secondaryFlex, child: secondary),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            compactSecondary!,
            SizedBox(height: gap),
            primary,
          ],
        );
      },
    );
  }
}
