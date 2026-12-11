import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/kk_status_chip.dart';
import '../../domain/dashboard_data.dart';
import '../dashboard_format.dart';

/// Kartu ringkasan produksi yang sedang berjalan dan terjadwal.
class ProductionCard extends StatelessWidget {
  const ProductionCard({super.key, required this.batches});

  final List<ProductionBatch> batches;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final List<ProductionBatch> active = batches
        .where(
          (b) =>
              b.status == ProductionStatus.dikerjakan ||
              b.status == ProductionStatus.direncanakan,
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Produksi Aktif',
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            KkStatusChip(
              label: '${active.length} batch',
              tone: KkChipTone.teal,
              icon: Icons.layers_outlined,
            ),
          ],
        ),
        if (active.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Text(
              'Belum ada produksi yang berjalan.',
              style: text.bodySmall?.copyWith(color: AppColors.textMuted),
            ),
          )
        else
          const SizedBox(height: AppSpacing.md),
        for (final ProductionBatch batch in active)
          _BatchRow(batch: batch),
      ],
    );
  }
}

class _BatchRow extends StatelessWidget {
  const _BatchRow({required this.batch});

  final ProductionBatch batch;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool planned = batch.status == ProductionStatus.direncanakan;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  batch.productName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                '${batch.completed}/${batch.target}',
                style: text.labelMedium?.copyWith(
                  color: AppColors.forest,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: batch.progress,
              minHeight: 6,
              backgroundColor: AppColors.forest.withValues(alpha: 0.07),
              valueColor: AlwaysStoppedAnimation<Color>(
                planned ? AppColors.forest.withValues(alpha: 0.25) : AppColors.teal,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Flexible(
                child: Text(
                  planned
                      ? 'Menunggu dimulai'
                      : '${DashboardFormat.percent(batch.progress)} selesai',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 11,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              const Spacer(),
              Text(
                '${batch.target - batch.completed} pcs tersisa',
                style: text.bodySmall?.copyWith(
                  color: AppColors.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
