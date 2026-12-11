import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Logo Keikaicraft: kotak forest dengan huruf lime, sudut membulat, dan
/// bayangan lembut.
class KkLogo extends StatelessWidget {
  const KkLogo({
    super.key,
    this.size = 60,
    this.showWordmark = true,
    this.wordmarkSize = 24,
    this.caption,
    this.stacked = false,
  });

  /// Ukuran sisi kotak logo.
  final double size;

  /// Tampilkan tulisan "Keikaicraft" di samping/bawah logo.
  final bool showWordmark;

  final double wordmarkSize;

  /// Teks kecil di bawah wordmark (mis. "Inventory").
  final String? caption;

  /// Susun logo dan wordmark secara vertikal (untuk layar sempit).
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    final Widget mark = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.forest,
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: [
          BoxShadow(
            color: AppColors.forest.withValues(alpha: 0.18),
            blurRadius: size * 0.4,
            offset: Offset(0, size * 0.14),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        'K',
        style: text.headlineLarge?.copyWith(
          color: AppColors.lime,
          fontSize: size * 0.48,
          fontWeight: FontWeight.w800,
          height: 1,
          letterSpacing: -1,
        ),
      ),
    );

    final Widget words = Column(
      crossAxisAlignment: stacked
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Keikaicraft',
          style: text.titleLarge?.copyWith(
            fontSize: wordmarkSize,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
            height: 1.1,
          ),
        ),
        if (caption != null) ...[
          const SizedBox(height: 2),
          Text(
            caption!.toUpperCase(),
            style: text.labelMedium?.copyWith(
              color: AppColors.teal,
              fontSize: 11,
              letterSpacing: 2.2,
            ),
          ),
        ],
      ],
    );

    return Semantics(
      label: 'Logo Keikaicraft',
      child: stacked
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(child: mark),
                if (showWordmark) ...[
                  const SizedBox(height: AppSpacing.md),
                  ExcludeSemantics(child: words),
                ],
              ],
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(child: mark),
                if (showWordmark) ...[
                  const SizedBox(width: AppSpacing.sm + 2),
                  Flexible(child: ExcludeSemantics(child: words)),
                ],
              ],
            ),
    );
  }
}
