import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/kk_filter_chips.dart';
import '../../../../core/widgets/kk_search_field.dart';
import '../../../../core/widgets/kk_select_field.dart';
import '../../../dashboard/domain/dashboard_data.dart';
import '../../application/inventory_controller.dart';

/// Toolbar filter bersama untuk Produk & Bahan: pencarian, status,
/// kategori (khusus produk), dan urutan.
///
/// Responsif: pencarian penuh selebar kartu, kontrol filter membungkus ke
/// baris berikutnya pada layar sempit.
class StockFilterBar extends StatelessWidget {
  const StockFilterBar({
    super.key,
    required this.searchController,
    required this.searchHint,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.statusChoices,
    required this.statusSelected,
    required this.onStatusChanged,
    required this.onStatusReset,
    required this.sortValue,
    required this.onSortChanged,
    this.categoryChoices,
    this.categoryValue,
    this.onCategoryChanged,
    this.resultLabel,
    this.onReset,
  });

  final TextEditingController searchController;
  final String searchHint;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;

  final List<KkChoice> statusChoices;
  final Set<String> statusSelected;

  /// Dipanggil dengan pilihan yang diketuk (tidak pernah `null`).
  final ValueChanged<KkChoice> onStatusChanged;

  /// `true` = pilihan status dibatalkan (chip "Semua" diketuk).
  final ValueChanged<bool> onStatusReset;

  /// `null` bila modul tidak punya kategori (Bahan).
  final List<KkChoice>? categoryChoices;
  final String? categoryValue;
  final ValueChanged<String?>? onCategoryChanged;

  final StockSortOrder sortValue;
  final ValueChanged<StockSortOrder> onSortChanged;

  final String? resultLabel;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KkSearchField(
          controller: searchController,
          hint: searchHint,
          onChanged: onSearchChanged,
          onClear: onClearSearch,
          semanticLabel: searchHint,
        ),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (context, constraints) {
            final Widget sort = PopupMenuButton<StockSortOrder>(
              tooltip: 'Urutkan',
              offset: const Offset(0, 46),
              color: AppColors.white,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.input + 4),
                side: BorderSide(color: AppColors.hairline),
              ),
              onSelected: onSortChanged,
              itemBuilder: (context) => <PopupMenuEntry<StockSortOrder>>[
                for (final StockSortOrder order in StockSortOrder.values)
                  PopupMenuItem<StockSortOrder>(
                    value: order,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            order.label,
                            style: text.bodyMedium?.copyWith(
                              fontWeight: order == sortValue
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                        if (order == sortValue)
                          const Icon(
                            Icons.check_rounded,
                            size: 16,
                            color: AppColors.teal,
                          ),
                      ],
                    ),
                  ),
              ],
              child: _SortButton(label: sortValue.label),
            );

            final Widget category = categoryChoices == null
                ? const SizedBox.shrink()
                : KkSelectField(
                    value: categoryValue,
                    items: categoryChoices!,
                    label: 'Semua kategori',
                    icon: Icons.category_outlined,
                    onChanged: (value) => onCategoryChanged?.call(value),
                  );

            return Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final KkChoice choice in statusChoices)
                  KkFilterChips(
                    choices: <KkChoice>[choice],
                    selected: statusSelected,
                    nullable: true,
                    onChanged: onStatusChanged,
                    onNullableChanged: (KkChoice? picked) =>
                        onStatusReset(picked != null),
                  ),
                if (categoryChoices != null) category,
                sort,
              ],
            );
          },
        ),
        if (resultLabel != null || onReset != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              if (resultLabel != null)
                Expanded(
                  child: Text(
                    resultLabel!,
                    style: text.bodySmall?.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                )
              else
                const Spacer(),
              if (onReset != null)
                TextButton.icon(
                  onPressed: onReset,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.filter_alt_off_outlined, size: 15),
                  label: const Text('Reset filter'),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _SortButton extends StatelessWidget {
  const _SortButton({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.sort_rounded, size: 16, color: AppColors.teal),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: AppColors.forest,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.expand_more_rounded, size: 18),
        ],
      ),
    );
  }
}

/// Bundel pilihan status stok untuk [StockFilterBar] + fungsi pembantu.
///
/// `Semua` disisipkan di awal sebagai chip netral agar pengguna mudah
/// mengembalikan filter status.
class StockStatusFilters {
  static const String allValue = '__all__';

  static List<KkChoice> build({
    required String allLabel,
    int? allCount,
    required Map<StockStatus, int> counts,
  }) {
    return <KkChoice>[
      KkChoice(value: allValue, label: allLabel, count: allCount),
      for (final StockStatus status in StockStatus.values)
        KkChoice(
          value: status.name,
          label: status.label,
          count: counts[status],
          leading: _StatusDot(status: status),
        ),
    ];
  }

  static Set<String> selected(StockStatus? status) =>
      <String>{status?.name ?? allValue};
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.status});

  final StockStatus status;

  @override
  Widget build(BuildContext context) {
    final Color color = switch (status) {
      StockStatus.aman => AppColors.teal,
      StockStatus.menipis => const Color(0xFFB88A00),
      StockStatus.habis => AppColors.danger,
    };
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
