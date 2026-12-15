import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/kk_card.dart';
import '../../../../core/widgets/kk_section_header.dart';
import '../../../inventory/presentation/inventory_scope.dart';
import '../../application/notification_controller.dart';
import '../../data/notification_repository.dart';
import '../../domain/inventory_notification.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, this.repository});

  /// Dapat diinjeksi pada pengujian; default mengikuti `API_BASE_URL`
  /// (backend) atau snapshot lokal.
  final NotificationRepository? repository;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  NotificationController? _controller;
  bool _showUnreadOnly = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final NotificationRepository? repository =
        widget.repository ??
        defaultNotificationRepository(
          snapshot: InventoryScope.watch(context).snapshot,
        );
    if (repository == null) return;
    _controller = NotificationController(repository: repository)..load();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final NotificationController? controller = _controller;
    if (controller == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.teal),
      );
    }
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final items = controller.notifications
            .where((item) => !_showUnreadOnly || !item.isRead)
            .toList();
        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 760;
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: wide ? 32 : 16, vertical: wide ? 28 : 20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1040),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      KkSectionHeader(
                        title: 'Pusat Notifikasi',
                        subtitle: 'Pantau stok dan pengingat operasional',
                        trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Muat ulang notifikasi',
                            onPressed: () => controller.load(),
                            icon: const Icon(Icons.refresh_rounded, size: 20),
                            color: AppColors.teal,
                          ),
                          _UnreadBadge(count: controller.unreadCount),
                        ],
                      ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      _NotificationControls(
                        showUnreadOnly: _showUnreadOnly,
                        onUnreadChanged: (value) => setState(() => _showUnreadOnly = value),
                        onMarkAllRead: controller.markAllRead,
                        enabled: controller.isEnabled,
                        onTypeChanged: controller.toggleType,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (controller.status == NotificationStatus.error)
                        KkCard(
                          child: EmptyState(
                            icon: Icons.cloud_off_rounded,
                            title: 'Notifikasi gagal dimuat',
                            message:
                                controller.errorMessage ??
                                'Periksa koneksi lalu coba lagi.',
                          ),
                        )
                      else if (items.isEmpty)
                        const KkCard(child: EmptyState(
                          icon: Icons.notifications_off_outlined,
                          title: 'Tidak ada notifikasi',
                          message: 'Notifikasi baru akan muncul saat stok perlu perhatian atau ada pengingat.',
                        ))
                      else
                        for (final item in items) ...[
                          _NotificationTile(
                            notification: item,
                            onTap: () {
                              if (item.isRead) {
                                controller.markUnread(item.id);
                              } else {
                                controller.markRead(item.id);
                              }
                            },
                          ),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(color: AppColors.lime.withValues(alpha: .34), borderRadius: BorderRadius.circular(30)),
    child: Text('$count belum dibaca', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: AppColors.forest, fontWeight: FontWeight.w700)),
  );
}

class _NotificationControls extends StatelessWidget {
  const _NotificationControls({required this.showUnreadOnly, required this.onUnreadChanged, required this.onMarkAllRead, required this.enabled, required this.onTypeChanged});
  final bool showUnreadOnly;
  final ValueChanged<bool> onUnreadChanged;
  final VoidCallback onMarkAllRead;
  final bool Function(InventoryNotificationType) enabled;
  final void Function(InventoryNotificationType, bool) onTypeChanged;

  @override
  Widget build(BuildContext context) => KkCard(
    padding: const EdgeInsets.all(AppSpacing.md),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, runSpacing: 6, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          Switch(value: showUnreadOnly, onChanged: onUnreadChanged, activeThumbColor: AppColors.teal),
          const Text('Belum dibaca saja'),
        ]),
        TextButton.icon(onPressed: onMarkAllRead, icon: const Icon(Icons.done_all_rounded, size: 18), label: const Text('Tandai semua dibaca')),
      ]),
      const Divider(height: AppSpacing.md),
      Text('Jenis notifikasi', style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      Wrap(spacing: 8, runSpacing: 0, children: [
        for (final type in InventoryNotificationType.values)
          FilterChip(label: Text(type.label), selected: enabled(type), onSelected: (value) => onTypeChanged(type, value), selectedColor: AppColors.sage, checkmarkColor: AppColors.teal),
      ]),
    ]),
  );
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});
  final InventoryNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool urgent = notification.type == InventoryNotificationType.outOfStock;
    final Color accent = urgent ? AppColors.danger : AppColors.teal;
    final IconData icon = switch (notification.type) {
      InventoryNotificationType.outOfStock => Icons.remove_shopping_cart_outlined,
      InventoryNotificationType.lowStock => Icons.inventory_2_outlined,
      InventoryNotificationType.orderReminder => Icons.event_note_outlined,
      InventoryNotificationType.dailyTransaction => Icons.edit_note_rounded,
    };
    return KkCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 42, height: 42, decoration: BoxDecoration(color: accent.withValues(alpha: .1), borderRadius: BorderRadius.circular(13)), child: Icon(icon, color: accent, size: 20)),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: Text(notification.title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: notification.isRead ? FontWeight.w600 : FontWeight.w800))), if (!notification.isRead) Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.teal, shape: BoxShape.circle))]),
              const SizedBox(height: 4),
              Text(notification.message, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted)),
              const SizedBox(height: 8),
              Text('${notification.type.label} · ${_timeLabel(notification.createdAt)}', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppColors.textMuted)),
            ])),
            const SizedBox(width: AppSpacing.xs),
            Icon(notification.isRead ? Icons.mark_email_read_outlined : Icons.mark_email_unread_outlined, color: notification.isRead ? AppColors.textMuted : AppColors.teal, size: 19),
          ]),
        ),
      ),
    );
  }

  String _timeLabel(DateTime date) => '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}
