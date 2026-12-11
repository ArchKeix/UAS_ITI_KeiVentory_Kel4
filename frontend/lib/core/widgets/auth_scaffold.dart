import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Kerangka layar responsif untuk halaman autentikasi.
///
/// Latar Soft Sage dengan ornamen geometris halus pada layar lebar, konten
/// terpusat dengan lebar maksimum, dan scroll saat tinggi layar terbatas.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.child,
    this.maxWidth = AppSizes.formMaxWidth,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.xxl,
    ),
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(color: AppColors.sage),
        child: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              const IgnorePointer(child: _SoftBackdrop()),
              Center(
                child: SingleChildScrollView(
                  padding: padding,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: child,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ornamen lembut: lingkaran dan titik geometris yang tidak mengganggu.
class _SoftBackdrop extends StatelessWidget {
  const _SoftBackdrop();

  @override
  Widget build(BuildContext context) {
    final Size screen = MediaQuery.sizeOf(context);
    final bool isWide = screen.width >= AppSizes.desktopBreakpoint;

    return Stack(
      children: [
        Positioned(
          top: -110,
          right: -80,
          child: _Blob(size: isWide ? 340 : 220),
        ),
        Positioned(
          bottom: -140,
          left: -90,
          child: _Blob(
            size: isWide ? 380 : 240,
            color: AppColors.teal.withValues(alpha: 0.08),
          ),
        ),
        Positioned(
          top: screen.height * 0.18,
          left: isWide ? 72 : 20,
          child: const _DotGrid(columns: 4, rows: 4, color: AppColors.teal),
        ),
        Positioned(
          bottom: screen.height * 0.14,
          right: isWide ? 96 : 28,
          child: const _DotGrid(
            columns: 3,
            rows: 3,
            color: AppColors.forest,
            spacing: 12,
          ),
        ),
        Positioned(
          top: isWide ? 140 : 96,
          right: isWide ? 150 : 34,
          child: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: AppColors.lime,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
      ],
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.size, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color ?? AppColors.lime.withValues(alpha: 0.12),
      ),
    );
  }
}

class _DotGrid extends StatelessWidget {
  const _DotGrid({
    required this.columns,
    required this.rows,
    required this.color,
    this.spacing = 14,
  });

  final int columns;
  final int rows;
  final Color color;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.16,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: List<Widget>.generate(rows, (row) {
          return Padding(
            padding: EdgeInsets.only(bottom: row == rows - 1 ? 0 : spacing),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List<Widget>.generate(columns, (col) {
                return Padding(
                  padding: EdgeInsets.only(
                    right: col == columns - 1 ? 0 : spacing,
                  ),
                  child: Container(
                    width: 3,
                    height: 3,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                );
              }),
            ),
          );
        }),
      ),
    );
  }
}
