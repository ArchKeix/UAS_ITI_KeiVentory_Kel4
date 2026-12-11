import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Pilihan tunggal yang dapat dipilih/dibatalkan.
class KkChoice implements Comparable<KkChoice> {
  const KkChoice({
    required this.value,
    required this.label,
    this.icon,
    this.count,
    this.leading,
  });

  /// Nilai unik (mis. kategori, jenis perubahan stok).
  final String value;
  final String label;
  final IconData? icon;

  /// Jumlah item untuk ditampilkan sebagai lencana kecil.
  final int? count;

  /// Widget pembuka opsional (mis. titik warna status).
  final Widget? leading;

  @override
  int compareTo(KkChoice other) => value.compareTo(other.value);
}

/// Baris chip pilihan yang membungkus otomatis pada layar sempit.
///
/// [selected] berisi nilai terpilih. [nullable] = true berarti chip juga
/// berfungsi sebagai filter "semua" saat dipilih ulang.
class KkFilterChips extends StatelessWidget {
  const KkFilterChips({
    super.key,
    required this.choices,
    required this.selected,
    required this.onChanged,
    this.onNullableChanged,
    this.label,
    this.nullable = true,
  });

  final List<KkChoice> choices;
  final Set<String> selected;

  /// Dipanggil setiap kali chip diketuk (dijamin tidak `null`).
  final ValueChanged<KkChoice> onChanged;

  /// Versi opsional yang menerima `null` saat chip aktif diketuk ulang.
  final ValueChanged<KkChoice?>? onNullableChanged;
  final String? label;
  final bool nullable;

  @override
  Widget build(BuildContext context) {
    final Widget chips = Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: [
        for (final KkChoice choice in choices)
          _ChoiceChipView(
            choice: choice,
            selected: selected.contains(choice.value),
            onTap: () {
              // Ketuk ulang pilihan aktif (bila [nullable]) → kirim `null`.
              final bool isOn = selected.contains(choice.value);
              if (nullable && isOn) {
                onNullableChanged?.call(null);
              } else {
                onNullableChanged?.call(choice);
                onChanged(choice);
              }
            },
          ),
      ],
    );

    if (label == null) return chips;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label!,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: AppColors.textMuted,
            fontSize: 12,
            letterSpacing: 0.1,
          ),
        ),
        const SizedBox(height: 6),
        chips,
      ],
    );
  }
}

class _ChoiceChipView extends StatefulWidget {
  const _ChoiceChipView({
    required this.choice,
    required this.selected,
    required this.onTap,
  });

  final KkChoice choice;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_ChoiceChipView> createState() => _ChoiceChipViewState();
}

class _ChoiceChipViewState extends State<_ChoiceChipView> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool selected = widget.selected;
    final Color foreground = selected ? AppColors.forest : AppColors.forest.withValues(alpha: 0.78);
    final Color background = selected
        ? AppColors.lime
        : _hovered
        ? AppColors.fieldHover
        : AppColors.white;

    return Semantics(
      button: true,
      selected: selected,
      label: widget.choice.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm + 2,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(
                color: selected
                    ? AppColors.forest.withValues(alpha: 0.85)
                    : AppColors.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.choice.leading != null) ...[
                  widget.choice.leading!,
                  const SizedBox(width: 6),
                ] else if (widget.choice.icon != null) ...[
                  Icon(widget.choice.icon, size: 14, color: selected ? AppColors.forest : AppColors.teal),
                  const SizedBox(width: 5),
                ],
                Text(
                  widget.choice.label,
                  style: text.labelMedium?.copyWith(
                    color: foreground,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (widget.choice.count != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.forest.withValues(alpha: 0.14)
                          : AppColors.forest.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(
                      '${widget.choice.count}',
                      style: text.labelMedium?.copyWith(
                        color: foreground,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
