import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/kk_card.dart';
import '../../../../core/widgets/kk_section_header.dart';
import '../../../../core/widgets/kk_status_chip.dart';
import '../../domain/dashboard_data.dart';
import '../dashboard_format.dart';

/// Panel yang mencakup daftar bahan perlu perhatian, peringatan stok produk,
/// dan pesanan custom mendekati tenggat — dikelompokkan dalam satu kolom agar
/// tata letak desktop tetap seimbang.
class AttentionColumn extends StatelessWidget {
  const AttentionColumn({super.key, required this.data, this.onOpenMonitoring});

  final DashboardData data;

  /// Bila diisi, panel dapat diketuk untuk membuka Monitoring.
  final VoidCallback? onOpenMonitoring;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _MaterialsCard(data: data, onOpen: onOpenMonitoring),
        const SizedBox(height: AppSpacing.lg),
        _AlertsCard(data: data, onOpen: onOpenMonitoring),
        const SizedBox(height: AppSpacing.lg),
        _OrdersCard(data: data),
      ],
    );
  }
}

/* ------------------------------------------------------------------------- */
/* Bahan perlu perhatian                                                     */
/* ------------------------------------------------------------------------- */

class _MaterialsCard extends StatelessWidget {
  const _MaterialsCard({required this.data, this.onOpen});

  final DashboardData data;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final List<DashboardMaterial> items = data.attentionMaterials;
    final TextTheme text = Theme.of(context).textTheme;

    return KkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardHeader(
            title: 'Bahan Perlu Perhatian',
            subtitle:
                '${data.lowStockCount} menipis · '
                '${data.outOfStockCount} habis',
            onOpen: onOpen,
          ),
          const SizedBox(height: AppSpacing.md),
          if (items.isEmpty)
            const _EmptyState(
              icon: Icons.check_circle_outline_rounded,
              message: 'Semua bahan memiliki stok yang aman.',
            )
          else
            for (int i = 0; i < items.length; i++) ...[
              _MaterialRow(material: items[i]),
              if (i != items.length - 1)
                const Divider(height: AppSpacing.lg + 4),
            ],
          if (items.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Segera catat pembelian bahan agar produksi tidak tertunda.',
              style: text.bodySmall?.copyWith(color: AppColors.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

class _MaterialRow extends StatelessWidget {
  const _MaterialRow({required this.material});

  final DashboardMaterial material;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool empty = material.status == StockStatus.habis;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: empty
                    ? AppColors.danger.withValues(alpha: 0.08)
                    : const Color(0xFFFDF2CF),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                empty
                    ? Icons.remove_shopping_cart_outlined
                    : Icons.inventory_2_outlined,
                size: 18,
                color: empty ? AppColors.danger : const Color(0xFF8A6100),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    material.name,
                    style: text.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'Sisa ${DashboardFormat.quantity(material.stock)} '
                    '${material.unit.label} · min '
                    '${DashboardFormat.quantity(material.minStock)} '
                    '${material.unit.label}',
                    style: text.bodySmall?.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            KkStatusChip(
              label: material.status.label,
              tone: empty ? KkChipTone.danger : KkChipTone.lime,
              icon: empty ? Icons.error_outline_rounded : null,
            ),
          ],
        ),
        const SizedBox(height: 8),
        _Meter(ratio: material.fillRatio, danger: empty),
      ],
    );
  }
}

/// Batang isi stok (terhadap 2× batas minimum) dengan warna status.
class _Meter extends StatelessWidget {
  const _Meter({required this.ratio, required this.danger});

  final double ratio;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Container(
            height: 6,
            color: AppColors.forest.withValues(alpha: 0.07),
            alignment: Alignment.centerLeft,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOut,
              width: constraints.maxWidth * ratio.clamp(0.02, 1.0),
              height: 6,
              decoration: BoxDecoration(
                color: danger ? AppColors.danger : const Color(0xFFE0B100),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
          );
        },
      ),
    );
  }
}

/* ------------------------------------------------------------------------- */
/* Peringatan stok habis/menipis (produk jadi)                               */
/* ------------------------------------------------------------------------- */

class _AlertsCard extends StatelessWidget {
  const _AlertsCard({required this.data, this.onOpen});

  final DashboardData data;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final List<DashboardProduct> products = data.productsNeedingAttention;
    final int outOfStock = products
        .where((p) => p.status == StockStatus.habis)
        .length;

    return KkCard(
      color: AppColors.forest,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.lime.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.notifications_active_outlined,
                  size: 19,
                  color: AppColors.lime,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Peringatan Stok',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '$outOfStock produk habis · '
                      '${products.length - outOfStock} menipis',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.white.withValues(alpha: 0.66),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (onOpen != null)
                _OpenArrow(
                  tooltip: 'Buka Monitoring produk',
                  onTap: onOpen!,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (products.isEmpty)
            Text(
              'Tidak ada produk dengan stok kritis.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.white.withValues(alpha: 0.7),
              ),
            )
          else
            for (final DashboardProduct product in products)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Row(
                  children: [
                    Icon(
                      product.status == StockStatus.habis
                          ? Icons.cancel_outlined
                          : Icons.warning_amber_rounded,
                      size: 16,
                      color: product.status == StockStatus.habis
                          ? const Color(0xFFFFB4A8)
                          : AppColors.lime,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        product.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      product.status == StockStatus.habis
                          ? 'Habis'
                          : '${product.stock} pcs',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppColors.white.withValues(alpha: 0.72),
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

/* ------------------------------------------------------------------------- */
/* Pesanan custom mendekati tenggat                                          */
/* ------------------------------------------------------------------------- */

class _OrdersCard extends StatelessWidget {
  const _OrdersCard({required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    final List<CustomOrder> orders = data.upcomingOrders;

    return KkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardHeader(
            title: 'Pesanan Mendekati Tenggat',
            subtitle: '${orders.length} pesanan custom ≤ 3 hari',
          ),
          const SizedBox(height: AppSpacing.md),
          if (orders.isEmpty)
            const _EmptyState(
              icon: Icons.event_available_outlined,
              message: 'Belum ada pesanan yang mendekati tenggat.',
            )
          else
            for (int i = 0; i < orders.length; i++) ...[
              _OrderRow(order: orders[i], today: data.serverTime),
              if (i != orders.length - 1)
                const Divider(height: AppSpacing.lg + 4),
            ],
        ],
      ),
    );
  }
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({required this.order, required this.today});

  final CustomOrder order;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final int days = order.daysUntil(today);
    final bool urgent = days <= 1;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: 6,
          ),
          constraints: const BoxConstraints(minWidth: 52),
          decoration: BoxDecoration(
            color: urgent
                ? AppColors.danger.withValues(alpha: 0.08)
                : AppColors.sage,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            children: [
              Text(
                DashboardFormat.dateDayMonth(order.deadline),
                style: text.labelMedium?.copyWith(
                  color: urgent ? AppColors.danger : AppColors.forest,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                DashboardFormat.deadline(days),
                style: text.bodySmall?.copyWith(
                  color: urgent ? AppColors.danger : AppColors.textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                order.customerName,
                style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 1),
              Text(
                order.description,
                style: text.bodySmall?.copyWith(
                  color: AppColors.textMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        KkStatusChip(
          label: '${order.quantity} pcs',
          tone: KkChipTone.teal,
        ),
      ],
    );
  }
}

/* ------------------------------------------------------------------------- */
/* Bagian umum                                                               */
/* ------------------------------------------------------------------------- */

class _CardHeader extends StatelessWidget {
  const _CardHeader({
    required this.title,
    required this.subtitle,
    this.onOpen,
  });

  final String title;
  final String subtitle;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    return KkSectionHeader(
      title: title,
      subtitle: subtitle,
      dense: true,
      trailing: onOpen == null
          ? null
          : _OpenArrow(
              tooltip: 'Buka Monitoring bahan',
              onTap: onOpen!,
            ),
    );
  }
}

/// Panah kecil untuk membuka halaman Monitoring.
class _OpenArrow extends StatelessWidget {
  const _OpenArrow({required this.tooltip, required this.onTap});

  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      splashRadius: 18,
      iconSize: 18,
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        backgroundColor: AppColors.white.withValues(alpha: 0.10),
        foregroundColor: AppColors.lime,
        minimumSize: const Size(32, 32),
        padding: EdgeInsets.zero,
      ),
      icon: const Icon(Icons.arrow_forward_rounded),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.teal),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            message,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppColors.textMuted,
            ),
          ),
        ),
      ],
    );
  }
}
