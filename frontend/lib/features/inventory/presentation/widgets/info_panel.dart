import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../dashboard/domain/dashboard_data.dart';
import '../inventory_format.dart';
import '../monitoring_styles.dart';

/// Panel informasi read-only: beberapa baris label–nilai + bagian kustom.
class InfoPanel extends StatelessWidget {
  const InfoPanel({
    super.key,
    required this.title,
    required this.icon,
    this.rows = const <InfoRow>[],
    this.sections = const <Widget>[],
  });

  final String title;
  final IconData icon;
  final List<InfoRow> rows;

  /// Bagian tambahan (mis. riwayat singkat, daftar batch).
  final List<Widget> sections;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: AppColors.teal),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: text.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        if (rows.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          for (final InfoRow row in rows) ...[
            _InfoRowView(row: row),
            if (row != rows.last) const SizedBox(height: 7),
          ],
        ],
        for (final Widget section in sections) ...[
          const SizedBox(height: AppSpacing.md),
          section,
        ],
      ],
    );
  }
}

/// Satu baris label–nilai untuk [InfoPanel].
class InfoRow {
  const InfoRow({
    required this.label,
    required this.value,
    this.trailing,
    this.emphasis = false,
    this.muted = false,
  });

  final String label;
  final String value;
  final Widget? trailing;
  final bool emphasis;
  final bool muted;
}

class _InfoRowView extends StatelessWidget {
  const _InfoRowView({required this.row});

  final InfoRow row;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 118,
          child: Text(
            row.label,
            style: text.bodySmall?.copyWith(
              color: AppColors.textMuted,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            row.value,
            style: text.bodySmall?.copyWith(
              color: row.muted
                  ? AppColors.textMuted
                  : row.emphasis
                  ? AppColors.forest
                  : AppColors.forest.withValues(alpha: 0.86),
              fontSize: 12.5,
              fontWeight: row.emphasis ? FontWeight.w700 : FontWeight.w500,
              height: 1.4,
            ),
          ),
        ),
        if (row.trailing != null) ...[
          const SizedBox(width: 6),
          row.trailing!,
        ],
      ],
    );
  }
}

/// Sorotan angka besar di panel detail (mis. stok saat ini).
class HighlightMetric extends StatelessWidget {
  const HighlightMetric({
    super.key,
    required this.label,
    required this.value,
    this.unit,
    this.caption,
    this.color = AppColors.forest,
    this.icon,
  });

  final String label;
  final String value;
  final String? unit;
  final String? caption;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: color.withValues(alpha: 0.14)),
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: color),
            const SizedBox(width: AppSpacing.sm),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: text.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 11.5,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: value,
                          style: text.titleLarge?.copyWith(
                            color: color,
                            fontWeight: FontWeight.w800,
                            fontSize: 24,
                            letterSpacing: -0.6,
                          ),
                        ),
                        if (unit != null)
                          TextSpan(
                            text: ' $unit',
                            style: text.bodySmall?.copyWith(
                              color: AppColors.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (caption != null)
                  Text(
                    caption!,
                    style: text.bodySmall?.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 11.5,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu baris riwayat perubahan stok kompak (dipakai di panel detail produk /
/// bahan dan di daftar Riwayat Stok).
class MovementLine extends StatelessWidget {
  const MovementLine({
    super.key,
    required this.movement,
    this.showItem = false,
    this.showDate = true,
  });

  final StockMovement movement;
  final bool showItem;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final Color color = MonitoringStyles.movementColor(
      movement.type,
      increase: movement.isIncrease,
    );

    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: MonitoringStyles.movementBackground(
              movement.type,
              increase: movement.isIncrease,
            ),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(
            MonitoringStyles.movementIcon(movement.type),
            size: 15,
            color: color,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                showItem ? movement.item : movement.type.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
              Text(
                <String>[
                  if (showItem) movement.type.label,
                  if (showDate) InventoryFormatMovement.dateLabel(movement),
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(
                  color: AppColors.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Text(
          InventoryFormat.signedChange(movement.change),
          style: text.labelMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.w800,
            fontSize: 12.5,
          ),
        ),
      ],
    );
  }
}

/// Helper label tanggal untuk riwayat (dipisah agar tidak mengotori UI).
abstract final class InventoryFormatMovement {
  static String dateLabel(StockMovement movement) =>
      InventoryFormat.dateShort(movement.date);
}
