import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_spacing.dart';
import '../core/widgets/kk_logo.dart';
import '../core/data/api_config.dart';
import '../features/dashboard/presentation/pages/dashboard_page.dart';
import '../features/inventory/application/inventory_controller.dart';
import '../features/inventory/data/inventory_repository.dart';
import '../features/inventory/presentation/inventory_scope.dart';
import '../features/inventory/presentation/pages/monitoring_page.dart';
import '../features/inventory/presentation/widgets/monitoring_page_header.dart';
import '../features/notifications/presentation/pages/notifications_page.dart';
import '../features/reports/presentation/pages/reports_page.dart';
import '../features/master_data/presentation/pages/master_data_page.dart';
import '../features/stock_entry/presentation/pages/stock_entry_page.dart';
import '../features/production_orders/presentation/pages/production_orders_page.dart';

/// Shell halaman yang diakses setelah login.
///
/// Menyediakan navigasi antara Beranda dan Monitoring. Pada layar lebar
/// memakai sidebar kiri; pada ponsel memakai bar navigasi bawah.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    this.inventoryController,
    this.initialDestination = HomeDestination.beranda,
  });

  /// Dapat diinjeksi pada pengujian; default mengikuti `API_BASE_URL`.
  final InventoryController? inventoryController;

  final HomeDestination initialDestination;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late final InventoryController _inventory =
      widget.inventoryController ??
      InventoryController(repository: defaultInventoryRepository());

  late HomeDestination _destination = widget.initialDestination;

  /// Dinaikkan setiap data berpeluang berubah, agar Beranda memuat ulang.
  int _refreshToken = 0;

  @override
  void initState() {
    super.initState();
    if (_inventory.status == InventoryStatus.loading) {
      _inventory.load();
    }
  }

  @override
  void dispose() {
    // Controller yang diinjeksi dimiliki pemanggil (pengujian); hanya dispose
    // controller yang dibuat di sini.
    if (widget.inventoryController == null) _inventory.dispose();
    super.dispose();
  }

  Future<void> _dataChanged() async {
    if (!mounted) return;
    setState(() => _refreshToken++);
    await _inventory.load();
  }

  void _select(HomeDestination destination) {
    if (destination == _destination) return;
    // Layar pencatatan/produksi/Data Master mengubah data di backend, jadi
    // Beranda dan Monitoring dimuat ulang saat berpindah dari sana.
    final bool stale = _destination == HomeDestination.stockEntry ||
        _destination == HomeDestination.productionOrders ||
        _destination == HomeDestination.masterData;
    setState(() {
      _destination = destination;
      if (stale) _refreshToken++;
    });
    if (stale) _inventory.load();
  }

  @override
  Widget build(BuildContext context) {
    return InventoryScope(
      controller: _inventory,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bool wide = constraints.maxWidth >= 1000;

          final Widget body = IndexedStack(
            index: _destination.index,
            children: <Widget>[
              DashboardPage(
                onOpenMonitoring: () => _select(HomeDestination.monitoring),
                onOpenStockEntry: () => _select(HomeDestination.stockEntry),
                onOpenProduction: () =>
                    _select(HomeDestination.productionOrders),
                refreshToken: _refreshToken,
              ),
              MonitoringPage(
                key: const ValueKey<String>('monitoring'),
                initialTab: MonitoringTab.produk,
              ),
              const NotificationsPage(),
              const ReportsPage(),
              MasterDataPage(
                refreshToken: _refreshToken,
                onDataChanged: _dataChanged,
              ),
              StockEntryPage(
                refreshToken: _refreshToken,
                onDataChanged: _dataChanged,
              ),
              ProductionOrdersPage(
                refreshToken: _refreshToken,
                onDataChanged: _dataChanged,
              ),
            ],
          );

          if (!wide) {
            return Scaffold(
              backgroundColor: AppColors.sage,
              body: SafeArea(bottom: false, child: body),
              bottomNavigationBar: _MobileNavBar(
                selected: _destination,
                onSelect: _select,
              ),
            );
          }

          return Scaffold(
            backgroundColor: AppColors.sage,
            body: SafeArea(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _SideNav(selected: _destination, onSelect: _select),
                  Expanded(child: body),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Tujuan navigasi utama.
enum HomeDestination {
  beranda(
    'Beranda',
    Icons.space_dashboard_outlined,
    Icons.space_dashboard_rounded,
  ),
  monitoring(
    'Monitoring',
    Icons.monitor_heart_outlined,
    Icons.monitor_heart_rounded,
  ),
  notifications(
    'Notifikasi',
    Icons.notifications_none_rounded,
    Icons.notifications_rounded,
  ),
  reports('Laporan', Icons.assessment_outlined, Icons.assessment_rounded),
  masterData('Data Master', Icons.dataset_outlined, Icons.dataset_rounded),
  stockEntry('Catat Stok', Icons.add_box_outlined, Icons.add_box_rounded),
  productionOrders(
    'Produksi & Pesanan',
    Icons.precision_manufacturing_outlined,
    Icons.precision_manufacturing_rounded,
  );

  const HomeDestination(this.label, this.icon, this.activeIcon);

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

class _SideNav extends StatelessWidget {
  const _SideNav({required this.selected, required this.onSelect});

  final HomeDestination selected;
  final ValueChanged<HomeDestination> onSelect;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Container(
      width: 232,
      color: AppColors.white,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: KkLogo(size: 38, wordmarkSize: 19, caption: 'Inventory'),
          ),
          const SizedBox(height: AppSpacing.xl),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'MENU',
              style: text.labelMedium?.copyWith(
                color: AppColors.textMuted,
                fontSize: 10,
                letterSpacing: 1.6,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final HomeDestination destination in HomeDestination.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: _SideNavItem(
                destination: destination,
                selected: destination == selected,
                onTap: () => onSelect(destination),
              ),
            ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm + 2),
            decoration: BoxDecoration(
              color: AppColors.sage,
              borderRadius: BorderRadius.circular(AppRadius.input),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: AppColors.teal,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    hasApiBaseUrl ? 'Terhubung ke server' : 'Data demo lokal',
                    style: text.bodySmall?.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 11,
                    ),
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

class _SideNavItem extends StatefulWidget {
  const _SideNavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final HomeDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_SideNavItem> createState() => _SideNavItemState();
}

class _SideNavItemState extends State<_SideNavItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool selected = widget.selected;
    final Color foreground = selected ? AppColors.white : AppColors.forest;

    return Semantics(
      button: true,
      selected: selected,
      label: widget.destination.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 11,
            ),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.forest
                  : _hovered
                  ? AppColors.fieldHover
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.input),
            ),
            child: Row(
              children: [
                Icon(
                  selected
                      ? widget.destination.activeIcon
                      : widget.destination.icon,
                  size: 19,
                  color: selected ? AppColors.lime : AppColors.teal,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    widget.destination.label,
                    style: text.labelLarge?.copyWith(
                      color: foreground,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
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

class _MobileNavBar extends StatelessWidget {
  const _MobileNavBar({required this.selected, required this.onSelect});

  final HomeDestination selected;
  final ValueChanged<HomeDestination> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.hairline)),
        boxShadow: AppColors.softShadow,
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: [
              for (final HomeDestination destination in HomeDestination.values)
                Expanded(
                  child: _MobileNavItem(
                    destination: destination,
                    selected: destination == selected,
                    onTap: () => onSelect(destination),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MobileNavItem extends StatelessWidget {
  const _MobileNavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final HomeDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
              decoration: BoxDecoration(
                color: selected ? AppColors.lime.withValues(alpha: 0.35) : null,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Icon(
                selected ? destination.activeIcon : destination.icon,
                size: 20,
                color: selected ? AppColors.forest : AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              destination.label,
              style: text.labelMedium?.copyWith(
                color: selected ? AppColors.forest : AppColors.textMuted,
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
