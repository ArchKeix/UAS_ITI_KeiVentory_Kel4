import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../application/dashboard_controller.dart';
import '../../domain/dashboard_data.dart';
import '../dashboard_format.dart';

/// Grafik tren penjualan sederhana (garis + area lembut) tanpa dependency
/// paket grafik.
///
/// Mendukung pilihan rentang 7/30 hari dan tooltip saat kursor melewati titik.
class SalesTrendChart extends StatefulWidget {
  const SalesTrendChart({
    super.key,
    required this.points,
    required this.range,
    required this.onRangeChanged,
  });

  final List<SalesPoint> points;
  final DashboardRange range;
  final ValueChanged<DashboardRange> onRangeChanged;

  @override
  State<SalesTrendChart> createState() => _SalesTrendChartState();
}

class _SalesTrendChartState extends State<SalesTrendChart> {
  int? _activeIndex;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final List<SalesPoint> points = widget.points;
    final int totalRevenue = points.fold(0, (s, p) => s + p.revenue);
    final int totalUnits = points.fold(0, (s, p) => s + p.units);
    final int peak = points.isEmpty
        ? 0
        : points.map((p) => p.revenue).reduce(math.max);
    final int activeIndex = _activeIndex ?? _lastIndex(points);
    final SalesPoint? active = points.isEmpty ? null : points[activeIndex];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tren Penjualan',
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Pendapatan ${widget.range.label} terakhir',
                    style: text.bodySmall?.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            _RangeSwitch(
              value: widget.range,
              onChanged: widget.onRangeChanged,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Wrap(
          spacing: AppSpacing.xl,
          runSpacing: AppSpacing.sm,
          children: [
            _Summary(
              label: 'Total',
              value: DashboardFormat.rupiahCompact(totalRevenue),
            ),
            _Summary(
              label: 'Terjual',
              value: '${DashboardFormat.number(totalUnits)} pcs',
            ),
            _Summary(
              label: 'Tertinggi',
              value: DashboardFormat.rupiahCompact(peak),
            ),
          ],
        ),
        if (active != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${DashboardFormat.dateShort(active.date)} · '
            '${DashboardFormat.number(active.units)} pcs · '
            '${DashboardFormat.rupiah(active.revenue)}',
            style: text.bodySmall?.copyWith(
              color: AppColors.teal,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: 208,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return MouseRegion(
                onHover: (event) => _handleHover(
                  event.localPosition.dx,
                  constraints.maxWidth,
                  points.length,
                ),
                onExit: (_) => setState(() => _activeIndex = null),
                child: CustomPaint(
                  painter: _TrendPainter(
                    points: points,
                    activeIndex: points.isEmpty ? null : activeIndex,
                  ),
                  size: Size.infinite,
                ),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        _AxisLabels(points: points),
      ],
    );
  }

  void _handleHover(double dx, double width, int count) {
    if (count == 0 || width <= 0) return;
    final double left = _chartPadding.left;
    final double right = _chartPadding.right;
    final double plot = width - left - right;
    if (plot <= 0) return;
    final double ratio = ((dx - left) / plot).clamp(0.0, 1.0);
    final int index = count == 1 ? 0 : (ratio * (count - 1)).round();
    if (index != _activeIndex) setState(() => _activeIndex = index);
  }

  int _lastIndex(List<SalesPoint> points) {
    if (points.isEmpty) return 0;
    // Untuk 7 hari soroti hari terakhir; untuk 30 hari soroti nilai tertinggi.
    if (widget.range == DashboardRange.thirtyDays) {
      int best = 0;
      for (int i = 1; i < points.length; i++) {
        if (points[i].revenue > points[best].revenue) best = i;
      }
      return best;
    }
    return points.length - 1;
  }
}

/// Padding area grafik (ruang untuk label sumbu).
const EdgeInsets _chartPadding = EdgeInsets.fromLTRB(6, 14, 6, 10);

class _TrendPainter extends CustomPainter {
  _TrendPainter({required this.points, required this.activeIndex});

  final List<SalesPoint> points;
  final int? activeIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.width <= 0 || size.height <= 0) return;

    final Rect plot = Rect.fromLTRB(
      _chartPadding.left,
      _chartPadding.top,
      size.width - _chartPadding.right,
      size.height - _chartPadding.bottom,
    );

    _paintGrid(canvas, plot);

    final int maxRevenue = math.max(
      1,
      points.map((p) => p.revenue).reduce(math.max),
    );
    final List<Offset> offsets = <Offset>[
      for (int i = 0; i < points.length; i++)
        Offset(
          points.length == 1
              ? plot.center.dx
              : plot.left + plot.width * (i / (points.length - 1)),
          plot.bottom - plot.height * (points[i].revenue / maxRevenue) * 0.94,
        ),
    ];

    _paintArea(canvas, plot, offsets);
    _paintLine(canvas, offsets);
    _paintTooltip(canvas, size, plot, offsets);
  }

  void _paintGrid(Canvas canvas, Rect plot) {
    final Paint grid = Paint()
      ..color = AppColors.forest.withValues(alpha: 0.07)
      ..strokeWidth = 1;
    for (int i = 0; i <= 3; i++) {
      final double y = plot.top + plot.height * (i / 3);
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
    }
  }

  void _paintArea(Canvas canvas, Rect plot, List<Offset> offsets) {
    final Path area = Path()
      ..moveTo(offsets.first.dx, plot.bottom)
      ..lineTo(offsets.first.dx, offsets.first.dy);
    for (int i = 1; i < offsets.length; i++) {
      final Offset prev = offsets[i - 1];
      final Offset curr = offsets[i];
      final double midX = (prev.dx + curr.dx) / 2;
      area.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
    }
    area
      ..lineTo(offsets.last.dx, plot.bottom)
      ..close();

    final Paint fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          AppColors.teal.withValues(alpha: 0.24),
          AppColors.teal.withValues(alpha: 0.02),
        ],
      ).createShader(plot);
    canvas.drawPath(area, fill);
  }

  void _paintLine(Canvas canvas, List<Offset> offsets) {
    final Path line = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (int i = 1; i < offsets.length; i++) {
      final Offset prev = offsets[i - 1];
      final Offset curr = offsets[i];
      final double midX = (prev.dx + curr.dx) / 2;
      line.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
    }

    final Paint stroke = Paint()
      ..color = AppColors.teal
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(line, stroke);
  }

  void _paintTooltip(
    Canvas canvas,
    Size size,
    Rect plot,
    List<Offset> offsets,
  ) {
    final int? index = activeIndex;
    if (index == null || index < 0 || index >= offsets.length) return;
    final Offset point = offsets[index];

    final Paint guide = Paint()
      ..color = AppColors.teal.withValues(alpha: 0.28)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(point.dx, plot.top),
      Offset(point.dx, plot.bottom),
      guide,
    );

    canvas.drawCircle(point, 7, Paint()..color = AppColors.white);
    canvas.drawCircle(
      point,
      4.2,
      Paint()..color = AppColors.forest,
    );
  }

  @override
  bool shouldRepaint(_TrendPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.activeIndex != activeIndex;
  }
}

class _AxisLabels extends StatelessWidget {
  const _AxisLabels({required this.points});

  final List<SalesPoint> points;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const SizedBox.shrink();
    final TextTheme text = Theme.of(context).textTheme;
    final TextStyle? style = text.bodySmall?.copyWith(
      color: AppColors.textMuted,
      fontSize: 11,
    );

    // Tampilkan maksimal 6 label agar tidak berdesakan pada 30 hari.
    final int step = math.max(1, (points.length / 6).ceil());
    final List<Widget> labels = <Widget>[];
    for (int i = 0; i < points.length; i += step) {
      labels.add(
        Text(DashboardFormat.dateDayMonth(points[i].date), style: style),
      );
    }
    if ((points.length - 1) % step != 0) {
      labels.add(
        Text(
          DashboardFormat.dateDayMonth(points.last.date),
          style: style,
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(
        left: _chartPadding.left,
        right: _chartPadding.right,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          for (final Widget label in labels)
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: label,
              ),
            ),
        ],
      ),
    );
  }
}

class _RangeSwitch extends StatelessWidget {
  const _RangeSwitch({required this.value, required this.onChanged});

  final DashboardRange value;
  final ValueChanged<DashboardRange> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.sage,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final DashboardRange range in DashboardRange.values)
            _RangeButton(
              label: range.label,
              selected: range == value,
              onTap: () => onChanged(range),
            ),
        ],
      ),
    );
  }
}

class _RangeButton extends StatelessWidget {
  const _RangeButton({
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
      label: 'Tren $label',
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

class _Summary extends StatelessWidget {
  const _Summary({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: text.bodySmall?.copyWith(
            color: AppColors.textMuted,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          value,
          style: text.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ],
    );
  }
}
