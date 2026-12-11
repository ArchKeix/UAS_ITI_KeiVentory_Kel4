import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';

/// Jenis aksi cepat pada Dashboard.
enum QuickAction {
  catatPenjualan(
    'Catat Penjualan',
    'Tambah transaksi hari ini',
    Icons.point_of_sale_rounded,
  ),
  bahanMasuk(
    'Bahan Masuk',
    'Perbarui stok bahan baku',
    Icons.inventory_2_outlined,
  ),
  mulaiProduksi(
    'Mulai Produksi',
    'Jalankan batch baru',
    Icons.precision_manufacturing_outlined,
  );

  const QuickAction(this.label, this.description, this.icon);

  final String label;
  final String description;
  final IconData icon;
}

/// Deretan pintasan aksi cepat (3 tombol tile).
///
/// Responsif: horizontal pada layar lebar, bertumpuk pada layar sempit.
class QuickActionsRow extends StatelessWidget {
  const QuickActionsRow({super.key, required this.onAction});

  final ValueChanged<QuickAction> onAction;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool stacked = constraints.maxWidth < 640;
        final List<Widget> tiles = <Widget>[
          for (final QuickAction action in QuickAction.values)
            QuickActionTile(action: action, onTap: () => onAction(action)),
        ];

        if (stacked) {
          return Column(
            children: <Widget>[
              for (int i = 0; i < tiles.length; i++) ...[
                tiles[i],
                if (i != tiles.length - 1) const SizedBox(height: AppSpacing.sm),
              ],
            ],
          );
        }

        // `stretch` akan memaksa tinggi tak terbatas di dalam scroll view,
        // sehingga tinggi tile disamakan lewat `IntrinsicHeight`.
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < tiles.length; i++) ...[
                Expanded(child: tiles[i]),
                if (i != tiles.length - 1) const SizedBox(width: AppSpacing.md),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Satu tile aksi cepat dengan ikon, label, dan keterangan singkat.
class QuickActionTile extends StatefulWidget {
  const QuickActionTile({super.key, required this.action, required this.onTap});

  final QuickAction action;
  final VoidCallback onTap;

  @override
  State<QuickActionTile> createState() => _QuickActionTileState();
}

class _QuickActionTileState extends State<QuickActionTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      label: widget.action.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: _hovered ? AppColors.fieldHover : AppColors.white,
              borderRadius: BorderRadius.circular(AppRadius.card - 4),
              border: Border.all(
                color: _hovered
                    ? AppColors.teal.withValues(alpha: 0.45)
                    : AppColors.border,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.lime.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    widget.action.icon,
                    size: 21,
                    color: AppColors.forest,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.action.label,
                        style: text.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.action.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Icon(
                  Icons.arrow_forward_rounded,
                  size: 18,
                  color: _hovered
                      ? AppColors.teal
                      : AppColors.forest.withValues(alpha: 0.3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
