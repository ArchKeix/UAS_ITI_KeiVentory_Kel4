import 'package:material_ui/material_ui.dart';

import '../../../../app/auth_scope.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/feedback.dart';
import '../../../../core/widgets/kk_card.dart';
import '../../../../core/widgets/kk_stat_card.dart';
import '../../../auth/application/auth_controller.dart';
import '../../../auth/domain/app_user.dart';
import '../../../auth/presentation/pages/change_password_page.dart';
import '../../application/dashboard_controller.dart';
import '../../data/dashboard_repository.dart';
import '../../domain/dashboard_data.dart';
import '../dashboard_format.dart';
import '../widgets/attention_column.dart';
import '../widgets/dashboard_stat_card.dart';
import '../widgets/production_card.dart';
import '../widgets/quick_actions_row.dart';
import '../widgets/sales_trend_chart.dart';

/// Beranda Dashboard Keikaicraft Inventory.
///
/// Menggabungkan ringkasan stok, penjualan hari ini, produksi aktif, daftar
/// bahan perlu perhatian, peringatan stok, pesanan mendekati tenggat, aksi
/// cepat, dan grafik tren penjualan — seluruhnya dari data dummy lokal.
class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    this.repository,
    this.onOpenMonitoring,
    this.onOpenStockEntry,
    this.onOpenProduction,
    this.refreshToken = 0,
  });

  /// Dapat diinjeksi pada pengujian; default mengikuti `API_BASE_URL`.
  final DashboardRepository? repository;

  /// Dipanggil saat pintasan "Lihat Monitoring" / panel perhatian diketuk.
  /// `null` bila halaman dipakai sendiri (mis. pada pengujian).
  final VoidCallback? onOpenMonitoring;

  /// Pintasan "Catat Penjualan"/"Bahan Masuk" bila shell menyediakannya.
  final VoidCallback? onOpenStockEntry;

  /// Pintasan "Mulai Produksi" bila shell menyediakannya.
  final VoidCallback? onOpenProduction;

  /// Berubah setiap kali data berpeluang berubah; memicu muat ulang.
  final int refreshToken;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late final DashboardController _controller;

  @override
  void initState() {
    super.initState();
    _controller = DashboardController(
      repository: widget.repository ?? defaultDashboardRepository(),
    );
    _controller.addListener(_onChanged);
    _controller.load();
  }

  @override
  void didUpdateWidget(DashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _controller.load();
    }
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onChanged)
      ..dispose();
    super.dispose();
  }

  void _handleQuickAction(QuickAction action) {
    final VoidCallback? target = switch (action) {
      QuickAction.catatPenjualan ||
      QuickAction.bahanMasuk => widget.onOpenStockEntry,
      QuickAction.mulaiProduksi => widget.onOpenProduction,
    };
    if (target != null) {
      target();
      return;
    }
    context.showAppSnackBar(
      '${action.label}: fitur pencatatan ${action.label.toLowerCase()} akan '
      'tersedia pada modul berikutnya.',
      action: SnackBarAction(
        label: 'Tutup',
        onPressed: () => ScaffoldMessenger.of(context).hideCurrentSnackBar(),
      ),
    );
  }

  Future<void> _openChangePassword() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const ChangePasswordPage()),
    );
  }

  Future<void> _confirmLogout() async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Keluar dari akun?',
      message:
          'Sesi akan dihapus dari perangkat ini. Anda perlu masuk kembali '
          'untuk mengakses aplikasi.',
      confirmLabel: 'Keluar',
      cancelLabel: 'Batal',
      icon: Icons.logout_rounded,
    );
    if (!confirmed || !mounted) return;

    final AuthController? auth = AuthScope.maybeWatch(context);
    if (auth == null) return;
    await auth.logout();
    if (!mounted) return;
    context.showAppSnackBar('Anda telah keluar.');
  }

  @override
  Widget build(BuildContext context) {
    final AuthController? auth = AuthScope.maybeWatch(context);
    final AppUser? user = auth?.user;

    return Scaffold(
      backgroundColor: AppColors.sage,
      body: SafeArea(
        child: _controller.data == null
            ? (_controller.status == DashboardStatus.error
                  ? _DashboardError(
                      message:
                          _controller.errorMessage ?? 'Terjadi kesalahan.',
                      onRetry: _controller.load,
                    )
                  : _DashboardSkeleton(user: user))
            : _DashboardContent(
                controller: _controller,
                user: user,
                onRefresh: _controller.load,
                onQuickAction: _handleQuickAction,
                onChangePassword: _openChangePassword,
                onLogout: _confirmLogout,
                onOpenMonitoring: widget.onOpenMonitoring,
              ),
      ),
    );
  }
}

/* ------------------------------------------------------------------------- */
/* Konten utama                                                              */
/* ------------------------------------------------------------------------- */

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.controller,
    required this.user,
    required this.onRefresh,
    required this.onQuickAction,
    required this.onChangePassword,
    required this.onLogout,
    this.onOpenMonitoring,
  });

  final DashboardController controller;
  final AppUser? user;
  final Future<void> Function() onRefresh;
  final ValueChanged<QuickAction> onQuickAction;
  final VoidCallback onChangePassword;
  final VoidCallback onLogout;
  final VoidCallback? onOpenMonitoring;

  @override
  Widget build(BuildContext context) {
    final DashboardData data = controller.data!;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xl,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TopBar(
                user: user,
                date: data.serverTime,
                onRefresh: onRefresh,
                onChangePassword: onChangePassword,
                onLogout: onLogout,
                onOpenMonitoring: onOpenMonitoring,
              ),
              const SizedBox(height: AppSpacing.xl),
              const _SectionIntro(),
              const SizedBox(height: AppSpacing.lg),
              _StatsGrid(data: data),
              const SizedBox(height: AppSpacing.xl),
              const _SectionTitle(
                title: 'Aksi Cepat',
                subtitle: 'Pintasan pencatatan harian',
              ),
              const SizedBox(height: AppSpacing.md),
              QuickActionsRow(onAction: onQuickAction),
              const SizedBox(height: AppSpacing.xl),
              _MainGrid(
                data: data,
                controller: controller,
                onRangeChanged: controller.selectRange,
                onOpenMonitoring: onOpenMonitoring,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionIntro extends StatelessWidget {
  const _SectionIntro();

  @override
  Widget build(BuildContext context) {
    return const _SectionTitle(
      title: 'Ringkasan Hari Ini',
      subtitle: 'Kondisi stok, penjualan, dan produksi terkini',
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.user,
    required this.date,
    required this.onRefresh,
    required this.onChangePassword,
    required this.onLogout,
    this.onOpenMonitoring,
  });

  final AppUser? user;
  final DateTime date;
  final Future<void> Function() onRefresh;
  final VoidCallback onChangePassword;
  final VoidCallback onLogout;
  final VoidCallback? onOpenMonitoring;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final String name = user?.displayName ?? 'Pengrajin';

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool compact = constraints.maxWidth < 720;

        final Widget greeting = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Dashboard',
              style: text.bodySmall?.copyWith(
                color: AppColors.teal,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Halo, $name 👋',
              style: text.headlineMedium?.copyWith(
                fontSize: compact ? 24 : 28,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              DashboardFormat.dateLong(date),
              style: text.bodySmall?.copyWith(color: AppColors.textMuted),
            ),
          ],
        );

        final Widget actions = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onOpenMonitoring != null && !compact) ...[
              _MonitoringShortcut(onTap: onOpenMonitoring!),
              const SizedBox(width: AppSpacing.xs),
            ],
            _IconAction(
              tooltip: 'Muat ulang data',
              icon: Icons.refresh_rounded,
              onPressed: onRefresh,
            ),
            const SizedBox(width: AppSpacing.xs),
            _ProfileMenu(
              user: user,
              onChangePassword: onChangePassword,
              onLogout: onLogout,
            ),
          ],
        );

        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: greeting),
                  const SizedBox(width: AppSpacing.sm),
                  actions,
                ],
              ),
              if (onOpenMonitoring != null) ...[
                const SizedBox(height: AppSpacing.sm),
                _MonitoringShortcut(onTap: onOpenMonitoring!, expand: true),
              ],
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: greeting),
            const SizedBox(width: AppSpacing.md),
            actions,
          ],
        );
      },
    );
  }
}

/// Tombol pintasan ke halaman Monitoring.
class _MonitoringShortcut extends StatefulWidget {
  const _MonitoringShortcut({required this.onTap, this.expand = false});

  final VoidCallback onTap;
  final bool expand;

  @override
  State<_MonitoringShortcut> createState() => _MonitoringShortcutState();
}

class _MonitoringShortcutState extends State<_MonitoringShortcut> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Buka Monitoring',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 44,
            width: widget.expand ? double.infinity : null,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            decoration: BoxDecoration(
              color: _hovered ? AppColors.forest : AppColors.lime,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: Row(
              mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.monitor_heart_outlined,
                  size: 17,
                  color: _hovered ? AppColors.lime : AppColors.forest,
                ),
                const SizedBox(width: 6),
                Text(
                  'Lihat Monitoring',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: _hovered ? AppColors.white : AppColors.forest,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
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

class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.forest,
        side: BorderSide(color: AppColors.border),
        minimumSize: const Size(44, 44),
      ),
      icon: Icon(icon, size: 20),
    );
  }
}

class _ProfileMenu extends StatelessWidget {
  const _ProfileMenu({
    required this.user,
    required this.onChangePassword,
    required this.onLogout,
  });

  final AppUser? user;
  final VoidCallback onChangePassword;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final String initials = _initials(user?.displayName ?? 'Keikaicraft');

    return PopupMenuButton<String>(
      tooltip: 'Menu akun',
      offset: const Offset(0, 52),
      color: AppColors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card - 6),
        side: BorderSide(color: AppColors.hairline),
      ),
      onSelected: (value) {
        if (value == 'password') onChangePassword();
        if (value == 'logout') onLogout();
      },
      itemBuilder: (context) => <PopupMenuEntry<String>>[
        PopupMenuItem<String>(
          enabled: false,
          height: 54,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                user?.displayName ?? 'Pengrajin',
                style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                '@${user?.username ?? 'keikaicraft'}',
                style: text.bodySmall?.copyWith(color: AppColors.textMuted),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(
          value: 'password',
          child: _MenuRow(
            icon: Icons.password_rounded,
            label: 'Ganti password',
          ),
        ),
        const PopupMenuItem<String>(
          value: 'logout',
          child: _MenuRow(
            icon: Icons.logout_rounded,
            label: 'Keluar',
          ),
        ),
      ],
      child: Container(
        height: 44,
        padding: const EdgeInsets.only(left: 6, right: AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: AppColors.forest,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                initials,
                style: text.labelMedium?.copyWith(
                  color: AppColors.lime,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: Text(
                user?.displayName ?? 'Pengrajin',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 2),
            const Icon(Icons.expand_more_rounded, size: 18),
          ],
        ),
      ),
    );
  }

  String _initials(String value) {
    final List<String> parts =
        value.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'K';
    if (parts.length == 1) {
      return parts.first.characters.first.toUpperCase();
    }
    return (parts.first.characters.first + parts.last.characters.first)
        .toUpperCase();
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.teal),
        const SizedBox(width: AppSpacing.sm),
        Text(label),
      ],
    );
  }
}

/* ------------------------------------------------------------------------- */
/* Statistik                                                                 */
/* ------------------------------------------------------------------------- */

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final int lowCount = data.lowStockCount;
    final int outCount = data.outOfStockCount;
    final int running = data.runningProductionCount;
    final int pending = data.plannedProductionCount;
    final int productAlerts = data.productsNeedingAttention.length;

    final List<Widget> cards = <Widget>[
      DashboardStatCard(
        icon: Icons.inventory_2_outlined,
        label: 'Total Stok Produk Jadi',
        value: '${DashboardFormat.number(data.totalProductStock)} pcs',
        caption: 'dari ${data.products.length} jenis produk',
        footer: productAlerts == 0
            ? 'Semua produk tersedia'
            : '$productAlerts produk perlu restock',
        footerTone: productAlerts == 0
            ? KkStatFooterTone.positive
            : KkStatFooterTone.warning,
      ),
      DashboardStatCard(
        icon: Icons.warning_amber_rounded,
        label: 'Bahan Stok Menipis',
        value: '${DashboardFormat.number(lowCount)} bahan',
        caption: 'batas minimum tercapai',
        footer: outCount == 0
            ? 'Tidak ada bahan habis'
            : '$outCount bahan sudah habis',
        footerTone: outCount == 0
            ? KkStatFooterTone.neutral
            : KkStatFooterTone.danger,
        featured: true,
      ),
      DashboardStatCard(
        icon: Icons.payments_outlined,
        label: 'Penjualan Hari Ini',
        value: DashboardFormat.rupiah(data.totalRevenueToday),
        caption: '${data.totalUnitsSoldToday} produk terjual',
        footer: '${data.todaySales.length} transaksi tercatat',
        footerTone: KkStatFooterTone.positive,
        dark: true,
      ),
      DashboardStatCard(
        icon: Icons.precision_manufacturing_outlined,
        label: 'Produksi Berjalan',
        value: '${DashboardFormat.number(running)} batch',
        caption: 'sedang dikerjakan',
        footer: pending == 0
            ? 'Tidak ada batch terjadwal'
            : '$pending batch menunggu dimulai',
        footerTone: KkStatFooterTone.neutral,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        int columns;
        if (width >= 1000) {
          columns = 4;
        } else if (width >= 640) {
          columns = 2;
        } else {
          columns = 1;
        }
        const double gap = AppSpacing.md;
        final double itemWidth =
            (width - gap * (columns - 1)) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: <Widget>[
            for (final Widget card in cards)
              SizedBox(
                width: itemWidth,
                child: IntrinsicHeight(child: card),
              ),
          ],
        );
      },
    );
  }
}

/* ------------------------------------------------------------------------- */
/* Grid utama (grafik + kolom perhatian)                                     */
/* ------------------------------------------------------------------------- */

class _MainGrid extends StatelessWidget {
  const _MainGrid({
    required this.data,
    required this.controller,
    required this.onRangeChanged,
    this.onOpenMonitoring,
  });

  final DashboardData data;
  final DashboardController controller;
  final ValueChanged<DashboardRange> onRangeChanged;
  final VoidCallback? onOpenMonitoring;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool twoColumns = constraints.maxWidth >= 900;
        final Widget chartColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KkCard(
              child: SalesTrendChart(
                points: controller.activeTrend,
                range: controller.range,
                onRangeChanged: onRangeChanged,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            KkCard(
              child: ProductionCard(batches: data.runningProduction),
            ),
          ],
        );

        final Widget sideColumn = AttentionColumn(
          data: data,
          onOpenMonitoring: onOpenMonitoring,
        );

        if (!twoColumns) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              chartColumn,
              const SizedBox(height: AppSpacing.lg),
              sideColumn,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: chartColumn),
            const SizedBox(width: AppSpacing.lg),
            Expanded(flex: 2, child: sideColumn),
          ],
        );
      },
    );
  }
}

/* ------------------------------------------------------------------------- */
/* Judul bagian                                                              */
/* ------------------------------------------------------------------------- */

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: text.bodySmall?.copyWith(color: AppColors.textMuted),
        ),
      ],
    );
  }
}

/* ------------------------------------------------------------------------- */
/* Status: memuat & galat                                                    */
/* ------------------------------------------------------------------------- */

class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton({required this.user});

  final AppUser? user;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xl,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Halo, ${user?.displayName ?? 'Pengrajin'} 👋',
                style: text.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              const Center(
                child: SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(strokeWidth: 2.6),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Center(
                child: Text(
                  'Memuat data dashboard…',
                  style: text.bodySmall?.copyWith(color: AppColors.textMuted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: KkCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.cloud_off_rounded,
                    color: AppColors.danger,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Dashboard belum bisa dimuat',
                  textAlign: TextAlign.center,
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: text.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
