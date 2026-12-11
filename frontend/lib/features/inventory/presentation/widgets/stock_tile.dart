import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/kk_meter_bar.dart';
import '../../../../core/widgets/kk_status_chip.dart';
import '../../../dashboard/domain/dashboard_data.dart';
import '../monitoring_styles.dart';

/// Baris stok yang dipakai bersama oleh Produk dan Bahan Baku.
///
/// Menampilkan nama, keterangan, stok / batas minimum, meter, dan chip status.
class StockTile extends StatefulWidget {
  const StockTile({
    super.key,
    required this.name,
    required this.subtitle,
    required this.stockLabel,
    required this.minLabel,
    required this.status,
    required this.fillRatio,
    required this.icon,
    required this.onTap,
    this.selected = false,
  });

  final String name;
  final String subtitle;
  final String stockLabel;
  final String minLabel;
  final StockStatus status;
  final double fillRatio;
  final IconData icon;
  final VoidCallback onTap;
  final bool selected;

  @override
  State<StockTile> createState() => _StockTileState();
}

class _StockTileState extends State<StockTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final StockStatus status = widget.status;
    final bool active = widget.selected || _hovered;

    return Semantics(
      button: true,
      selected: widget.selected,
      label:
          '${widget.name}, stok ${widget.stockLabel}, status ${status.label}',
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
            padding: const EdgeInsets.all(AppSpacing.sm + 2),
            decoration: BoxDecoration(
              color: widget.selected
                  ? AppColors.lime.withValues(alpha: 0.16)
                  : _hovered
                  ? AppColors.fieldHover
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.input + 2),
              border: Border.all(
                color: widget.selected
                    ? AppColors.forest.withValues(alpha: 0.30)
                    : Colors.transparent,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: MonitoringStyles.stockIconBackground(status),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    widget.icon,
                    size: 20,
                    color: MonitoringStyles.stockIconColor(status),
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
                              widget.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.forest,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          KkStatusChip(
                            label: status.label,
                            tone: MonitoringStyles.stockTone(status),
                          ),
                        ],
                      ),
                      const SizedBox(height: 1),
                      Text(
                        widget.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            widget.stockLabel,
                            style: text.labelMedium?.copyWith(
                              color: AppColors.forest,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Container(
                            width: 3,
                            height: 3,
                            margin: const EdgeInsets.symmetric(
                              horizontal: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.textMuted,
                              shape: BoxShape.circle,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              'min. ${widget.minLabel}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(
                                color: AppColors.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: active
                                ? AppColors.teal
                                : AppColors.forest.withValues(alpha: 0.28),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      KkMeterBar(
                        ratio: widget.fillRatio,
                        color: MonitoringStyles.stockMeterColor(status),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
