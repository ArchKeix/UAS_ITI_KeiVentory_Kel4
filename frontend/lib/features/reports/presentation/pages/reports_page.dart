import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/kk_card.dart';
import '../../../../core/widgets/kk_segmented_control.dart';
import '../../../../core/widgets/kk_status_chip.dart';
import '../../../inventory/domain/inventory_snapshot.dart';
import '../../../inventory/domain/inventory_stock.dart';
import '../../../inventory/presentation/inventory_scope.dart';
import '../../../dashboard/presentation/dashboard_format.dart';
import '../../application/reports_controller.dart';
import '../../data/reports_repository.dart';
import '../../export/report_exporter.dart';

/// Modul laporan yang ditampilkan sebagai tab.
enum ReportTab {
  stok('Stok', Icons.inventory_2_outlined),
  penjualan('Penjualan', Icons.point_of_sale_outlined),
  bahan('Bahan Baku', Icons.category_outlined),
  produksi('Produksi', Icons.precision_manufacturing_outlined);

  const ReportTab(this.label, this.icon);

  final String label;
  final IconData icon;
}

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key, this.repository, this.writer});

  /// Dapat diinjeksi pada pengujian; default mengikuti `API_BASE_URL`
  /// (backend) atau perhitungan dari snapshot lokal.
  final ReportsRepository? repository;

  /// Penulis berkas ekspor; dapat diganti saat pengujian.
  final ReportFileWriter? writer;

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  ReportsController? _controller;
  InventorySnapshot? _snapshot;
  ReportTab _tab = ReportTab.stok;
  bool _exporting = false;

  ReportFileWriter get _writer =>
      widget.writer ?? const AppDocumentsReportWriter();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final InventorySnapshot? snapshot = InventoryScope.watch(context).snapshot;
    if (snapshot == null || identical(snapshot, _snapshot)) return;
    _controller?.dispose();
    _snapshot = snapshot;
    _controller = ReportsController(
      snapshot: snapshot,
      repository: widget.repository ?? defaultReportsRepository(),
    )..load();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ReportsController? controller = _controller;
    if (controller == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.teal),
      );
    }
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final bool wide = constraints.maxWidth >= 760;
          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: wide ? 32 : 16,
              vertical: wide ? 28 : 20,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1160),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _ReportHeader(
                      onRefresh: controller.isRemote ? controller.load : null,
                      onExport: _exporting
                          ? null
                          : () => _openExportSheet(context),
                      exporting: _exporting,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _PeriodBar(controller: controller),
                    const SizedBox(height: AppSpacing.md),
                    _ReportTabBar(
                      selected: _tab,
                      onChanged: (ReportTab tab) => setState(() => _tab = tab),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    if (controller.status == ReportsStatus.error)
                      _ErrorCard(
                        message:
                            controller.errorMessage ?? 'Laporan gagal dimuat.',
                        onRetry: controller.load,
                      )
                    else if (controller.isLoading)
                      const Padding(
                        padding: EdgeInsets.all(AppSpacing.xxl),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.teal,
                          ),
                        ),
                      )
                    else
                      switch (_tab) {
                        ReportTab.stok => _StockReport(controller: controller),
                        ReportTab.penjualan => _SalesReport(
                          controller: controller,
                        ),
                        ReportTab.bahan => _MaterialReport(
                          controller: controller,
                        ),
                        ReportTab.produksi => _ProductionReport(
                          controller: controller,
                        ),
                      },
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openExportSheet(BuildContext context) async {
    final ReportsController? controller = _controller;
    if (controller == null) return;
    final String? choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              title: const Text('Menyiapkan laporan'),
              subtitle: Text(
                'Periode ${DashboardFormat.dateShort(controller.rangeStart)}'
                ' - ${DashboardFormat.dateShort(controller.rangeEnd)}'
                '${controller.isRemote ? '' : ' (data lokal)'}',
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.table_view_outlined),
              title: const Text('CSV'),
              subtitle: const Text(
                'Empat berkas: stok, penjualan, bahan baku, produksi',
              ),
              onTap: () => Navigator.of(sheetContext).pop('csv'),
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('PDF'),
              subtitle: const Text(
                'Ringkasan dan seluruh tabel dalam satu berkas',
              ),
              onTap: () => Navigator.of(sheetContext).pop('pdf'),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
    if (choice == null) return;
    await _runExport(choice);
  }

  Future<void> _runExport(String kind) async {
    final ReportsController? controller = _controller;
    if (controller == null || _exporting) return;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    setState(() => _exporting = true);
    try {
      final ReportExportResult result = kind == 'pdf'
          ? await exportPdfReport(controller: controller, writer: _writer)
          : await exportCsvReport(controller: controller, writer: _writer);
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            result.count == 1
                ? 'PDF disimpan: ${result.fileNames}'
                : 'CSV disimpan (${result.count} berkas) di ${result.folder}',
          ),
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('Ekspor gagal: $error')));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }
}

/* ------------------------------------------------------------------------- */
/* Kepala halaman & kontrol                                                  */
/* ------------------------------------------------------------------------- */

class _ReportHeader extends StatelessWidget {
  const _ReportHeader({
    required this.onRefresh,
    required this.onExport,
    required this.exporting,
  });

  final Future<void> Function()? onRefresh;
  final VoidCallback? onExport;
  final bool exporting;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    final Widget labels = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Laporan',
          style: text.bodySmall?.copyWith(
            color: AppColors.teal,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Laporan Inventaris',
          style: text.headlineMedium?.copyWith(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.7,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Ringkasan stok, penjualan, bahan baku, dan produksi',
          style: text.bodySmall?.copyWith(color: AppColors.textMuted),
        ),
      ],
    );

    final Widget actions = Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        if (onRefresh != null)
          IconButton(
            tooltip: 'Muat ulang laporan',
            onPressed: () => onRefresh!(),
            style: IconButton.styleFrom(
              backgroundColor: AppColors.white,
              foregroundColor: AppColors.forest,
              side: BorderSide(color: AppColors.border),
              minimumSize: const Size(44, 44),
            ),
            icon: const Icon(Icons.refresh_rounded, size: 20),
          ),
        OutlinedButton.icon(
          onPressed: onExport,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 44),
            backgroundColor: AppColors.white,
            foregroundColor: AppColors.forest,
            side: BorderSide(color: AppColors.border),
          ),
          icon: exporting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.teal,
                  ),
                )
              : const Icon(Icons.file_download_outlined, size: 18),
          label: Text(exporting ? 'Menyiapkan...' : 'Ekspor'),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 620) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              labels,
              const SizedBox(height: AppSpacing.sm),
              actions,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(child: labels),
            const SizedBox(width: AppSpacing.md),
            actions,
          ],
        );
      },
    );
  }
}

/// Periode laporan yang berlaku untuk seluruh tab.
class _PeriodBar extends StatelessWidget {
  const _PeriodBar({required this.controller});

  final ReportsController controller;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return KkCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final Widget selector = KkSegmentedControl<ReportPeriod>(
            items: <({String label, ReportPeriod value})>[
              for (final ReportPeriod period in ReportPeriod.values)
                (label: period.label, value: period),
            ],
            selected: controller.period,
            onChanged: controller.setPeriod,
            semanticPrefix: 'Periode',
          );
          final Widget range = Text(
            '${DashboardFormat.dateShort(controller.rangeStart)} – '
            '${DashboardFormat.dateShort(controller.rangeEnd)}',
            style: text.bodySmall?.copyWith(color: AppColors.textMuted),
          );

          if (constraints.maxWidth < 560) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                selector,
                const SizedBox(height: AppSpacing.xs),
                range,
              ],
            );
          }
          return Row(
            children: <Widget>[
              Icon(Icons.date_range_outlined, size: 18, color: AppColors.teal),
              const SizedBox(width: AppSpacing.sm),
              selector,
              const Spacer(),
              range,
            ],
          );
        },
      ),
    );
  }
}

class _ReportTabBar extends StatelessWidget {
  const _ReportTabBar({required this.selected, required this.onChanged});

  final ReportTab selected;
  final ValueChanged<ReportTab> onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 760) {
          return Column(
            children: [
              _MobileReportTabCard(
                tabs: const [ReportTab.stok, ReportTab.penjualan],
                selected: selected,
                onChanged: onChanged,
              ),
              const SizedBox(height: AppSpacing.sm),
              _MobileReportTabCard(
                tabs: const [ReportTab.bahan, ReportTab.produksi],
                selected: selected,
                onChanged: onChanged,
              ),
            ],
          );
        }

        return Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.hairline),
            boxShadow: AppColors.softShadow,
          ),
          child: Row(
            children: <Widget>[
              for (final ReportTab tab in ReportTab.values)
                _ReportTabButton(
                  tab: tab,
                  selected: tab == selected,
                  onTap: () => onChanged(tab),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _MobileReportTabCard extends StatelessWidget {
  const _MobileReportTabCard({
    required this.tabs,
    required this.selected,
    required this.onChanged,
  });

  final List<ReportTab> tabs;
  final ReportTab selected;
  final ValueChanged<ReportTab> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.hairline),
        boxShadow: AppColors.softShadow,
      ),
      child: Row(
        children: [
          for (final ReportTab tab in tabs)
            Expanded(
              child: _ReportTabButton(
                tab: tab,
                selected: tab == selected,
                onTap: () => onChanged(tab),
                compact: true,
              ),
            ),
        ],
      ),
    );
  }
}

class _ReportTabButton extends StatelessWidget {
  const _ReportTabButton({
    required this.tab,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final ReportTab tab;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Laporan ${tab.label}',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            color: selected ? AppColors.lime : Colors.transparent,
            borderRadius: BorderRadius.circular(compact ? 11 : 12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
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
                    color: AppColors.forest,
                    fontSize: compact ? 12.5 : 13.5,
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

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => KkCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.danger.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.cloud_off_rounded,
                color: AppColors.danger,
                size: 20,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Laporan gagal dimuat',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    message,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () => onRetry(),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Coba lagi'),
          ),
        ),
      ],
    ),
  );
}

/* ------------------------------------------------------------------------- */
/* Komponen bersama                                                          */
/* ------------------------------------------------------------------------- */

/// Grid kartu ringkas: 1 kolom di ponsel, 2 di tablet, 4 di desktop.
class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        int columns = 1;
        if (width >= 980) {
          columns = children.length.clamp(1, 4);
        } else if (width >= 560) {
          columns = children.length.clamp(1, 2);
        }
        const double gap = AppSpacing.md;
        final double itemWidth = (width - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: <Widget>[
            for (final Widget child in children)
              SizedBox(
                width: itemWidth,
                child: IntrinsicHeight(child: child),
              ),
          ],
        );
      },
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.icon,
    this.accent = AppColors.teal,
    this.caption,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return KkCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: accent, size: 18),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    label,
                    style: text.bodySmall?.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: text.titleLarge?.copyWith(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
          ),
          if (caption != null) ...[
            const SizedBox(height: 2),
            Text(
              caption!,
              style: text.bodySmall?.copyWith(
                color: AppColors.textMuted,
                fontSize: 11.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Daftar batang horizontal yang aman di layar sempit (tanpa lebar tetap).
class _BarList extends StatelessWidget {
  const _BarList({required this.entries});

  final List<MapEntry<String, int>> entries;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    if (entries.isEmpty) {
      return Text(
        'Belum ada data pada periode ini.',
        style: text.bodySmall?.copyWith(color: AppColors.textMuted),
      );
    }
    final int max = entries
        .map((entry) => entry.value)
        .fold(0, (a, b) => a > b ? a : b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < entries.length; i++) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        entries[i].key,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      '${entries[i].value} pcs',
                      style: text.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: LinearProgressIndicator(
                    value: max == 0 ? 0 : entries[i].value / max,
                    minHeight: 8,
                    backgroundColor: AppColors.sage,
                    color: AppColors.teal,
                  ),
                ),
              ],
            ),
          ),
          if (i != entries.length - 1)
            const Divider(height: AppSpacing.md, color: Colors.transparent),
        ],
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return KkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            title,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: text.bodySmall?.copyWith(color: AppColors.textMuted),
          ),
          const SizedBox(height: AppSpacing.md),
          child,
        ],
      ),
    );
  }
}

/* ------------------------------------------------------------------------- */
/* Tab Stok                                                                  */
/* ------------------------------------------------------------------------- */

class _StockReport extends StatelessWidget {
  const _StockReport({required this.controller});

  final ReportsController controller;

  @override
  Widget build(BuildContext context) {
    final int attention =
        controller.attentionProducts.length +
        controller.attentionMaterials.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _MetricGrid(
          children: <Widget>[
            _Metric(
              label: 'Total stok produk',
              value: '${controller.totalProductStock} pcs',
              icon: Icons.shopping_bag_outlined,
              caption: 'Produk jadi siap dijual',
            ),
            _Metric(
              label: 'Total stok bahan',
              value: DashboardFormat.quantity(controller.totalMaterialStock),
              icon: Icons.category_outlined,
              caption: 'Gabungan seluruh satuan',
            ),
            _Metric(
              label: 'Perlu perhatian',
              value: '$attention item',
              icon: Icons.warning_amber_rounded,
              accent: attention == 0 ? AppColors.teal : AppColors.danger,
              caption: attention == 0
                  ? 'Semua stok aman'
                  : 'Menipis atau habis',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        _AttentionCard(
          title: 'Produk menipis / habis',
          emptyMessage: 'Semua produk memiliki stok yang aman.',
          items: <Widget>[
            for (final DashboardProduct item in controller.attentionProducts)
              _AttentionTile(
                name: item.name,
                detail:
                    'Sisa ${DashboardFormat.number(item.stock)} / '
                    'min ${DashboardFormat.number(item.minStock)} pcs',
                status: item.status,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _AttentionCard(
          title: 'Bahan baku menipis / habis',
          emptyMessage: 'Semua bahan baku memiliki stok yang aman.',
          items: <Widget>[
            for (final DashboardMaterial item in controller.attentionMaterials)
              _AttentionTile(
                name: item.name,
                detail:
                    'Sisa ${DashboardFormat.quantity(item.stock)} / '
                    'min ${DashboardFormat.quantity(item.minStock)} '
                    '${item.unit.label}',
                status: item.status,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _SectionCard(
          title: 'Rincian stok per item',
          subtitle:
              '${controller.stockRows.length} item tercatat pada laporan stok',
          child: Column(
            children: <Widget>[
              for (final StockReportRow row in controller.stockRows)
                _StockRow(row: row),
            ],
          ),
        ),
      ],
    );
  }
}

class _StockRow extends StatelessWidget {
  const _StockRow({required this.row});

  final StockReportRow row;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final String value = row.value == null
        ? '—'
        : DashboardFormat.rupiah(row.value!);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.sage,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              row.isProduct
                  ? Icons.shopping_bag_outlined
                  : Icons.category_outlined,
              size: 16,
              color: AppColors.teal,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  row.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  row.category,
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
            children: <Widget>[
              Text(
                '${DashboardFormat.quantity(row.stock)} ${row.unit}',
                style: text.labelMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                value,
                style: text.bodySmall?.copyWith(
                  color: AppColors.textMuted,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AttentionCard extends StatelessWidget {
  const _AttentionCard({
    required this.title,
    required this.items,
    required this.emptyMessage,
  });

  final String title;
  final List<Widget> items;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) => _SectionCard(
    title: title,
    subtitle: items.isEmpty
        ? 'Tidak ada item yang perlu diperhatikan'
        : '${items.length} item perlu diperhatikan',
    child: items.isEmpty
        ? Row(
            children: <Widget>[
              const Icon(
                Icons.check_circle_outline_rounded,
                size: 18,
                color: AppColors.teal,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  emptyMessage,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.textMuted),
                ),
              ),
            ],
          )
        : Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: items,
          ),
  );
}

class _AttentionTile extends StatelessWidget {
  const _AttentionTile({
    required this.name,
    required this.detail,
    required this.status,
  });

  final String name;
  final String detail;
  final StockStatus status;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool empty = status == StockStatus.habis;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: empty
            ? AppColors.danger.withValues(alpha: 0.05)
            : AppColors.sage.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(AppRadius.input - 2),
        border: Border.all(
          color: empty
              ? AppColors.danger.withValues(alpha: 0.25)
              : AppColors.hairline,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            empty
                ? Icons.remove_shopping_cart_outlined
                : Icons.inventory_2_outlined,
            size: 16,
            color: empty ? AppColors.danger : AppColors.teal,
          ),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                name,
                style: text.bodySmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                detail,
                style: text.bodySmall?.copyWith(
                  color: AppColors.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(width: AppSpacing.xs),
          KkStatusChip(
            label: status.label,
            tone: empty ? KkChipTone.danger : KkChipTone.warning,
          ),
        ],
      ),
    );
  }
}

/* ------------------------------------------------------------------------- */
/* Tab Penjualan                                                             */
/* ------------------------------------------------------------------------- */

class _SalesReport extends StatelessWidget {
  const _SalesReport({required this.controller});

  final ReportsController controller;

  @override
  Widget build(BuildContext context) {
    final List<MapEntry<String, int>> products =
        controller.salesByProduct.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    final List<MapEntry<String, int>> categories =
        controller.salesByCategory.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _MetricGrid(
          children: <Widget>[
            _Metric(
              label: 'Unit terjual',
              value: '${controller.salesUnits} pcs',
              icon: Icons.shopping_cart_outlined,
            ),
            _Metric(
              label: 'Pendapatan',
              value: DashboardFormat.rupiah(controller.salesRevenue),
              icon: Icons.payments_outlined,
            ),
            _Metric(
              label: 'Estimasi laba kotor',
              value: controller.isRemote
                  ? DashboardFormat.rupiah(controller.grossProfit)
                  : '—',
              icon: Icons.savings_outlined,
              accent: AppColors.forest,
              caption: controller.isRemote
                  ? 'Omzet dikurangi HPP'
                  : 'Butuh data HPP dari server',
            ),
            _Metric(
              label: 'Produk terlaris',
              value: products.isEmpty ? '—' : products.first.key,
              icon: Icons.trending_up_rounded,
              caption: products.isEmpty
                  ? null
                  : '${products.first.value} pcs terjual',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        _SectionCard(
          title: 'Penjualan berdasarkan produk',
          subtitle: 'Produk terlaris dari riwayat penjualan',
          child: _BarList(entries: products),
        ),
        const SizedBox(height: AppSpacing.md),
        _SectionCard(
          title: 'Penjualan berdasarkan kategori',
          subtitle: 'Akumulasi unit terjual per kategori',
          child: _BarList(entries: categories),
        ),
      ],
    );
  }
}

/* ------------------------------------------------------------------------- */
/* Tab Bahan Baku                                                            */
/* ------------------------------------------------------------------------- */

class _MaterialReport extends StatelessWidget {
  const _MaterialReport({required this.controller});

  final ReportsController controller;

  @override
  Widget build(BuildContext context) {
    final List<StockMovement> usage = controller.materialHistory
        .where((item) => item.type == StockMovementType.keluar)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _SectionCard(
          title: 'Ringkasan bahan baku',
          subtitle: 'Pembelian dan pemakaian dari riwayat stok',
          child: Column(
            children: <Widget>[
              for (final MaterialReportRow row in controller.materialRows)
                _MaterialRow(
                  name: row.name,
                  unit: row.unit,
                  bought: row.bought,
                  used: row.used,
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _SectionCard(
          title: 'Riwayat pemakaian bahan',
          subtitle: 'Bahan yang digunakan dalam produksi',
          child: usage.isEmpty
              ? Text(
                  'Belum ada pemakaian bahan pada periode ini.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.textMuted),
                )
              : Column(
                  children: <Widget>[
                    for (final StockMovement movement in usage)
                      _UsageRow(movement: movement),
                  ],
                ),
        ),
      ],
    );
  }
}

class _MaterialRow extends StatelessWidget {
  const _MaterialRow({
    required this.name,
    required this.unit,
    required this.bought,
    required this.used,
  });

  final String name;
  final String unit;
  final double bought;
  final double used;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  unit,
                  style: text.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.end,
            children: <Widget>[
              KkStatusChip(
                label: 'Masuk ${bought.toStringAsFixed(1)} $unit',
                tone: KkChipTone.teal,
                icon: Icons.south_west_rounded,
              ),
              KkStatusChip(
                label: 'Dipakai ${used.toStringAsFixed(1)} $unit',
                tone: KkChipTone.neutral,
                icon: Icons.north_east_rounded,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UsageRow extends StatelessWidget {
  const _UsageRow({required this.movement});

  final StockMovement movement;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.sage,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.arrow_upward_rounded,
              size: 16,
              color: AppColors.teal,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  movement.item,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${movement.note ?? 'Pemakaian produksi'} · '
                  '${DashboardFormat.dateShort(movement.date)}',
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
          Text(
            '${DashboardFormat.quantity(movement.magnitude)} ${movement.unit}',
            style: text.labelMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/* ------------------------------------------------------------------------- */
/* Tab Produksi                                                              */
/* ------------------------------------------------------------------------- */

class _ProductionReport extends StatelessWidget {
  const _ProductionReport({required this.controller});

  final ReportsController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _MetricGrid(
          children: <Widget>[
            _Metric(
              label: 'Total batch',
              value: '${controller.snapshot.production.length}',
              icon: Icons.layers_outlined,
              caption: 'Seluruh batch tercatat',
            ),
            _Metric(
              label: 'Batch selesai',
              value: '${controller.completedBatches}',
              icon: Icons.task_alt_rounded,
              caption: 'Pada periode aktif',
            ),
            _Metric(
              label: 'Produk selesai',
              value: '${controller.completedUnits} pcs',
              icon: Icons.inventory_rounded,
              caption: 'Total unit dihasilkan',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        _SectionCard(
          title: 'Produksi berdasarkan produk',
          subtitle: 'Target dan realisasi setiap batch',
          child: Column(
            children: <Widget>[
              for (final ProductionBatch batch
                  in controller.snapshot.production)
                _BatchRow(batch: batch),
            ],
          ),
        ),
        if (controller.productionRows.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          _SectionCard(
            title: 'Rekap produksi selesai',
            subtitle: 'Batch dan unit selesai per produk pada periode',
            child: Column(
              children: <Widget>[
                for (final ProductionReportRow row in controller.productionRows)
                  _ProductionSummaryRow(row: row),
              ],
            ),
          ),
        ],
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      batch.productName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${batch.id} · mulai '
                      '${DashboardFormat.dateShort(batch.startedAt)}',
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
                label: batch.status.label,
                tone: _tone(batch.status),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: LinearProgressIndicator(
                    value: batch.progress,
                    minHeight: 7,
                    backgroundColor: AppColors.sage,
                    color: batch.isDone ? AppColors.teal : AppColors.forest,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '${batch.completed}/${batch.target} pcs',
                style: text.labelMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static KkChipTone _tone(ProductionStatus status) => switch (status) {
    ProductionStatus.direncanakan => KkChipTone.neutral,
    ProductionStatus.dikerjakan => KkChipTone.teal,
    ProductionStatus.selesai => KkChipTone.lime,
    ProductionStatus.dibatalkan => KkChipTone.danger,
  };
}

class _ProductionSummaryRow extends StatelessWidget {
  const _ProductionSummaryRow({required this.row});

  final ProductionReportRow row;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  row.productName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${row.category} · ${row.batches} batch selesai',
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
          Text(
            '${row.units} pcs',
            style: text.labelMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
