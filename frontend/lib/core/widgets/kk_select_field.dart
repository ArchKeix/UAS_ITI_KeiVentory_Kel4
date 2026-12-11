import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'kk_filter_chips.dart';

/// Pilihan tunggal berbentuk dropdown bergaya Minimalist & Modern.
///
/// Dipakai untuk filter kategori/urutan. Menu memakai [KkChoice.label].
class KkSelectField extends StatelessWidget {
  const KkSelectField({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.label,
    this.icon,
    this.compact = false,
  });

  /// Nilai terpilih (string). `null` berarti opsi "semua".
  final String? value;
  final List<KkChoice> items;
  final ValueChanged<String?> onChanged;

  /// Label "semua" bila [value] null (mis. "Semua kategori").
  final String? label;

  final IconData? icon;

  /// Tinggi & padding lebih kecil untuk toolbar.
  final bool compact;

  KkChoice? get _currentItem {
    if (value == null) return null;
    for (final KkChoice item in items) {
      if (item.value == value) return item;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final KkChoice? currentItem = _currentItem;
    final String display = currentItem?.label ?? label ?? 'Pilih';
    final bool hasValue = currentItem != null;

    return PopupMenuButton<String>(
      tooltip: label ?? 'Pilih',
      offset: const Offset(0, 46),
      color: AppColors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.input + 4),
        side: BorderSide(color: AppColors.hairline),
      ),
      constraints: const BoxConstraints(minWidth: 220),
      onSelected: (String selected) {
        // Memilih baris "semua" mengirim null.
        onChanged(selected == _allSentinel ? null : selected);
      },
      itemBuilder: (context) => <PopupMenuEntry<String>>[
        if (label != null)
          PopupMenuItem<String>(
            value: _allSentinel,
            child: _DialogRow(label: label!, selected: !hasValue),
          ),
        for (final KkChoice item in items)
          PopupMenuItem<String>(
            value: item.value,
            child: _DialogRow(
              label: item.label,
              icon: item.icon,
              selected: hasValue && item.value == value,
            ),
          ),
      ],
      child: Container(
        height: compact ? 42 : 46,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm + 2),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadius.input),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: AppColors.teal),
              const SizedBox(width: 6),
            ],
            Text(
              display,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.labelMedium?.copyWith(
                color: hasValue ? AppColors.forest : AppColors.textMuted,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.expand_more_rounded, size: 18),
          ],
        ),
      ),
    );
  }

  static const String _allSentinel = '__all__';
}

class _DialogRow extends StatelessWidget {
  const _DialogRow({required this.label, required this.selected, this.icon});

  final String label;
  final bool selected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 16, color: AppColors.teal),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            label,
            style: text.bodyMedium?.copyWith(
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        if (selected)
          const Icon(Icons.check_rounded, size: 16, color: AppColors.teal),
      ],
    );
  }
}
