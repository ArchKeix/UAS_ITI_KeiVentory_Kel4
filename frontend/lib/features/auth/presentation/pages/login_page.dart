import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../../app/auth_scope.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/auth_scaffold.dart';
import '../../../../core/widgets/kk_buttons.dart';
import '../../../../core/widgets/kk_card.dart';
import '../../../../core/widgets/kk_logo.dart';
import '../../application/auth_controller.dart';
import '../../data/auth_local_storage.dart';
import '../../domain/auth_validators.dart';
import '../widgets/inline_error.dart';

/// Layar Login — Minimalist & Modern.
///
/// Fungsi autentikasi tetap sama: validasi username & password,
/// show/hide password, dan penanganan galat dari controller.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _username = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final FocusNode _passwordFocus = FocusNode();
  bool _rememberUsername = true;
  bool _credentialsLoaded = false;

  String? _serverError;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  AuthController get _auth => AuthScope.read(context);

  @override
  void initState() {
    super.initState();
    _restoreUsername();
  }

  Future<void> _restoreUsername() async {
    final username = await AuthLocalStorage.readUsername();
    if (!mounted) return;
    setState(() {
      _username.text = username ?? '';
      _rememberUsername = username != null;
      _credentialsLoaded = true;
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _serverError = null);

    if (!(_formKey.currentState?.validate() ?? false)) return;

    final String username = _username.text.trim();
    final String password = _password.text;

    final bool ok = await _auth.login(username: username, password: password);
    if (ok) {
      await AuthLocalStorage.saveUsername(
        _rememberUsername ? username : null,
      );
      TextInput.finishAutofillContext(shouldSave: true);
    }
    if (!mounted || ok) return;

    setState(() => _serverError = _auth.errorMessage);
  }

  void _clearServerError() {
    if (_serverError == null) return;
    setState(() => _serverError = null);
  }

  @override
  Widget build(BuildContext context) {
    final bool isLoading = AuthScope.watch(context).isSubmitting;
    final ThemeData theme = Theme.of(context);

    return AuthScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Center(
            child: KkLogo(caption: 'Inventory', stacked: true),
          ),
          const SizedBox(height: AppSpacing.xxxl),
          Text(
            'Masuk ke akun',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Kelola stok bahan dan produk Keikaicraft dari satu tempat.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          KkCard(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: AutofillGroup(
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
                      label: 'Username',
                      controller: _username,
                      hint: 'contoh: keikaicraft',
                      prefixIcon: Icons.person_outline_rounded,
                      enabled: !isLoading && _credentialsLoaded,
                      autofocus: false,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.username],
                      validator: AuthValidators.username,
                      onChanged: (_) => _clearServerError(),
                      onSubmitted: (_) => _passwordFocus.requestFocus(),
                    ),
                    Row(
                      children: [
                        Checkbox(
                          value: _rememberUsername,
                          onChanged: isLoading
                              ? null
                              : (value) async {
                                  final remember = value ?? false;
                                  setState(() => _rememberUsername = remember);
                                  if (!remember) {
                                    await AuthLocalStorage.saveUsername(null);
                                  }
                                },
                        ),
                        const Expanded(
                          child: Text('Ingat username di perangkat ini'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppTextField(
                      label: 'Password',
                      controller: _password,
                      focusNode: _passwordFocus,
                      hint: 'Masukkan password',
                      prefixIcon: Icons.lock_outline_rounded,
                      obscure: true,
                      enabled: !isLoading,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      validator: AuthValidators.loginPassword,
                      onChanged: (_) => _clearServerError(),
                      onSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    KkPrimaryButton(
                      label: 'Masuk',
                      icon: Icons.arrow_forward_rounded,
                      isLoading: isLoading,
                      onPressed: isLoading ? null : _submit,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 13,
                color: AppColors.teal,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Aplikasi internal · Sesi tersimpan aman di perangkat ini',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
