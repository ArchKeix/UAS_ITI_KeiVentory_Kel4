import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Kartu permukaan dengan sudut membulat dan bayangan lembut.
class KkCard extends StatelessWidget {
  const KkCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.xl),
    this.color = AppColors.white,
    this.borderRadius = AppRadius.card,
    this.showShadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final double borderRadius;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: AppColors.hairline),
        boxShadow: showShadow ? AppColors.softShadow : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: child,
      ),
    );
  }
}
