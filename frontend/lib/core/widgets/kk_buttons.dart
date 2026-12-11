import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Tombol utama — Minimalist & Modern.
///
/// Latar forest solid dengan teks putih, sudut membulat, dan bayangan lembut
/// berwarna lime. Saat ditekan, tombol mengecil sedikit sebagai umpan balik.
class KkPrimaryButton extends StatefulWidget {
  const KkPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.icon,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final bool expand;

  @override
  State<KkPrimaryButton> createState() => _KkPrimaryButtonState();
}

class _KkPrimaryButtonState extends State<KkPrimaryButton> {
  bool _pressed = false;
  bool _hovered = false;

  bool get _enabled => widget.onPressed != null && !widget.isLoading;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool active = _enabled;
    final bool pressed = _pressed && active;

    final Color background = !active
        ? AppColors.forest.withValues(alpha: 0.10)
        : _hovered
        ? const Color(0xFF1B3325)
        : AppColors.forest;
    final Color foreground = active
        ? AppColors.white
        : AppColors.forest.withValues(alpha: 0.4);

    final Widget content = widget.isLoading
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: AppColors.lime.withValues(alpha: 0.9),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: foreground,
                    fontSize: 15,
                  ),
                ),
              ),
              if (widget.icon != null) ...[
                const SizedBox(width: AppSpacing.xs),
                Icon(widget.icon, size: 18, color: foreground),
              ],
            ],
          );

    return Semantics(
      button: true,
      enabled: active,
      label: widget.label,
      child: MouseRegion(
        cursor: active ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: active ? (_) => setState(() => _hovered = true) : null,
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTapDown: active ? (_) => setState(() => _pressed = true) : null,
          onTapCancel: active ? () => setState(() => _pressed = false) : null,
          onTapUp: active ? (_) => setState(() => _pressed = false) : null,
          onTap: active ? widget.onPressed : null,
          child: AnimatedScale(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            scale: pressed ? 0.985 : 1,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              curve: Curves.easeOut,
              width: widget.expand ? double.infinity : null,
              height: 52,
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(AppRadius.button),
                boxShadow: active
                    ? (_pressed ? const <BoxShadow>[] : AppColors.buttonShadow)
                    : null,
              ),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

/// Tombol sekunder — latar transparan, border tipis, ikon teal.
class KkSecondaryButton extends StatefulWidget {
  const KkSecondaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;

  @override
  State<KkSecondaryButton> createState() => _KkSecondaryButtonState();
}

class _KkSecondaryButtonState extends State<KkSecondaryButton> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool active = widget.onPressed != null;
    final Color foreground = active
        ? AppColors.forest
        : AppColors.forest.withValues(alpha: 0.4);

    return Semantics(
      button: true,
      enabled: active,
      label: widget.label,
      child: MouseRegion(
        cursor: active ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: active ? (_) => setState(() => _hovered = true) : null,
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTapDown: active ? (_) => setState(() => _pressed = true) : null,
          onTapCancel: active ? () => setState(() => _pressed = false) : null,
          onTapUp: active ? (_) => setState(() => _pressed = false) : null,
          onTap: widget.onPressed,
          child: AnimatedScale(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            scale: _pressed && active ? 0.985 : 1,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              curve: Curves.easeOut,
              width: widget.expand ? double.infinity : null,
              height: AppSizes.minTouchTarget,
              decoration: BoxDecoration(
                color: _hovered && active
                    ? AppColors.surfaceMuted
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadius.button),
                border: Border.all(
                  color: active
                      ? AppColors.border
                      : AppColors.border.withValues(alpha: 0.5),
                ),
              ),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.icon != null) ...[
                    Icon(
                      widget.icon,
                      size: 17,
                      color: active
                          ? AppColors.teal
                          : AppColors.teal.withValues(alpha: 0.4),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                  ],
                  Flexible(
                    child: Text(
                      widget.label,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: foreground,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
