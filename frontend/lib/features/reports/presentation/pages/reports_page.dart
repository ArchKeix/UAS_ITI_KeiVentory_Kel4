import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/kk_card.dart';
import '../../../../core/widgets/kk_section_header.dart';
import '../../../inventory/domain/inventory_stock.dart';
import '../../../inventory/presentation/inventory_scope.dart';
import '../../../dashboard/presentation/dashboard_format.dart';
import '../../application/reports_controller.dart';

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});
  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  ReportsController? _controller;
  int _tab = 0;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = InventoryScope.watch(context).snapshot;
    if (snapshot == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.teal),
      );
    }
    _controller ??= ReportsController(snapshot: snapshot);
    return AnimatedBuilder(
      animation: _controller!,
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
                  children: [
                    KkSectionHeader(
                      title: 'Laporan Inventaris',
                      subtitle:
                          'Ringkasan stok, penjualan, bahan baku, dan produksi',
                      trailing: OutlinedButton.icon(
                        onPressed: () => _showExport(context),
                        icon: const Icon(
                          Icons.file_download_outlined,
                          size: 18,
                        ),
                        label: const Text('Ekspor CSV'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _TabBar(
                      selected: _tab,
                      onChanged: (value) => setState(() => _tab = value),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    switch (_tab) {
                      0 => _StockReport(controller: _controller!),
                      1 => _SalesReport(controller: _controller!),
                      2 => _MaterialReport(controller: _controller!),
                      _ => _ProductionReport(controller: _controller!),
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

  void _showExport(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Laporan CSV siap disiapkan dari data lokal.'),
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({required this.selected, required this.onChanged});
  final int selected;
  final ValueChanged<int> onChanged;
  static const labels = ['Stok', 'Penjualan', 'Bahan Baku', 'Produksi'];
  static const icons = [
    Icons.inventory_2_outlined,
    Icons.point_of_sale_outlined,
    Icons.category_outlined,
    Icons.precision_manufacturing_outlined,
  ];

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (int i = 0; i < labels.length; i++)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(labels[i]),
              avatar: Icon(icons[i], size: 17),
              selected: selected == i,
              onSelected: (_) => onChanged(i),
              selectedColor: AppColors.lime,
              labelStyle: TextStyle(
                color: selected == i ? AppColors.forest : AppColors.textMuted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    ),
  );
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final bool compact = constraints.maxWidth < 600;
      return Wrap(
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.md,
        children: children
            .map(
              (child) => SizedBox(
                width: compact
                    ? constraints.maxWidth
                    : (constraints.maxWidth -
                              AppSpacing.md * (children.length - 1)) /
                          children.length,
                child: child,
              ),
            )
            .toList(),
      );
    },
  );
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.icon,
    this.accent = AppColors.teal,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color accent;
  @override
  Widget build(BuildContext context) => KkCard(
    padding: const EdgeInsets.all(AppSpacing.md),
    child: Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: accent, size: 20),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.textMuted),
              ),
              Text(
                value,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _StockReport extends StatelessWidget {
  const _StockReport({required this.controller});
  final ReportsController controller;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _MetricRow(
        children: [
          _Metric(
            label: 'Total stok produk',
            value: '${controller.totalProductStock} pcs',
            icon: Icons.shopping_bag_outlined,
          ),
          _Metric(
            label: 'Total stok bahan',
            value: '${controller.totalMaterialStock.toStringAsFixed(1)} unit',
            icon: Icons.category_outlined,
          ),
          _Metric(
            label: 'Perlu perhatian',
            value:
                '${controller.attentionProducts.length + controller.attentionMaterials.length} item',
            icon: Icons.warning_amber_rounded,
            accent: AppColors.forest,
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.lg),
      _AttentionCard(
        title: 'Produk menipis / habis',
        items: controller.attentionProducts
            .map(
              (item) =>
                  '${item.name} · ${item.stock} / min ${item.minStock} pcs',
            )
            .toList(),
      ),
      const SizedBox(height: AppSpacing.md),
      _AttentionCard(
        title: 'Bahan baku menipis / habis',
        items: controller.attentionMaterials
            .map(
              (item) =>
                  '${item.name} · ${item.stock} / min ${item.minStock} ${item.unit.label}',
            )
            .toList(),
      ),
    ],
  );
}

class _AttentionCard extends StatelessWidget {
  const _AttentionCard({required this.title, required this.items});
  final String title;
  final List<String> items;
  @override
  Widget build(BuildContext context) => KkCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KkSectionHeader(
          title: title,
          subtitle: '${items.length} item perlu diperhatikan',
          dense: true,
        ),
        const SizedBox(height: AppSpacing.sm),
        if (items.isEmpty)
          const Text('Tidak ada item yang perlu perhatian.')
        else
          for (final item in items)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(
                Icons.error_outline_rounded,
                color: AppColors.teal,
              ),
              title: Text(item),
            ),
      ],
    ),
  );
}

class _SalesReport extends StatelessWidget {
  const _SalesReport({required this.controller});
  final ReportsController controller;
  @override
  Widget build(BuildContext context) {
    final products = controller.salesByProduct.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PeriodSelector(controller: controller),
        const SizedBox(height: AppSpacing.md),
        _MetricRow(
          children: [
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
              label: 'Produk terlaris',
              value: products.isEmpty ? '—' : products.first.key,
              icon: Icons.trending_up_rounded,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        KkCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const KkSectionHeader(
                title: 'Penjualan berdasarkan produk',
                subtitle: 'Produk terlaris dari riwayat penjualan',
                dense: true,
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final entry in products)
                _BarRow(
                  label: entry.key,
                  value: entry.value,
                  max: products.first.value,
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        KkCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const KkSectionHeader(
                title: 'Penjualan berdasarkan kategori',
                subtitle: 'Akumulasi unit terjual per kategori',
                dense: true,
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final entry in controller.salesByCategory.entries)
                _BarRow(
                  label: entry.key,
                  value: entry.value,
                  max: controller.salesByCategory.values.fold(
                    0,
                    (a, b) => a > b ? a : b,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PeriodSelector extends StatelessWidget {
  const _PeriodSelector({required this.controller});
  final ReportsController controller;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      for (final period in ReportPeriod.values)
        ChoiceChip(
          label: Text(period.label),
          selected: controller.period == period,
          onSelected: (_) => controller.setPeriod(period),
          selectedColor: AppColors.sage,
        ),
    ],
  );
}

class _BarRow extends StatelessWidget {
  const _BarRow({required this.label, required this.value, required this.max});
  final String label;
  final int value;
  final int max;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        SizedBox(
          width: 150,
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: max == 0 ? 0 : value / max,
              minHeight: 10,
              backgroundColor: AppColors.sage,
              color: AppColors.teal,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          '$value pcs',
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

class _MaterialReport extends StatelessWidget {
  const _MaterialReport({required this.controller});
  final ReportsController controller;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      KkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const KkSectionHeader(
              title: 'Ringkasan bahan baku',
              subtitle: 'Pembelian dan pemakaian dari riwayat stok',
              dense: true,
            ),
            const SizedBox(height: AppSpacing.md),
            for (final material in controller.snapshot.materials)
              _MaterialRow(
                material: material,
                bought: controller.totalMaterialIn(material.name),
                used: controller.totalMaterialUsed(material.name),
              ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      KkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const KkSectionHeader(
              title: 'Riwayat pemakaian bahan',
              subtitle: 'Bahan yang digunakan dalam produksi',
              dense: true,
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final movement in controller.materialHistory.where(
              (item) => item.type == StockMovementType.keluar,
            ))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.arrow_upward_rounded,
                  color: AppColors.teal,
                ),
                title: Text(movement.item),
                subtitle: Text(movement.note ?? 'Pemakaian produksi'),
                trailing: Text('${movement.magnitude} ${movement.unit}'),
              ),
          ],
        ),
      ),
    ],
  );
}

class _MaterialRow extends StatelessWidget {
  const _MaterialRow({
    required this.material,
    required this.bought,
    required this.used,
  });
  final DashboardMaterial material;
  final double bought;
  final double used;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            material.name,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        Text(
          'Masuk ${bought.toStringAsFixed(1)} · Dipakai ${used.toStringAsFixed(1)} ${material.unit.label}',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.textMuted),
        ),
      ],
    ),
  );
}

class _ProductionReport extends StatelessWidget {
  const _ProductionReport({required this.controller});
  final ReportsController controller;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _MetricRow(
        children: [
          _Metric(
            label: 'Total batch',
            value: '${controller.snapshot.production.length}',
            icon: Icons.layers_outlined,
          ),
          _Metric(
            label: 'Batch selesai',
            value: '${controller.completedBatches}',
            icon: Icons.task_alt_rounded,
          ),
          _Metric(
            label: 'Produk selesai',
            value: '${controller.completedUnits} pcs',
            icon: Icons.inventory_rounded,
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.lg),
      KkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const KkSectionHeader(
              title: 'Produksi berdasarkan produk',
              subtitle: 'Target dan realisasi setiap batch',
              dense: true,
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final batch in controller.snapshot.production)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(batch.productName),
                subtitle: Text('${batch.id} · ${batch.status.label}'),
                trailing: Text(
                  '${batch.completed}/${batch.target} pcs',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}
