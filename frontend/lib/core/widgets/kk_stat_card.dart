import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'kk_card.dart';

/// Gaya visual kartu ringkasan.
enum KkStatTone { surface, forest, lime }

/// Nada teks keterangan pada kaki kartu statistik.
enum KkStatFooterTone { neutral, positive, warning, danger }

/// Kartu statistik minimalis: ikon, label, nilai besar, dan keterangan.
class KkStatCard extends StatelessWidget {
  const KkStatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.caption,
    this.footer,
    this.footerTone = KkStatFooterTone.neutral,
    this.tone = KkStatTone.surface,
    this.onTap,
    this.trailing,
    this.badge,
    this.valueSize,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? caption;
  final String? footer;
  final KkStatFooterTone footerTone;

  /// Varian warna: permukaan putih, forest gelap, atau lime.
  final KkStatTone tone;

  final VoidCallback? onTap;

  /// Widget tambahan di pojok kanan atas (mis. tren).
  final Widget? trailing;

  /// Lencana kecil di samping label (mis. "Perlu aksi").
  final Widget? badge;

  final double? valueSize;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool dark = tone == KkStatTone.forest;

    final Color titleColor = dark
        ? AppColors.white.withValues(alpha: 0.72)
        : AppColors.textMuted;
    final Color valueColor = dark ? AppColors.white : AppColors.forest;
    final Color iconBackground = switch (tone) {
      KkStatTone.forest => AppColors.white.withValues(alpha: 0.10),
      KkStatTone.lime => AppColors.forest.withValues(alpha: 0.10),
      KkStatTone.surface => AppColors.teal.withValues(alpha: 0.10),
    };
    final Color iconColor = dark ? AppColors.lime : AppColors.teal;

    final Widget body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconBackground,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 19, color: iconColor),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    label,
                    style: text.labelMedium?.copyWith(
                      color: titleColor,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                  ?badge,
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 4),
              trailing!,
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: text.headlineMedium?.copyWith(
              color: valueColor,
              fontSize: valueSize ?? 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
            ),
          ),
        ),
        if (caption != null) ...[
          const SizedBox(height: 2),
          Text(
            caption!,
            style: text.bodySmall?.copyWith(color: titleColor, fontSize: 12),
          ),
        ],
        if (footer != null) ...[
          const SizedBox(height: AppSpacing.sm),
          _Footer(footer: footer!, dark: dark, footerTone: footerTone),
        ],
      ],
    );

    final KkCard card = KkCard(
      color: switch (tone) {
        KkStatTone.forest => AppColors.forest,
        KkStatTone.lime => AppColors.lime,
        KkStatTone.surface => AppColors.white,
      },
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: body,
    );

    if (onTap == null) return card;

    return Semantics(
      button: true,
      label: '$label: $value',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: card,
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.footer,
    required this.dark,
    required this.footerTone,
  });

  final String footer;
  final bool dark;
  final KkStatFooterTone footerTone;

  @override
  Widget build(BuildContext context) {
    final Color color = switch (footerTone) {
      KkStatFooterTone.positive => dark ? AppColors.lime : AppColors.teal,
      KkStatFooterTone.warning => dark
          ? AppColors.lime
          : const Color(0xFF6B4E00),
      KkStatFooterTone.danger => dark
          ? const Color(0xFFFFB4A8)
          : AppColors.danger,
      KkStatFooterTone.neutral => dark
          ? AppColors.white.withValues(alpha: 0.66)
          : AppColors.textMuted,
    };

    return Row(
      children: [
        Icon(_icon, size: 13, color: color),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            footer,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }

  IconData get _icon => switch (footerTone) {
    KkStatFooterTone.positive => Icons.trending_up_rounded,
    KkStatFooterTone.warning => Icons.warning_amber_rounded,
    KkStatFooterTone.danger => Icons.error_outline_rounded,
    KkStatFooterTone.neutral => Icons.info_outline_rounded,
  };
}
