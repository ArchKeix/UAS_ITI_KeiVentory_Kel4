import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/kk_card.dart';
import '../../../../core/widgets/kk_section_header.dart';
import '../../../../core/widgets/kk_status_chip.dart';
import '../../../inventory/presentation/inventory_scope.dart';
import '../../application/notification_controller.dart';
import '../../data/notification_repository.dart';
import '../../domain/inventory_notification.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({
    super.key,
    this.repository,
    this.standalone = false,
  });

  /// Dapat diinjeksi pada pengujian; default mengikuti `API_BASE_URL`
  /// (backend) atau snapshot lokal.
  final NotificationRepository? repository;

  /// `true` bila halaman dibuka dari lonceng Beranda (punya tombol kembali).
  final bool standalone;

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

  @override
  Widget build(BuildContext context) {
    final NotificationController? controller = _controller;
    if (controller == null) {
      // Tanpa sumber notifikasi (mis. build tanpa `API_BASE_URL` dan tanpa
      // snapshot) halaman tetap menampilkan penjelasan, bukan spinner abadi.
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: KkCard(
            child: EmptyState(
              icon: Icons.notifications_off_outlined,
              title: 'Notifikasi belum tersedia',
              message:
                  'Hubungkan aplikasi ke server atau muat data inventaris '
                  'agar notifikasi dapat ditampilkan.',
              action: widget.standalone
                  ? TextButton.icon(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: const Text('Kembali'),
                    )
                  : null,
            ),
          ),
        ),
      );
    }
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final List<InventoryNotification> items = controller.notifications
            .where((item) => !_showUnreadOnly || !item.isRead)
            .toList();
        return LayoutBuilder(
          builder: (context, constraints) {
            final bool wide = constraints.maxWidth >= 760;
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: wide ? 32 : 16,
                vertical: wide ? 28 : 20,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1040),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _Header(
                        unread: controller.unreadCount,
                        onBack: widget.standalone
                            ? () => Navigator.of(context).maybePop()
                            : null,
                        onRefresh: controller.load,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      _NotificationControls(
                        showUnreadOnly: _showUnreadOnly,
                        onUnreadChanged: (value) =>
                            setState(() => _showUnreadOnly = value),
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
                        const KkCard(
                          child: EmptyState(
                            icon: Icons.notifications_off_outlined,
                            title: 'Tidak ada notifikasi',
                            message:
                                'Notifikasi baru akan muncul saat stok perlu '
                                'perhatian atau ada pengingat.',
                          ),
                        )
                      else
                        for (final InventoryNotification item in items) ...[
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

class _Header extends StatelessWidget {
  const _Header({
    required this.unread,
    required this.onRefresh,
    this.onBack,
  });

  final int unread;
  final Future<void> Function() onRefresh;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final Widget title = KkSectionHeader(
      title: 'Pusat Notifikasi',
      subtitle: 'Pantau stok dan pengingat operasional',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          IconButton(
            tooltip: 'Muat ulang notifikasi',
            onPressed: () => onRefresh(),
            icon: const Icon(Icons.refresh_rounded, size: 20),
            color: AppColors.teal,
          ),
          _UnreadBadge(count: unread),
        ],
      ),
    );

    if (onBack == null) return title;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_rounded, size: 18),
            label: const Text('Kembali'),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        title,
      ],
    );
  }
}

class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: AppColors.lime.withValues(alpha: .34),
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    child: Text(
      '$count belum dibaca',
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        color: AppColors.forest,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _NotificationControls extends StatelessWidget {
  const _NotificationControls({
    required this.showUnreadOnly,
    required this.onUnreadChanged,
    required this.onMarkAllRead,
    required this.enabled,
    required this.onTypeChanged,
  });

  final bool showUnreadOnly;
  final ValueChanged<bool> onUnreadChanged;
  final VoidCallback onMarkAllRead;
  final bool Function(InventoryNotificationType) enabled;
  final void Function(InventoryNotificationType, bool) onTypeChanged;

  @override
  Widget build(BuildContext context) => KkCard(
    padding: const EdgeInsets.all(AppSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 6,
          children: <Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Switch(
                  value: showUnreadOnly,
                  onChanged: onUnreadChanged,
                  activeThumbColor: AppColors.teal,
                ),
                const Text('Belum dibaca saja'),
              ],
            ),
            TextButton.icon(
              onPressed: onMarkAllRead,
              icon: const Icon(Icons.done_all_rounded, size: 18),
              label: const Text('Tandai semua dibaca'),
            ),
          ],
        ),
        const Divider(height: AppSpacing.md),
        Text(
          'Jenis notifikasi',
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: <Widget>[
            for (final InventoryNotificationType type
                in InventoryNotificationType.values)
              FilterChip(
                label: Text(type.label),
                selected: enabled(type),
                onSelected: (value) => onTypeChanged(type, value),
                selectedColor: AppColors.sage,
                checkmarkColor: AppColors.teal,
              ),
          ],
        ),
      ],
    ),
  );
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final InventoryNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool urgent =
        notification.type == InventoryNotificationType.outOfStock;
    final Color accent = urgent ? AppColors.danger : AppColors.teal;
    final IconData icon = switch (notification.type) {
      InventoryNotificationType.outOfStock =>
        Icons.remove_shopping_cart_outlined,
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
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: accent, size: 20),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      notification.title,
                      style: text.titleSmall?.copyWith(
                        fontWeight: notification.isRead
                            ? FontWeight.w600
                            : FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notification.message,
                      style: text.bodyMedium?.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        KkStatusChip(
                          label: notification.type.label,
                          tone: urgent ? KkChipTone.danger : KkChipTone.teal,
                        ),
                        Text(
                          _timeLabel(notification.createdAt),
                          style: text.labelSmall?.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Tooltip(
                message: notification.isRead
                    ? 'Tandai belum dibaca'
                    : 'Tandai sudah dibaca',
                child: Icon(
                  notification.isRead
                      ? Icons.mark_email_read_outlined
                      : Icons.mark_email_unread_outlined,
                  color: notification.isRead
                      ? AppColors.textMuted
                      : AppColors.teal,
                  size: 19,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _timeLabel(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
}