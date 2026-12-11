import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Kontrol segmented untuk memilih satu rentang / urutan.
///
/// Pada layar sempit kontrol tetap bisa digulir horizontal agar tidak meluap.
class KkSegmentedControl<T> extends StatelessWidget {
  const KkSegmentedControl({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
    this.semanticPrefix,
  });

  final List<({String label, T value})> items;
  final T selected;
  final ValueChanged<T> onChanged;
  final String? semanticPrefix;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.sage,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.hairline),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const ClampingScrollPhysics(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final ({String label, T value}) item in items)
              _Segment(
                label: item.label,
                selected: item.value == selected,
                semanticLabel: semanticPrefix == null
                    ? item.label
                    : '$semanticPrefix ${item.label}',
                onTap: () => onChanged(item.value),
              ),
          ],
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.semanticLabel,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: selected ? AppColors.forest : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: selected ? AppColors.white : AppColors.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
