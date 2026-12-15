import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show SystemNavigator;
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
import 'home_router.dart';

export 'home_router.dart' show HomeDestination;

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

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  late final InventoryController _inventory =
      widget.inventoryController ??
      InventoryController(repository: defaultInventoryRepository());

  /// Halaman aktif, dipulihkan dari URL agar tetap sama setelah halaman dimuat
  /// ulang (dan bisa dibagikan sebagai tautan).
  late HomeDestination _destination = widget.initialDestination;

  /// Dinaikkan setiap data berpeluang berubah, agar Beranda memuat ulang.
  int _refreshToken = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncUrl(_destination));
    if (_inventory.status == InventoryStatus.loading) {
      _inventory.load();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Controller yang diinjeksi dimiliki pemanggil (pengujian); hanya dispose
    // controller yang dibuat di sini.
    if (widget.inventoryController == null) _inventory.dispose();
    super.dispose();
  }

  /// Tombol kembali peramban memindahkan halaman lewat URL, bukan lewat menu.
  @override
  Future<bool> didPopRoute() async {
    final HomeDestination target = HomeDestination.fromLocation(
      Uri.base,
      fallback: _destination,
    );
    if (target == _destination) return false;
    _applyRoute(target);
    return true;
  }

  @override
  Future<bool> didPushRouteInformation(
    RouteInformation routeInformation,
  ) async {
    final HomeDestination target = HomeDestination.fromLocation(
      routeInformation.uri,
      fallback: _destination,
    );
    if (target == _destination) return true;
    _applyRoute(target);
    return true;
  }

  /// Menyelaraskan URL dengan halaman yang baru dibuka.
  void _applyRoute(HomeDestination destination) {
    if (!mounted) return;
    final HomeDestination current = _destination;
    final bool stale =
        current == HomeDestination.stockEntry ||
        current == HomeDestination.productionOrders ||
        current == HomeDestination.masterData;
    setState(() {
      _destination = destination;
      if (stale) _refreshToken++;
    });
    if (stale) _inventory.load();
  }

  /// Menulis halaman aktif ke URL tanpa memuat ulang aplikasi.
  void _syncUrl(HomeDestination destination) {
    if (!kIsWeb) return;
    final Uri uri = destination.uri;
    if (Uri.base.path == uri.path && '/${Uri.base.fragment}' == uri.path) {
      return;
    }
    SystemNavigator.routeInformationUpdated(uri: uri, replace: true);
  }

  Future<void> _dataChanged() async {
    if (!mounted) return;
    setState(() => _refreshToken++);
    await _inventory.load();
  }

  void _select(HomeDestination destination) {
    if (destination == _destination) return;
    _applyRoute(destination);
    _syncUrl(destination);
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

  /// Empat tujuan tersering; sisanya masuk lembar "Lainnya" supaya label
  /// tidak terlipat jadi dua baris di layar sempit.
  static const List<HomeDestination> primary = <HomeDestination>[
    HomeDestination.beranda,
    HomeDestination.monitoring,
    HomeDestination.stockEntry,
    HomeDestination.reports,
  ];

  static List<HomeDestination> get extra => HomeDestination.values
      .where((HomeDestination destination) => !primary.contains(destination))
      .toList();

  Future<void> _openMore(BuildContext context) async {
    final HomeDestination? picked = await showModalBottomSheet<HomeDestination>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Text(
                'Menu lainnya',
                style: Theme.of(sheetContext).textTheme.titleSmall,
              ),
            ),
            for (final HomeDestination destination in extra)
              ListTile(
                leading: Icon(
                  destination == selected
                      ? destination.activeIcon
                      : destination.icon,
                  color: destination == selected
                      ? AppColors.forest
                      : AppColors.tealText,
                ),
                title: Text(destination.label),
                trailing: destination == selected
                    ? const Icon(Icons.check_rounded, size: 18)
                    : null,
                onTap: () => Navigator.pop(sheetContext, destination),
              ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
    if (picked != null) onSelect(picked);
  }

  @override
  Widget build(BuildContext context) {
    final bool moreSelected = extra.contains(selected);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.hairline)),
        boxShadow: AppColors.softShadow,
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (final HomeDestination destination in primary)
                Expanded(
                  child: _MobileNavItem(
                    label: destination.label,
                    icon: destination.icon,
                    activeIcon: destination.activeIcon,
                    selected: destination == selected,
                    onTap: () => onSelect(destination),
                  ),
                ),
              Expanded(
                child: _MobileNavItem(
                  label: 'Lainnya',
                  icon: Icons.more_horiz_rounded,
                  activeIcon: Icons.more_horiz_rounded,
                  selected: moreSelected,
                  onTap: () => _openMore(context),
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
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
              decoration: BoxDecoration(
                color: selected ? AppColors.lime.withValues(alpha: 0.35) : null,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Icon(
                selected ? activeIcon : icon,
                size: 20,
                color: selected ? AppColors.forest : AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelMedium?.copyWith(
                  color: selected ? AppColors.forest : AppColors.textMuted,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
