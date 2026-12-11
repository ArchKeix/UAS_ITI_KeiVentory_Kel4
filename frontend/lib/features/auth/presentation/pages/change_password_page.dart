import 'package:material_ui/material_ui.dart';

import '../../../../app/auth_scope.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/auth_scaffold.dart';
import '../../../../core/widgets/feedback.dart';
import '../../../../core/widgets/kk_buttons.dart';
import '../../../../core/widgets/kk_card.dart';
import '../../domain/auth_validators.dart';
import '../widgets/inline_error.dart';

/// Halaman Ganti Password: password lama, baru, dan konfirmasi.
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _current = TextEditingController();
  final TextEditingController _next = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  final FocusNode _nextFocus = FocusNode();
  final FocusNode _confirmFocus = FocusNode();

  String? _serverError;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    _nextFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _serverError = null);

    if (!(_formKey.currentState?.validate() ?? false)) return;

    final bool ok = await AuthScope.read(context).changePassword(
      currentPassword: _current.text,
      newPassword: _next.text,
    );

    if (!mounted) return;
    if (ok) {
      context.showAppSnackBar('Password berhasil diubah.');
      Navigator.of(context).pop();
      return;
    }
    setState(() => _serverError = AuthScope.read(context).errorMessage);
  }

  @override
  Widget build(BuildContext context) {
    final bool isLoading = AuthScope.watch(context).isSubmitting;
    final TextTheme text = Theme.of(context).textTheme;

    return AuthScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: KkSecondaryButton(
              label: 'Kembali',
              icon: Icons.arrow_back_rounded,
              onPressed: isLoading ? null : () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Ganti password', style: text.headlineMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Masukkan password lama untuk verifikasi, lalu buat password baru '
            'minimal ${AuthValidators.passwordMinLength} karakter '
            '(huruf dan angka).',
            style: text.bodyMedium?.copyWith(color: AppColors.textMuted),
          ),
          const SizedBox(height: AppSpacing.xl),
          KkCard(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_serverError != null) ...[
                    InlineError(message: _serverError!),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  AppTextField(
                    label: 'Password lama',
                    controller: _current,
                    hint: 'Masukkan password saat ini',
                    prefixIcon: Icons.lock_clock_outlined,
                    obscure: true,
                    enabled: !isLoading,
                    autofocus: true,
                    textInputAction: TextInputAction.next,
                    validator: AuthValidators.loginPassword,
                    onChanged: (_) => _clearServerError(),
                    onSubmitted: (_) => _nextFocus.requestFocus(),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    label: 'Password baru',
                    controller: _next,
                    focusNode: _nextFocus,
                    hint:
                        'Minimal ${AuthValidators.passwordMinLength} karakter',
                    prefixIcon: Icons.lock_outline_rounded,
                    helper: 'Wajib berbeda dari password lama.',
                    obscure: true,
                    enabled: !isLoading,
                    textInputAction: TextInputAction.next,
                    validator: (value) {
                      final String? basic = AuthValidators.newPassword(value);
                      if (basic != null) return basic;
                      return AuthValidators.differentFromOld(
                        value,
                        _current.text,
                      );
                    },
                    onChanged: (_) {
                      _clearServerError();
                      // Validasi ulang konfirmasi bila sudah diisi.
                      if (_confirm.text.isNotEmpty) {
                        _formKey.currentState?.validate();
                      }
                    },
                    onSubmitted: (_) => _confirmFocus.requestFocus(),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    label: 'Konfirmasi password baru',
                    controller: _confirm,
                    focusNode: _confirmFocus,
                    hint: 'Ulangi password baru',
                    prefixIcon: Icons.verified_user_outlined,
                    obscure: true,
                    enabled: !isLoading,
                    textInputAction: TextInputAction.done,
                    validator: (value) => AuthValidators.confirmPassword(
                      value,
                      _next.text,
                    ),
                    onChanged: (_) => _clearServerError(),
                    onSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  KkPrimaryButton(
                    label: 'Simpan password baru',
                    icon: Icons.save_rounded,
                    isLoading: isLoading,
                    onPressed: isLoading ? null : _submit,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: AppColors.teal,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Simulasi lokal: password disimpan sebagai hash di perangkat '
                  'ini dan tidak dikirim ke server mana pun.',
                  style: text.bodySmall?.copyWith(color: AppColors.textMuted),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _clearServerError() {
    if (_serverError == null) return;
    setState(() => _serverError = null);
  }
}
