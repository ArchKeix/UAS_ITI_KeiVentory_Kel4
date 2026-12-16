import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../dashboard/domain/dashboard_data.dart';
import '../../application/inventory_controller.dart';

/// Pilihan modul Monitoring.
enum MonitoringTab {
  produk('Produk', Icons.shopping_bag_outlined),
  bahan('Bahan Baku', Icons.grass_outlined),
  riwayat('Riwayat Stok', Icons.history_rounded),
  produksi('Produksi', Icons.precision_manufacturing_outlined);

  const MonitoringTab(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Header halaman: judul, subjudul, waktu pembaruan, dan tombol muat ulang.
class MonitoringHeader extends StatelessWidget {
  const MonitoringHeader({
    super.key,
    required this.updateLabel,
    required this.onRefresh,
    this.refreshing = false,
  });

  final String updateLabel;
  final Future<void> Function() onRefresh;
  final bool refreshing;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool compact = constraints.maxWidth < 560;

        final Widget labels = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Monitoring',
              style: text.bodySmall?.copyWith(
                color: AppColors.teal,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Pemantauan Inventaris',
              style: text.headlineMedium?.copyWith(
                fontSize: compact ? 22 : 26,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.7,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Pantau stok produk, bahan baku, riwayat perubahan, dan '
              'produksi dalam satu tempat.',
              style: text.bodySmall?.copyWith(color: AppColors.textMuted),
            ),
          ],
        );

        final Widget refresh = Tooltip(
          message: 'Muat ulang data',
          child: compact
              ? IconButton(
                  onPressed: refreshing ? null : onRefresh,
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.white,
                    foregroundColor: AppColors.forest,
                    side: BorderSide(color: AppColors.border),
                    minimumSize: const Size(46, 46),
                  ),
                  icon: refreshing
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded, size: 20),
                )
              : OutlinedButton.icon(
                  onPressed: refreshing ? null : onRefresh,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    backgroundColor: AppColors.white,
                    foregroundColor: AppColors.forest,
                    side: BorderSide(color: AppColors.border),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(
                    'Muat ulang · $updateLabel',
                    style: text.labelMedium?.copyWith(
                      color: AppColors.forest,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
        );

        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      'Pemantauan Inventaris',
                      style: text.headlineMedium?.copyWith(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.7,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  refresh,
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Pantau stok produk, bahan baku, riwayat perubahan, dan '
                'produksi dalam satu tempat.',
                style: text.bodySmall?.copyWith(color: AppColors.textMuted),
              ),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: labels),
            const SizedBox(width: AppSpacing.md),
            refresh,
          ],
        );
      },
    );
  }
}

/// Baris ringkasan cepat (produk, bahan menipis, stok habis, produksi).
class MonitoringSummaryRow extends StatelessWidget {
  const MonitoringSummaryRow({
    super.key,
    required this.controller,
    required this.onSelectTab,
  });

  final InventoryController controller;
  final ValueChanged<MonitoringTab> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final InventoryController c = controller;
    final List<DashboardProduct> products =
        c.snapshot?.products ?? const <DashboardProduct>[];
    final List<DashboardMaterial> materials =
        c.snapshot?.materials ?? const <DashboardMaterial>[];
    final List<ProductionBatch> production =
        c.snapshot?.production ?? const <ProductionBatch>[];

    final int lowMaterials = materials
        .where((m) => m.status == StockStatus.menipis)
        .length;
    final int outOfStock = products
        .where((p) => p.status == StockStatus.habis)
        .length;
    final int lowProducts = products
        .where((p) => p.status == StockStatus.menipis)
        .length;
    final int running = production
        .where((b) => b.status == ProductionStatus.dikerjakan)
        .length;

    return KkSummaryGrid(
      items: <Widget>[
        _SummaryTile(
          icon: Icons.shopping_bag_outlined,
          label: 'Produk',
          value: '${products.length}',
          caption: '$lowProducts menipis · tersedia',
          onTap: () => onSelectTab(MonitoringTab.produk),
        ),
        _SummaryTile(
          icon: Icons.grass_outlined,
          label: 'Bahan Menipis',
          value: '$lowMaterials',
          caption: 'dari ${materials.length} bahan baku',
          tone: KkSummaryTone.warning,
          onTap: () => onSelectTab(MonitoringTab.bahan),
        ),
        _SummaryTile(
          icon: Icons.inventory_2_outlined,
          label: 'Produk Habis',
          value: '$outOfStock',
          caption: outOfStock == 0 ? 'Semua tersedia' : 'Perlu restock',
          tone: outOfStock == 0 ? KkSummaryTone.neutral : KkSummaryTone.danger,
          onTap: () => onSelectTab(MonitoringTab.produk),
        ),
        _SummaryTile(
          icon: Icons.precision_manufacturing_outlined,
          label: 'Produksi Berjalan',
          value: '$running',
          caption: '${production.length} batch total',
          tone: KkSummaryTone.teal,
          onTap: () => onSelectTab(MonitoringTab.produksi),
        ),
      ],
    );
  }
}

enum KkSummaryTone { neutral, teal, warning, danger }

/// Grid kartu ringkas responsif (1 → 2 → 4 kolom).
class KkSummaryGrid extends StatelessWidget {
  const KkSummaryGrid({super.key, required this.items, this.breakpoints});

  final List<Widget> items;

  /// Batas lebar (minWidth → kolom).
  final List<(double, int)>? breakpoints;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final List<(double, int)> stops =
            breakpoints ?? const <(double, int)>[(360, 2), (980, 4)];
        int columns = 1;
        for (final (double minWidth, int cols) in stops) {
          if (width >= minWidth) columns = cols;
        }

        const double gap = AppSpacing.sm;
        final double itemWidth = (width - gap * (columns - 1)) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: <Widget>[
            for (final Widget item in items)
              SizedBox(
                width: itemWidth,
                child: IntrinsicHeight(child: item),
              ),
          ],
        );
      },
    );
  }
}

class _SummaryTile extends StatefulWidget {
  const _SummaryTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.caption,
    required this.onTap,
    this.tone = KkSummaryTone.neutral,
  });

  final IconData icon;
  final String label;
  final String value;
  final String caption;
  final VoidCallback onTap;
  final KkSummaryTone tone;

  @override
  State<_SummaryTile> createState() => _SummaryTileState();
}

class _SummaryTileState extends State<_SummaryTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final (Color accent, Color iconBg) = switch (widget.tone) {
      KkSummaryTone.neutral => (
        AppColors.forest,
        AppColors.teal.withValues(alpha: 0.10),
      ),
      KkSummaryTone.teal => (
        AppColors.teal,
        AppColors.teal.withValues(alpha: 0.10),
      ),
      KkSummaryTone.warning => (
        const Color(0xFF8A6100),
        const Color(0xFFFDF2CF),
      ),
      KkSummaryTone.danger => (
        AppColors.danger,
        AppColors.danger.withValues(alpha: 0.08),
      ),
    };
    final Color iconColor = switch (widget.tone) {
      KkSummaryTone.neutral => AppColors.teal,
      KkSummaryTone.teal => AppColors.teal,
      KkSummaryTone.warning => const Color(0xFF8A6100),
      KkSummaryTone.danger => AppColors.danger,
    };

    return Semantics(
      button: true,
      label: '${widget.label}: ${widget.value}',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: _hovered ? AppColors.fieldHover : AppColors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _hovered
                    ? AppColors.teal.withValues(alpha: 0.35)
                    : AppColors.hairline,
              ),
              boxShadow: _hovered ? AppColors.softShadow : null,
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(widget.icon, size: 18, color: iconColor),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                          color: AppColors.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                      Text(
                        widget.value,
                        style: text.titleLarge?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                          height: 1.15,
                        ),
                      ),
                      Text(
                        widget.caption,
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
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: _hovered
                      ? AppColors.teal
                      : AppColors.forest.withValues(alpha: 0.22),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Navigasi modul Monitoring: segmented pada lebar ≥ 720, scrollable di ponsel.
class MonitoringTabBar extends StatelessWidget {
  const MonitoringTabBar({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final MonitoringTab selected;
  final ValueChanged<MonitoringTab> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.hairline),
        boxShadow: AppColors.softShadow,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Row(
            children: [
              for (final MonitoringTab tab in MonitoringTab.values)
                Expanded(
                  child: _TabButton(
                    tab: tab,
                    selected: tab == selected,
                    onTap: () => onChanged(tab),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final MonitoringTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Modul ${tab.label}',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: selected ? AppColors.lime : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                tab.icon,
                size: 17,
                color: selected ? AppColors.forest : AppColors.textMuted,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  tab.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: text.labelLarge?.copyWith(
                    color: selected ? AppColors.white : AppColors.forest,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
