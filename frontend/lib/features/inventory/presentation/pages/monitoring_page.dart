import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../application/inventory_controller.dart';
import '../inventory_scope.dart';
import '../tabs/history_view.dart';
import '../tabs/materials_view.dart';
import '../tabs/products_view.dart';
import '../tabs/production_view.dart';
import '../widgets/monitoring_page_header.dart';
import '../widgets/monitoring_status_view.dart';

/// Halaman Monitoring (Pemantauan) Keikaicraft Inventory.
///
/// Berisi empat modul dalam satu halaman: Produk, Bahan Baku, Riwayat Stok,
/// dan Produksi. Seluruh data berasal dari `InventoryScope` (data dummy lokal).
/// Tampilan responsif dari ponsel hingga desktop.
class MonitoringPage extends StatefulWidget {
  const MonitoringPage({super.key, this.initialTab = MonitoringTab.produk});

  final MonitoringTab initialTab;

  @override
  State<MonitoringPage> createState() => _MonitoringPageState();
}

class _MonitoringPageState extends State<MonitoringPage> {
  late MonitoringTab _tab = widget.initialTab;

  @override
  void didUpdateWidget(MonitoringPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      _tab = widget.initialTab;
    }
  }

  Future<void> _refresh() async {
    final InventoryController controller = InventoryScope.read(context);
    await controller.load();
    if (!mounted) return;
    if (controller.status == InventoryStatus.error) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Data monitoring gagal dimuat.')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Data monitoring diperbarui.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final InventoryController controller = InventoryScope.watch(context);
    final bool ready =
        controller.status == InventoryStatus.ready &&
        controller.snapshot != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool wide = constraints.maxWidth >= 720;
        final EdgeInsets padding = EdgeInsets.symmetric(
          horizontal: wide ? AppSpacing.xl : AppSpacing.md,
          vertical: wide ? AppSpacing.xl : AppSpacing.md,
        );

        return SingleChildScrollView(
          padding: padding,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MonitoringHeader(
                    updateLabel: ready
                        ? DateFormatter.dateShort(controller.today)
                        : '—',
                    onRefresh: _refresh,
                    refreshing: controller.isLoading && !ready,
                  ),
                  if (!ready) ...[
                    const SizedBox(height: AppSpacing.xxl),
                    MonitoringStatusView(
                      status: controller.status,
                      errorMessage: controller.errorMessage,
                      onRetry: controller.load,
                    ),
                  ] else ...[
                    SizedBox(height: wide ? AppSpacing.lg : AppSpacing.md),
                    MonitoringSummaryRow(
                      controller: controller,
                      onSelectTab: (tab) => setState(() => _tab = tab),
                    ),
                    SizedBox(height: wide ? AppSpacing.lg : AppSpacing.md),
                    MonitoringTabBar(
                      selected: _tab,
                      onChanged: (tab) => setState(() => _tab = tab),
                    ),
                    SizedBox(height: wide ? AppSpacing.lg : AppSpacing.md),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.topCenter,
                        children: <Widget>[...previous, ?current],
                      ),
                      child: KeyedSubtree(
                        key: ValueKey<MonitoringTab>(_tab),
                        child: _tabBody(controller),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tabBody(InventoryController controller) {
    return switch (_tab) {
      MonitoringTab.produk => ProductsView(controller: controller),
      MonitoringTab.bahan => MaterialsView(controller: controller),
      MonitoringTab.riwayat => HistoryView(controller: controller),
      MonitoringTab.produksi => ProductionView(controller: controller),
    };
  }
}
