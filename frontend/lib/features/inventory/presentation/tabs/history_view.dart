import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/day_dates.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/kk_card.dart';
import '../../../../core/widgets/kk_filter_chips.dart';
import '../../../../core/widgets/kk_section_header.dart';
import '../../../../core/widgets/kk_segmented_control.dart';
import '../../../dashboard/domain/dashboard_data.dart';
import '../../application/inventory_controller.dart';
import '../inventory_format.dart';
import '../monitoring_styles.dart';

/// Tab Riwayat Stok: filter tanggal + jenis perubahan, lalu timeline harian.
class HistoryView extends StatelessWidget {
  const HistoryView({super.key, required this.controller});

  final InventoryController controller;

  @override
  Widget build(BuildContext context) {
    final List<StockMovement> items = controller.visibleHistory;
    final DateRange range = controller.historyRange;

    // Kelompokkan per tanggal agar mudah dibaca.
    final Map<String, List<StockMovement>> groups =
        <String, List<StockMovement>>{};
    for (final StockMovement m in items) {
      final String key = DateFormatter.dateCompact(m.date);
      (groups[key] ??= <StockMovement>[]).add(m);
    }
    final List<String> groupKeys = groups.keys.toList()
      ..sort((a, b) => groups[b]!.first.date.compareTo(groups[a]!.first.date));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KkCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KkSectionHeader(
                title: 'Riwayat Stok',
                subtitle: 'Stok masuk, keluar, penjualan, dan penyesuaian',
                dense: true,
                trailing: Wrap(
                  spacing: 6,
                  children: [
                    _TotalBadge(
                      label: 'Masuk',
                      value: InventoryFormat.quantity(
                        _sum(items, increase: true),
                      ),
                      positive: true,
                    ),
                    _TotalBadge(
                      label: 'Keluar',
                      value: InventoryFormat.quantity(
                        _sum(items, increase: false),
                      ),
                      positive: false,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _RangeRow(controller: controller, range: range),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Jenis perubahan',
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: AppColors.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: KkFilterChips(
                  choices: <KkChoice>[
                    for (final StockMovementType type
                        in StockMovementType.values)
                      KkChoice(
                        value: type.name,
                        label: type.label,
                        icon: MonitoringStyles.movementIcon(type),
                      ),
                  ],
                  selected: <String>{
                    for (final StockMovementType t in controller.historyTypes)
                      t.name,
                  },
                  onChanged: (choice) {
                    controller.toggleHistoryType(
                      StockMovementType.values.byName(choice.value),
                    );
                  },
                ),
              ),
              if (controller.hasHistoryFilter) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: controller.selectAllHistoryTypes,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 30),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.filter_alt_off_outlined, size: 15),
                    label: const Text('Tampilkan semua jenis'),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (items.isEmpty)
          KkCard(
            child: const EmptyState(
              icon: Icons.history_toggle_off_rounded,
              title: 'Tidak ada riwayat',
              message:
                  'Belum ada perubahan stok pada rentang tanggal & jenis ini.',
            ),
          )
        else
          ...groupKeys.expand(
            (String key) => <Widget>[
              _DayGroup(
                title: _dayTitle(groups[key]!.first.date, controller.today),
                movements: groups[key]!,
              ),
              if (key != groupKeys.last) const SizedBox(height: AppSpacing.md),
            ],
          ),
      ],
    );
  }

  double _sum(List<StockMovement> items, {required bool increase}) {
    double total = 0;
    for (final StockMovement m in items) {
      if (increase && m.change > 0) total += m.change;
      if (!increase && m.change < 0) total += -m.change;
    }
    return total;
  }

  String _dayTitle(DateTime date, DateTime today) {
    final int diff = DayDates.daysBetween(date, today);
    final String label = DateFormatter.dayRelative(diff);
    return '$label · ${DateFormatter.dateMedium(date)}';
  }
}

class _RangeRow extends StatelessWidget {
  const _RangeRow({required this.controller, required this.range});

  final InventoryController controller;
  final DateRange range;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final String label = range.isSingleDay
        ? DateFormatter.dateMedium(range.start)
        : '${DateFormatter.dateCompact(range.start)} – '
              '${DateFormatter.dateCompact(range.end)}';

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool compact = constraints.maxWidth < 560;
        final Widget preset = compact
            ? _MobileHistoryPresets(
                selected: controller.historyPreset,
                onChanged: controller.setHistoryPreset,
              )
            : KkSegmentedControl<HistoryRangePreset>(
                selected: controller.historyPreset,
                semanticPrefix: 'Rentang',
                items: <({String label, HistoryRangePreset value})>[
                  for (final HistoryRangePreset preset
                      in HistoryRangePreset.values)
                    (label: preset.label, value: preset),
                ],
                onChanged: controller.setHistoryPreset,
              );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            preset,
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _pickRange(context),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm + 2,
                    ),
                    side: BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.calendar_today_outlined, size: 16),
                  label: Text(
                    controller.isHistoryRangeCustom ? label : 'Pilih tanggal',
                    style: text.labelMedium?.copyWith(
                      color: AppColors.forest,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (controller.isHistoryRangeCustom)
                  Text(
                    label,
                    style: text.bodySmall?.copyWith(color: AppColors.tealText),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  Future<void> _pickRange(BuildContext context) async {
    final DateTime today = controller.today;
    final DateTime latest = range.end.isAfter(today) ? range.end : today;

    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: latest,
      initialDateRange: DateTimeRange(
        start: range.start.isBefore(DateTime(2000))
            ? today.subtract(const Duration(days: 29))
            : range.start,
        end: range.end.isAfter(latest) ? today : range.end,
      ),
      helpText: 'Pilih rentang riwayat',
      saveText: 'Terapkan',
      cancelText: 'Batal',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: AppColors.forest,
              onPrimary: AppColors.white,
              secondaryContainer: AppColors.lime,
              onSecondaryContainer: AppColors.forest,
            ),
            datePickerTheme: DatePickerThemeData(
              backgroundColor: AppColors.white,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.card),
              ),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked == null) return;
    controller.setHistoryRange(DateRange(start: picked.start, end: picked.end));
  }
}

class _MobileHistoryPresets extends StatelessWidget {
  const _MobileHistoryPresets({
    required this.selected,
    required this.onChanged,
  });

  final HistoryRangePreset selected;
  final ValueChanged<HistoryRangePreset> onChanged;

  static const List<String> labels = <String>[
    'Semua',
    'Hari ini',
    '7 hari',
    '30 hari',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.sage,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Row(
        children: [
          for (int index = 0; index < HistoryRangePreset.values.length; index++)
            Expanded(
              child: _MobileHistoryPreset(
                label: labels[index],
                selected: HistoryRangePreset.values[index] == selected,
                onTap: () => onChanged(HistoryRangePreset.values[index]),
              ),
            ),
        ],
      ),
    );
  }
}

class _MobileHistoryPreset extends StatelessWidget {
  const _MobileHistoryPreset({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Rentang $label',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.forest : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: selected ? AppColors.white : AppColors.textMuted,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _TotalBadge extends StatelessWidget {
  const _TotalBadge({
    required this.label,
    required this.value,
    required this.positive,
  });

  final String label;
  final String value;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final Color color = positive ? AppColors.teal : AppColors.forest;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            positive ? Icons.south_west_rounded : Icons.north_east_rounded,
            size: 13,
            color: color,
          ),
          const SizedBox(width: 5),
          Text(
            '$label $value',
            style: text.labelMedium?.copyWith(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _DayGroup extends StatelessWidget {
  const _DayGroup({required this.title, required this.movements});

  final String title;
  final List<StockMovement> movements;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return KkCard(
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, AppSpacing.xs),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: text.labelMedium?.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
                Text(
                  '${movements.length} entri',
                  style: text.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          for (int i = 0; i < movements.length; i++) ...[
            _HistoryRow(movement: movements[i]),
            if (i != movements.length - 1)
              const Divider(height: 1, indent: 46, endIndent: AppSpacing.xs),
          ],
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.movement});

  final StockMovement movement;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final Color color = MonitoringStyles.movementColor(
      movement.type,
      increase: movement.isIncrease,
    );

    return Semantics(
      label:
          '${movement.item}, ${movement.type.label}, '
          '${InventoryFormat.signedChange(movement.change)} ${movement.unit}',
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 4,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: MonitoringStyles.movementBackground(
                  movement.type,
                  increase: movement.isIncrease,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                MonitoringStyles.movementIcon(movement.type),
                size: 17,
                color: color,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    movement.item,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    <String>[
                      movement.type.label,
                      movement.itemType.label,
                      if (movement.note != null && movement.note!.isNotEmpty)
                        movement.note!,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${InventoryFormat.signedChange(movement.change)} '
                  '${movement.unit}',
                  style: text.labelLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'sisa ${InventoryFormat.quantityWithUnit(movement.resultingStock, movement.unit)}',
                  style: text.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
