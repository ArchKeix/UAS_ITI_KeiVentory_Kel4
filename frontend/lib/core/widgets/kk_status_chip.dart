import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Nada warna untuk chip status/label.
enum KkChipTone { neutral, teal, lime, danger, warning }

/// Chip kecil berlabel teks + titik/ikon warna.
///
/// Status **selalu** disertai teks agar tidak hanya mengandalkan warna.
class KkStatusChip extends StatelessWidget {
  const KkStatusChip({
    super.key,
    required this.label,
    this.tone = KkChipTone.neutral,
    this.icon,
  });

  final String label;
  final KkChipTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (Color background, Color foreground) = switch (tone) {
      KkChipTone.neutral => (
        AppColors.forest.withValues(alpha: 0.06),
        AppColors.forest.withValues(alpha: 0.72),
      ),
      KkChipTone.teal => (AppColors.teal.withValues(alpha: 0.12), AppColors.teal),
      KkChipTone.lime => (
        AppColors.lime.withValues(alpha: 0.28),
        AppColors.forest,
      ),
      KkChipTone.danger => (
        AppColors.danger.withValues(alpha: 0.10),
        AppColors.danger,
      ),
      KkChipTone.warning => (
        const Color(0xFFFDF2CF),
        const Color(0xFF6B4E00),
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: foreground),
            const SizedBox(width: 4),
          ] else ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: foreground,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: foreground,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}
