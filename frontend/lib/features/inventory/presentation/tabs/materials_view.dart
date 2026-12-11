import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/kk_card.dart';
import '../../../../core/widgets/kk_master_detail_layout.dart';
import '../../../../core/widgets/kk_section_header.dart';
import '../../../../core/widgets/kk_status_chip.dart';
import '../../../dashboard/domain/dashboard_data.dart';
import '../../application/inventory_controller.dart';
import '../inventory_format.dart';
import '../monitoring_styles.dart';
import '../widgets/info_panel.dart';
import '../widgets/stock_filter_bar.dart';
import '../widgets/stock_tile.dart';

/// Tab Monitoring Bahan Baku: daftar bahan + detail terpilih.
class MaterialsView extends StatefulWidget {
  const MaterialsView({super.key, required this.controller});

  final InventoryController controller;

  @override
  State<MaterialsView> createState() => _MaterialsViewState();
}

class _MaterialsViewState extends State<MaterialsView> {
  final TextEditingController _search = TextEditingController();
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _search.text = widget.controller.materialQuery;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  DashboardMaterial? get _selected {
    final List<DashboardMaterial> materials = widget.controller.visibleMaterials;
    if (materials.isEmpty) return null;
    for (final DashboardMaterial m in materials) {
      if (m.id == _selectedId) return m;
    }
    return materials.first;
  }

  /// Riwayat perubahan terbaru untuk satu bahan (maks. [limit] entri).
  List<StockMovement> _historyFor(String name, {int limit = 3}) {
    final List<StockMovement> all =
        widget.controller.snapshot?.stockHistory ?? const <StockMovement>[];
    return all
        .where((m) => m.itemType == StockItemType.bahan && m.item == name)
        .take(limit)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final InventoryController controller = widget.controller;
    final List<DashboardMaterial> materials = controller.visibleMaterials;
    final DashboardMaterial? selected = _selected;

    final Widget listCard = KkCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KkSectionHeader(
            title: 'Daftar Bahan Baku',
            subtitle: '${materials.length} bahan ditampilkan',
            dense: true,
            trailing: KkStatusChip(
              label: '${controller.snapshot?.materials.length ?? 0} total',
              tone: KkChipTone.neutral,
              icon: Icons.inventory_2_outlined,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          StockFilterBar(
            searchController: _search,
            searchHint: 'Cari nama bahan atau satuan',
            onSearchChanged: controller.setMaterialQuery,
            onClearSearch: () {
              _search.clear();
              controller.setMaterialQuery('');
            },
            statusChoices: StockStatusFilters.build(
              allLabel: 'Semua',
              allCount: controller.snapshot?.materials.length ?? 0,
              counts: <StockStatus, int>{
                for (final StockStatus s in StockStatus.values)
                  s: controller.materialCount(s),
              },
            ),
            statusSelected: StockStatusFilters.selected(
              controller.materialStatus,
            ),
            onStatusChanged: (choice) {
              controller.setMaterialStatus(
                choice.value == StockStatusFilters.allValue
                    ? null
                    : StockStatus.values.byName(choice.value),
              );
            },
            onStatusReset: (bool cleared) {
              if (cleared) controller.setMaterialStatus(null);
            },
            sortValue: controller.materialSort,
            onSortChanged: controller.setMaterialSort,
            resultLabel: controller.hasMaterialFilter
                ? '${materials.length} hasil dari '
                      '${controller.snapshot?.materials.length ?? 0} bahan'
                : null,
            onReset: controller.hasMaterialFilter
                ? () {
                    _search.clear();
                    controller.clearMaterialFilters();
                  }
                : null,
          ),
          const Divider(height: AppSpacing.lg + 4),
          if (materials.isEmpty)
            EmptyState(
              icon: Icons.search_off_rounded,
              title: 'Bahan tidak ditemukan',
              message: controller.hasMaterialFilter
                  ? 'Coba ubah kata kunci atau status ketersediaan.'
                  : 'Belum ada bahan yang terdaftar.',
              action: controller.hasMaterialFilter
                  ? TextButton(
                      onPressed: () {
                        _search.clear();
                        controller.clearMaterialFilters();
                      },
                      child: const Text('Reset filter'),
                    )
                  : null,
            )
          else
            for (int i = 0; i < materials.length; i++) ...[
              StockTile(
                name: materials[i].name,
                subtitle:
                    '${materials[i].id} · satuan ${materials[i].unit.label}',
                stockLabel: InventoryFormat.quantityWithUnit(
                  materials[i].stock,
                  materials[i].unit.shortLabel,
                ),
                minLabel: InventoryFormat.quantityWithUnit(
                  materials[i].minStock,
                  materials[i].unit.shortLabel,
                ),
                status: materials[i].status,
                fillRatio: materials[i].fillRatio,
                icon: Icons.grass_outlined,
                selected: materials[i].id == selected?.id,
                onTap: () => setState(() => _selectedId = materials[i].id),
              ),
              if (i != materials.length - 1)
                const Divider(height: 1, indent: 54),
            ],
        ],
      ),
    );

    return KkMasterDetailLayout(
      primary: listCard,
      secondary: _MaterialDetail(
        material: selected,
        history: selected == null
            ? const <StockMovement>[]
            : _historyFor(selected.name),
      ),
      compactSecondary: selected == null
          ? null
          : _MaterialCompactSummary(material: selected),
    );
  }
}

class _MaterialCompactSummary extends StatelessWidget {
  const _MaterialCompactSummary({required this.material});

  final DashboardMaterial material;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final StockStatus status = material.status;
    return KkCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: MonitoringStyles.stockIconBackground(status),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              MonitoringStyles.stockIcon(status),
              color: MonitoringStyles.stockIconColor(status),
              size: 18,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  material.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(color: AppColors.textMuted),
                ),
                Text(
                  '${InventoryFormat.quantityWithUnit(material.stock, material.unit.label)} · '
                  'min. ${InventoryFormat.quantityWithUnit(material.minStock, material.unit.label)}',
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          KkStatusChip(
            label: status.label,
            tone: MonitoringStyles.stockTone(status),
          ),
        ],
      ),
    );
  }
}

class _MaterialDetail extends StatelessWidget {
  const _MaterialDetail({required this.material, required this.history});

  final DashboardMaterial? material;
  final List<StockMovement> history;

  @override
  Widget build(BuildContext context) {
    if (material == null) {
      return KkCard(
        child: const EmptyState(
          icon: Icons.touch_app_outlined,
          title: 'Pilih bahan',
          message: 'Detail bahan akan tampil di sini.',
          compact: true,
        ),
      );
    }

    final DashboardMaterial m = material!;
    final StockStatus status = m.status;
    final double ratio = m.minStock == 0
        ? (m.stock > 0 ? 1 : 0)
        : (m.stock / m.minStock).clamp(0.0, 3.0);

    return KkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KkSectionHeader(
            title: 'Detail Bahan',
            subtitle: m.id,
            dense: true,
            trailing: KkStatusChip(
              label: status.label,
              tone: MonitoringStyles.stockTone(status),
              icon: MonitoringStyles.stockIcon(status),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          HighlightMetric(
            label: 'Stok saat ini',
            value: InventoryFormat.quantity(m.stock),
            unit: m.unit.label,
            caption:
                'Batas minimum '
                '${InventoryFormat.quantityWithUnit(m.minStock, m.unit.shortLabel)}',
            color: MonitoringStyles.stockMeterColor(status),
            icon: Icons.grass_outlined,
          ),
          const SizedBox(height: AppSpacing.md),
          InfoPanel(
            title: 'Informasi',
            icon: Icons.info_outline_rounded,
            rows: <InfoRow>[
              InfoRow(label: 'Kode bahan', value: m.id),
              InfoRow(label: 'Satuan', value: m.unit.label),
              InfoRow(
                label: 'Batas minimum',
                value: InventoryFormat.quantityWithUnit(
                  m.minStock,
                  m.unit.shortLabel,
                ),
              ),
              InfoRow(
                label: 'Rasio ke minimum',
                value:
                    '${InventoryFormat.quantity(ratio * 100)}% dari minimum',
                emphasis: true,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          InfoPanel(
            title: 'Riwayat Terakhir',
            icon: Icons.history_rounded,
            sections: <Widget>[
              if (history.isEmpty)
                Text(
                  'Belum ada perubahan stok tercatat.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                  ),
                )
              else
                Column(
                  children: [
                    for (int i = 0; i < history.length; i++) ...[
                      MovementLine(movement: history[i], showItem: false),
                      if (i != history.length - 1)
                        const SizedBox(height: AppSpacing.xs),
                    ],
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
