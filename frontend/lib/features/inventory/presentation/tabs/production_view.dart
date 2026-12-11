import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/kk_card.dart';
import '../../../../core/widgets/kk_filter_chips.dart';
import '../../../../core/widgets/kk_section_header.dart';
import '../../../../core/widgets/kk_status_chip.dart';
import '../../../dashboard/domain/dashboard_data.dart';
import '../../application/inventory_controller.dart';
import '../monitoring_styles.dart';

/// Tab Monitoring Produksi: daftar batch + pesanan custom.
class ProductionView extends StatefulWidget {
  const ProductionView({super.key, required this.controller});

  final InventoryController controller;

  @override
  State<ProductionView> createState() => _ProductionViewState();
}

class _ProductionViewState extends State<ProductionView> {
  ProductionStatus? _statusFilter;

  @override
  Widget build(BuildContext context) {
    final List<ProductionBatch> all =
        widget.controller.snapshot?.production ?? const <ProductionBatch>[];
    final List<ProductionBatch> batches = all.where((b) {
      return _statusFilter == null || b.status == _statusFilter;
    }).toList()..sort((a, b) => b.startedAt.compareTo(a.startedAt));

    final List<CustomOrder> orders =
        [...(widget.controller.snapshot?.orders ?? const <CustomOrder>[])]
          ..sort((a, b) => a.deadline.compareTo(b.deadline));

    final int running =
        all.where((b) => b.status == ProductionStatus.dikerjakan).length;
    final int unitsTarget = all.fold(0, (sum, b) => sum + b.target);
    final int unitsDone = all.fold(0, (sum, b) => sum + b.completed);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KkCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KkSectionHeader(
                title: 'Batch Produksi',
                subtitle: '${batches.length} batch ditampilkan',
                dense: true,
                trailing: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.end,
                  children: [
                    KkStatusChip(
                      label: '$running berjalan',
                      tone: KkChipTone.teal,
                      icon: Icons.precision_manufacturing_outlined,
                    ),
                    KkStatusChip(
                      label: '$unitsDone/$unitsTarget pcs',
                      tone: KkChipTone.lime,
                      icon: Icons.layers_outlined,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              KkFilterChips(
                choices: <KkChoice>[
                  KkChoice(
                    value: 'all',
                    label: 'Semua',
                    count: all.length,
                  ),
                  for (final ProductionStatus status in ProductionStatus.values)
                    KkChoice(
                      value: status.name,
                      label: status.label,
                      icon: MonitoringStyles.productionIcon(status),
                      count: all.where((b) => b.status == status).length,
                    ),
                ],
                selected: <String>{_statusFilter?.name ?? 'all'},
                onChanged: (choice) {
                  setState(() {
                    _statusFilter = choice.value == 'all'
                        ? null
                        : ProductionStatus.values.byName(choice.value);
                  });
                },
              ),
              const Divider(height: AppSpacing.lg + 4),
              if (batches.isEmpty)
                const EmptyState(
                  icon: Icons.inbox_outlined,
                  title: 'Tidak ada batch',
                  message: 'Belum ada batch produksi dengan status ini.',
                )
              else
                for (int i = 0; i < batches.length; i++) ...[
                  _BatchCard(batch: batches[i], today: widget.controller.today),
                  if (i != batches.length - 1) const SizedBox(height: AppSpacing.sm),
                ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        KkCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KkSectionHeader(
                title: 'Pesanan Custom',
                subtitle: '${orders.length} pesanan',
                dense: true,
              ),
              const SizedBox(height: AppSpacing.md),
              if (orders.isEmpty)
                const EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'Belum ada pesanan custom',
                  compact: true,
                )
              else
                for (int i = 0; i < orders.length; i++) ...[
                  _OrderCard(
                    order: orders[i],
                    today: widget.controller.today,
                  ),
                  if (i != orders.length - 1)
                    const Divider(height: AppSpacing.lg),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

class _BatchCard extends StatelessWidget {
  const _BatchCard({required this.batch, required this.today});

  final ProductionBatch batch;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ProductionStatus status = batch.status;
    final bool planned = status == ProductionStatus.direncanakan;
    final bool cancelled = status == ProductionStatus.dibatalkan;
    final bool done = status == ProductionStatus.selesai;
    final double progress = planned ? 0 : batch.progress;
    final String daysRunning = cancelled || done
        ? '—'
        : '${today.difference(batch.startedAt).inDays} hari';

    final Color barColor = switch (status) {
      ProductionStatus.dikerjakan => AppColors.teal,
      ProductionStatus.selesai => AppColors.teal,
      ProductionStatus.direncanakan => AppColors.forest.withValues(alpha: 0.22),
      ProductionStatus.dibatalkan => AppColors.danger.withValues(alpha: 0.5),
    };

    final String progressLabel = switch (status) {
      ProductionStatus.direncanakan => 'Menunggu dimulai',
      ProductionStatus.dikerjakan =>
        '${DateFormatter.percent(batch.progress)} selesai',
      ProductionStatus.selesai => 'Selesai',
      ProductionStatus.dibatalkan => 'Dibatalkan',
    };

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: AppColors.sage.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(AppRadius.input + 2),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: cancelled || done
                      ? AppColors.forest.withValues(alpha: 0.06)
                      : AppColors.teal.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  MonitoringStyles.productionIcon(status),
                  size: 18,
                  color: cancelled
                      ? AppColors.danger
                      : done
                      ? AppColors.forest.withValues(alpha: 0.6)
                      : AppColors.teal,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      batch.productName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '${batch.id} · mulai ${DateFormatter.dateShort(batch.startedAt)}',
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
              KkStatusChip(
                label: status.label,
                tone: MonitoringStyles.productionTone(status),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _MiniFact(
                  label: 'Target',
                  value: '${batch.target} pcs',
                ),
              ),
              Expanded(
                child: _MiniFact(
                  label: 'Selesai',
                  value: '${batch.completed} pcs',
                ),
              ),
              Expanded(
                child: _MiniFact(
                  label: 'Durasi',
                  value: daysRunning,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: AppColors.forest.withValues(alpha: 0.07),
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: Text(
                  progressLabel,
                  style: text.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 11,
                  ),
                ),
              ),
              if (!cancelled && !planned && !done)
                Text(
                  '${batch.remaining} pcs tersisa',
                  style: text.bodySmall?.copyWith(
                    color: AppColors.forest,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniFact extends StatelessWidget {
  const _MiniFact({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: text.bodySmall?.copyWith(
            color: AppColors.textMuted,
            fontSize: 10.5,
          ),
        ),
        Text(
          value,
          style: text.labelMedium?.copyWith(
            color: AppColors.forest,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.today});

  final CustomOrder order;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final int days = order.daysUntil(today);
    final bool overdue = days < 0 && order.status != OrderStatus.selesai;
    final bool urgent = !overdue && order.isUrgent(today) &&
        order.status != OrderStatus.selesai;

    final Color dateColor = overdue || urgent
        ? AppColors.danger
        : AppColors.forest;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 54,
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            color: overdue || urgent
                ? AppColors.danger.withValues(alpha: 0.08)
                : AppColors.sage,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            children: [
              Text(
                DateFormatter.dateDayMonth(order.deadline),
                textAlign: TextAlign.center,
                style: text.labelMedium?.copyWith(
                  color: dateColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 11.5,
                ),
              ),
              Text(
                overdue || urgent ? DateFormatter.deadline(days) : 'Tenggat',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(
                  color: overdue || urgent
                      ? AppColors.danger
                      : AppColors.textMuted,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      order.customerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  KkStatusChip(
                    label: order.status.label,
                    tone: MonitoringStyles.orderTone(order.status),
                  ),
                ],
              ),
              const SizedBox(height: 1),
              Text(
                order.description,
                style: text.bodySmall?.copyWith(
                  color: AppColors.textMuted,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Text(
                    '${order.id} · ${order.quantity} pcs',
                    style: text.bodySmall?.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (overdue) ...[
                    const SizedBox(width: 6),
                    const KkStatusChip(
                      label: 'Lewat tenggat',
                      tone: KkChipTone.danger,
                      icon: Icons.error_outline_rounded,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
