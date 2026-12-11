import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Field form dengan label di atas, teks bantuan, dan pesan validasi.
///
/// Mendukung mode password dengan tombol tampilkan/sembunyikan.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.label,
    required this.controller,
    this.focusNode,
    this.hint,
    this.helper,
    this.prefixIcon,
    this.keyboardType,
    this.textInputAction,
    this.validator,
    this.obscure = false,
    this.autofillHints,
    this.enabled = true,
    this.autofocus = false,
    this.onSubmitted,
    this.onChanged,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.liveValidate = true,
  });

  final String label;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String? hint;
  final String? helper;
  final IconData? prefixIcon;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final FormFieldValidator<String>? validator;

  /// Mode password: teks disamarkan dan tersedia tombol mata.
  final bool obscure;
  final Iterable<String>? autofillHints;
  final bool enabled;
  final bool autofocus;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;

  /// Validasi ulang otomatis setelah field disentuh. Di Chrome, autofill
  /// bawaan browser juga memicu validasi lewat [onChanged].
  final bool liveValidate;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  bool _obscured = true;
  bool _touched = false;

  @override
  void initState() {
    super.initState();
    _obscured = widget.obscure;
  }

  void _handleChanged(String value) {
    final bool becameUntouched = _touched && value.isEmpty;
    if (!_touched || becameUntouched) {
      setState(() => _touched = true);
    }
    widget.onChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: AppColors.forest.withValues(alpha: 0.72),
            fontSize: 13,
            letterSpacing: 0.1,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        TextFormField(
          controller: widget.controller,
          focusNode: widget.focusNode,
          enabled: widget.enabled,
          autofocus: widget.autofocus,
          obscureText: widget.obscure && _obscured,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          autofillHints: widget.autofillHints,
          textCapitalization: widget.textCapitalization,
          inputFormatters: widget.inputFormatters,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w500,
            fontSize: 15,
          ),
          cursorColor: AppColors.teal,
          cursorWidth: 1.6,
          cursorRadius: const Radius.circular(2),
          autovalidateMode: widget.liveValidate && _touched
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          validator: widget.validator,
          onChanged: _handleChanged,
          onFieldSubmitted: widget.onSubmitted,
          decoration: InputDecoration(
            hintText: widget.hint,
            helperText: widget.helper,
            helperMaxLines: 2,
            errorMaxLines: 3,
            prefixIcon: widget.prefixIcon == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(
                      left: AppSpacing.md - 2,
                      right: AppSpacing.xs,
                    ),
                    child: Icon(widget.prefixIcon, size: 19),
                  ),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 40,
              minHeight: 40,
            ),
            suffixIcon: widget.obscure
                ? Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xxs),
                    child: IconButton(
                      tooltip: _obscured
                          ? 'Tampilkan password'
                          : 'Sembunyikan password',
                      splashRadius: 20,
                      onPressed: () => setState(() => _obscured = !_obscured),
                      icon: Icon(
                        _obscured
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 19,
                      ),
                    ),
                  )
                : null,
          ),
        ),
      ],
    );
  }
}
