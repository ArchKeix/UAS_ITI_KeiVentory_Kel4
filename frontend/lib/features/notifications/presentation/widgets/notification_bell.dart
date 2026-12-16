import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../inventory/application/inventory_controller.dart';
import '../../../inventory/presentation/inventory_scope.dart';
import '../../application/notification_controller.dart';
import '../../data/notification_repository.dart';
import '../pages/notifications_page.dart';

/// Lonceng notifikasi untuk bilah atas Beranda.
///
/// Pusat notifikasi tidak lagi menjadi menu sidebar. Ikon ini menjadi satu-
/// satunya pintu masuknya: lencana menunjukkan jumlah notifikasi yang belum
/// dibaca, dan mengetuknya membuka [NotificationsPage] sebagai halaman penuh.
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key, this.repository});

  /// Dapat diinjeksi pada pengujian; default mengikuti `API_BASE_URL`
  /// (backend) atau snapshot inventaris lokal.
  final NotificationRepository? repository;

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  NotificationController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final NotificationRepository? repository =
        widget.repository ??
        defaultNotificationRepository(
          snapshot: InventoryScope.maybeWatch(context)?.snapshot,
        );
    if (repository == null) return;
    _controller = NotificationController(repository: repository)..load();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final InventoryController? inventory = InventoryScope.maybeRead(context);
    final Widget page = NotificationsPage(
      repository: widget.repository,
      standalone: true,
    );
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => inventory == null
            ? page
            : InventoryScope(controller: inventory, child: page),
      ),
    );
    if (!mounted) return;
    // Status baca dapat berubah di halaman notifikasi; segarkan lencana.
    await _controller?.load();
  }

  @override
  Widget build(BuildContext context) {
    final NotificationController? controller = _controller;
    final int unread = controller?.unreadCount ?? 0;

    return AnimatedBuilder(
      animation: controller ?? const AlwaysStoppedAnimation<double>(0),
      builder: (context, _) => Semantics(
        button: true,
        label: unread == 0
            ? 'Notifikasi, tidak ada yang belum dibaca'
            : 'Notifikasi, $unread belum dibaca',
        child: Tooltip(
          message: 'Notifikasi',
          child: IconButton(
            onPressed: _open,
            style: IconButton.styleFrom(
              backgroundColor: AppColors.white,
              foregroundColor: AppColors.forest,
              side: BorderSide(color: AppColors.border),
              minimumSize: const Size(44, 44),
            ),
            icon: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                const Icon(Icons.notifications_none_rounded, size: 20),
                if (unread > 0)
                  Positioned(
                    top: -5,
                    right: -6,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 17),
                      height: 17,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.danger,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(color: AppColors.white, width: 1.5),
                      ),
                      child: Text(
                        unread > 9 ? '9+' : '$unread',
                        style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 10,
                          height: 1,
                          fontWeight: FontWeight.w800,
                        ),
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
