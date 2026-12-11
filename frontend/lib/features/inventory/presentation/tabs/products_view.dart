import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/kk_card.dart';
import '../../../../core/widgets/kk_filter_chips.dart';
import '../../../../core/widgets/kk_master_detail_layout.dart';
import '../../../../core/widgets/kk_section_header.dart';
import '../../../../core/widgets/kk_status_chip.dart';
import '../../../dashboard/domain/dashboard_data.dart';
import '../../../dashboard/presentation/dashboard_format.dart';
import '../../application/inventory_controller.dart';
import '../inventory_format.dart';
import '../monitoring_styles.dart';
import '../widgets/info_panel.dart';
import '../widgets/stock_filter_bar.dart';
import '../widgets/stock_tile.dart';

/// Tab Monitoring Produk: daftar produk + detail terpilih.
class ProductsView extends StatefulWidget {
  const ProductsView({super.key, required this.controller});

  final InventoryController controller;

  @override
  State<ProductsView> createState() => _ProductsViewState();
}

class _ProductsViewState extends State<ProductsView> {
  final TextEditingController _search = TextEditingController();
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _search.text = widget.controller.productQuery;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Produk yang sedang ditampilkan di panel detail (pilihan pengguna, atau
  /// item pertama dari hasil filter bila belum ada pilihan).
  DashboardProduct? get _selected {
    final List<DashboardProduct> products = widget.controller.visibleProducts;
    if (products.isEmpty) return null;
    for (final DashboardProduct p in products) {
      if (p.id == _selectedId) return p;
    }
    return products.first;
  }

  @override
  Widget build(BuildContext context) {
    final InventoryController controller = widget.controller;
    final List<DashboardProduct> products = controller.visibleProducts;
    final DashboardProduct? selected = _selected;

    final Widget listCard = KkCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KkSectionHeader(
            title: 'Daftar Produk',
            subtitle: '${products.length} produk ditampilkan',
            dense: true,
            trailing: KkStatusChip(
              label: '${controller.snapshot?.products.length ?? 0} total',
              tone: KkChipTone.neutral,
              icon: Icons.inventory_2_outlined,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          StockFilterBar(
            searchController: _search,
            searchHint: 'Cari nama atau kategori produk',
            onSearchChanged: controller.setProductQuery,
            onClearSearch: () {
              _search.clear();
              controller.setProductQuery('');
            },
            statusChoices: StockStatusFilters.build(
              allLabel: 'Semua',
              allCount: controller.snapshot?.products.length ?? 0,
              counts: <StockStatus, int>{
                for (final StockStatus s in StockStatus.values)
                  s: controller.productCount(s),
              },
            ),
            statusSelected: StockStatusFilters.selected(controller.productStatus),
            onStatusChanged: (choice) {
              controller.setProductStatus(
                choice.value == StockStatusFilters.allValue
                    ? null
                    : StockStatus.values.byName(choice.value),
              );
            },
            onStatusReset: (bool cleared) {
              if (cleared) controller.setProductStatus(null);
            },
            categoryChoices: <KkChoice>[
              for (final String category
                  in controller.snapshot?.productCategories ??
                      const <String>[])
                KkChoice(value: category, label: category),
            ],
            categoryValue: controller.productCategory,
            onCategoryChanged: controller.setProductCategory,
            sortValue: controller.productSort,
            onSortChanged: controller.setProductSort,
            resultLabel: controller.hasProductFilter
                ? '${products.length} hasil dari '
                      '${controller.snapshot?.products.length ?? 0} produk'
                : null,
            onReset: controller.hasProductFilter
                ? () {
                    _search.clear();
                    controller.clearProductFilters();
                  }
                : null,
          ),
          const Divider(height: AppSpacing.lg + 4),
          if (products.isEmpty)
            EmptyState(
              icon: Icons.search_off_rounded,
              title: 'Produk tidak ditemukan',
              message: controller.hasProductFilter
                  ? 'Coba ubah kata kunci, status, atau kategori.'
                  : 'Belum ada produk yang terdaftar.',
              action: controller.hasProductFilter
                  ? TextButton(
                      onPressed: () {
                        _search.clear();
                        controller.clearProductFilters();
                      },
                      child: const Text('Reset filter'),
                    )
                  : null,
            )
          else
            for (int i = 0; i < products.length; i++) ...[
              StockTile(
                name: products[i].name,
                subtitle: '${products[i].id} · ${products[i].category}',
                stockLabel: InventoryFormat.quantityWithUnit(
                  products[i].stock,
                  'pcs',
                ),
                minLabel: InventoryFormat.quantityWithUnit(
                  products[i].minStock,
                  'pcs',
                ),
                status: products[i].status,
                fillRatio:
                    products[i].minStock == 0
                        ? (products[i].stock > 0 ? 1 : 0)
                        : (products[i].stock /
                                  (products[i].minStock * 2))
                              .clamp(0.0, 1.0),
                icon: Icons.shopping_bag_outlined,
                selected: products[i].id == selected?.id,
                onTap: () => setState(() => _selectedId = products[i].id),
              ),
              if (i != products.length - 1)
                const Divider(height: 1, indent: 54),
            ],
        ],
      ),
    );

    final Widget detail = _ProductDetail(product: selected);

    return KkMasterDetailLayout(
      primary: listCard,
      secondary: detail,
      compactSecondary: selected == null
          ? null
          : _CompactSummary(
              label: selected.name,
              value: DashboardFormat.rupiah(selected.stockValue),
              caption: 'Nilai stok ${selected.stock} pcs',
            ),
    );
  }
}

class _CompactSummary extends StatelessWidget {
  const _CompactSummary({
    required this.label,
    required this.value,
    required this.caption,
  });

  final String label;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return KkCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.sage,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(Icons.insights_rounded, color: AppColors.teal, size: 18),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(color: AppColors.textMuted),
                ),
                Text(
                  '$value · $caption',
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductDetail extends StatelessWidget {
  const _ProductDetail({required this.product});

  final DashboardProduct? product;

  @override
  Widget build(BuildContext context) {
    if (product == null) {
      return KkCard(
        child: const EmptyState(
          icon: Icons.touch_app_outlined,
          title: 'Pilih produk',
          message: 'Detail produk akan tampil di sini.',
          compact: true,
        ),
      );
    }

    final DashboardProduct p = product!;
    final StockStatus status = p.status;

    return KkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KkSectionHeader(
            title: 'Detail Produk',
            subtitle: p.id,
            dense: true,
            trailing: KkStatusChip(
              label: status.label,
              tone: MonitoringStyles.stockTone(status),
              icon: MonitoringStyles.stockIcon(status),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: MonitoringStyles.stockIconBackground(status),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.shopping_bag_outlined,
                  color: MonitoringStyles.stockIconColor(status),
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Kategori ${p.category}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          HighlightMetric(
            label: 'Stok saat ini',
            value: InventoryFormat.quantity(p.stock),
            unit: 'pcs',
            caption:
                'Batas minimum ${InventoryFormat.quantityWithUnit(p.minStock, 'pcs')}',
            color: MonitoringStyles.stockMeterColor(status),
            icon: Icons.inventory_2_outlined,
          ),
          const SizedBox(height: AppSpacing.md),
          InfoPanel(
            title: 'Informasi',
            icon: Icons.info_outline_rounded,
            rows: <InfoRow>[
              InfoRow(label: 'Kode produk', value: p.id),
              InfoRow(label: 'Harga jual', value: DashboardFormat.rupiah(p.price)),
              InfoRow(
                label: 'Nilai stok',
                value: DashboardFormat.rupiah(p.stockValue),
                emphasis: true,
              ),
              InfoRow(
                label: 'Lokasi rak',
                value: 'Rak ${p.category.substring(0, 1).toUpperCase()} – ${p.category}',
                muted: true,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _StatusExplanation(status: status),
        ],
      ),
    );
  }
}

class _StatusExplanation extends StatelessWidget {
  const _StatusExplanation({required this.status});

  final StockStatus status;

  @override
  Widget build(BuildContext context) {
    final String message = switch (status) {
      StockStatus.aman => 'Stok di atas batas minimum. Tidak perlu tindakan.',
      StockStatus.menipis => 'Stok sudah mencapai/mendekati batas minimum — '
          'pertimbangkan produksi ulang.',
      StockStatus.habis => 'Stok habis. Produk tidak dapat dijual sampai '
          'diisi ulang.',
    };
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: MonitoringStyles.stockIconBackground(status),
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            MonitoringStyles.stockIcon(status),
            size: 16,
            color: MonitoringStyles.stockIconColor(status),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.forest.withValues(alpha: 0.82),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
