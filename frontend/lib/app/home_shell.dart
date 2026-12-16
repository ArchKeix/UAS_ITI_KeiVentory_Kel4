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
import '../features/master_data/presentation/master_data_tab.dart';
import '../features/master_data/presentation/pages/master_data_page.dart';
import '../features/reports/presentation/pages/reports_page.dart';
import 'home_router.dart';

export 'home_router.dart' show HomeDestination;

/// Shell halaman yang diakses setelah login.
///
/// Sidebar memuat empat tujuan: Beranda, Monitoring, Laporan, dan Data Master.
/// Pencatatan stok serta produksi/pesanan dibuka sebagai tab di Data Master,
/// baik dari sidebar maupun dari aksi cepat Beranda. Pada layar lebar dipakai
/// sidebar kiri; pada ponsel dipakai bar navigasi bawah.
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

  /// Tab Data Master yang diminta terakhir (mis. dari aksi cepat Beranda).
  MasterDataTab _masterTab = MasterDataTab.produk;

  /// Dinaikkan setiap tab Data Master diminta ulang, termasuk saat tab yang
  /// sama diminta lagi setelah pengguna berpindah tab secara manual.
  int _masterTabRequest = 0;

  /// Dinaikkan setiap data berpeluang berubah, agar Beranda memuat ulang.
  int _refreshToken = 0;

  bool _showScrollTop = false;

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
        current == HomeDestination.masterData ||
        destination == HomeDestination.masterData;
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
    setState(() => _showScrollTop = false);
    _applyRoute(destination);
    _syncUrl(destination);
  }

  bool _handleMobileScroll(ScrollNotification notification) {
    final bool supportsScrollTop =
        _destination == HomeDestination.beranda ||
        _destination == HomeDestination.monitoring ||
        _destination == HomeDestination.reports;
    if (!supportsScrollTop || notification.depth != 0) {
      return false;
    }
    final bool shouldShow = notification.metrics.pixels > 260;
    if (shouldShow != _showScrollTop && mounted) {
      setState(() => _showScrollTop = shouldShow);
    }
    return false;
  }

  void _scrollHomeToTop() {
    final ScrollController controller = PrimaryScrollController.of(context);
    if (!controller.hasClients) return;
    controller.animateTo(
      0,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  /// Membuka Data Master langsung pada tab tertentu.
  ///
  /// Dipakai sidebar (tab katalog) maupun aksi cepat Beranda (Catat Stok /
  /// Produksi & Pesanan), sehingga kedua halaman itu tidak perlu menjadi menu
  /// tersendiri.
  void _openMasterTab(MasterDataTab tab) {
    setState(() {
      _masterTab = tab;
      _masterTabRequest++;
    });
    _select(HomeDestination.masterData);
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
                onOpenStockEntry: () =>
                    _openMasterTab(MasterDataTab.stockEntry),
                onOpenProduction: () =>
                    _openMasterTab(MasterDataTab.production),
                refreshToken: _refreshToken,
              ),
              MonitoringPage(
                key: const ValueKey<String>('monitoring'),
                initialTab: MonitoringTab.produk,
              ),
              const ReportsPage(),
              MasterDataPage(
                refreshToken: _refreshToken,
                onDataChanged: _dataChanged,
                initialTab: _masterTab,
                tabRequest: _masterTabRequest,
              ),
            ],
          );

          if (!wide) {
            return Scaffold(
              backgroundColor: AppColors.sage,
              body: SafeArea(
                bottom: false,
                child: Stack(
                  children: [
                    NotificationListener<ScrollNotification>(
                      onNotification: _handleMobileScroll,
                      child: body,
                    ),
                    if (_showScrollTop)
                      Positioned(
                        right: AppSpacing.md,
                        bottom: AppSpacing.md,
                        child: _ScrollTopButton(onPressed: _scrollHomeToTop),
                      ),
                  ],
                ),
              ),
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
        children: <Widget>[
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
              children: <Widget>[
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
              children: <Widget>[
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

  /// Empat tujuan utama; semuanya muat tanpa lembar "Lainnya" karena sidebar
  /// kini juga hanya berisi empat menu.
  static const List<HomeDestination> primary = <HomeDestination>[
    HomeDestination.beranda,
    HomeDestination.monitoring,
    HomeDestination.reports,
    HomeDestination.masterData,
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.hairline)),
        boxShadow: [
          BoxShadow(
            color: AppColors.forest.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(
            children: <Widget>[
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
          children: <Widget>[
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              padding: EdgeInsets.symmetric(
                horizontal: selected ? 14 : 12,
                vertical: selected ? 6 : 5,
              ),
              decoration: BoxDecoration(
                color: selected ? AppColors.lime : Colors.transparent,
                borderRadius: BorderRadius.circular(18),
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

class _ScrollTopButton extends StatelessWidget {
  const _ScrollTopButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Kembali ke bagian atas',
      child: Material(
        color: AppColors.forest,
        shape: const CircleBorder(),
        elevation: 2,
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: const SizedBox(
            width: 46,
            height: 46,
            child: Icon(
              Icons.keyboard_arrow_up_rounded,
              color: AppColors.lime,
              size: 25,
            ),
          ),
        ),
      ),
    );
  }
}
