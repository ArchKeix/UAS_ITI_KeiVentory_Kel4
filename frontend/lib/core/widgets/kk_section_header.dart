import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Judul bagian dengan subjudul opsional dan aksi di kanan.
class KkSectionHeader extends StatelessWidget {
  const KkSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.dense = false,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  /// Ukuran judul lebih kecil (untuk header di dalam kartu).
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final Widget labels = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: dense
              ? text.titleMedium?.copyWith(fontWeight: FontWeight.w700)
              : text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            style: text.bodySmall?.copyWith(color: AppColors.textMuted),
          ),
        ],
      ],
    );

    if (trailing == null) return labels;

    // Layar sempit: aksi yang lebar (mis. beberapa chip) turun ke baris baru
    // agar tidak memaksa overflow horizontal.
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool stack = constraints.maxWidth < 460;

        if (stack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              labels,
              const SizedBox(height: AppSpacing.xs),
              Align(alignment: Alignment.centerLeft, child: trailing!),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: labels),
            const SizedBox(width: AppSpacing.sm),
            trailing!,
          ],
        );
      },
    );
  }
}
