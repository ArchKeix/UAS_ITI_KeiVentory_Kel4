import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../../app/auth_scope.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/auth_scaffold.dart';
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
      await AuthLocalStorage.saveUsername(_rememberUsername ? username : null);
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
    final double screenWidth = MediaQuery.sizeOf(context).width;
    final bool isCompact = screenWidth < 420;

    return AuthScaffold(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? AppSpacing.md : AppSpacing.lg,
        vertical: isCompact ? AppSpacing.lg : AppSpacing.xxl,
      ),
      child: KkCard(
        padding: EdgeInsets.zero,
        borderRadius: isCompact ? 28 : AppRadius.card,
        child: AutofillGroup(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _LoginVisual(compact: isCompact),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? AppSpacing.lg : AppSpacing.xl,
                    vertical: isCompact ? AppSpacing.xl : AppSpacing.xxl,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Selamat datang',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Masuk untuk mengelola inventaris Keikaicraft.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                      SizedBox(
                        height: isCompact ? AppSpacing.xxl : AppSpacing.xxxl,
                      ),
                      if (_serverError != null) ...[
                        InlineError(message: _serverError!),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      AppTextField(
                        label: 'Username',
                        controller: _username,
                        hint: 'Masukkan username',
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
                                    setState(
                                      () => _rememberUsername = remember,
                                    );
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
                      SizedBox(
                        height: isCompact ? AppSpacing.xxl : AppSpacing.xl,
                      ),
                      _LoginButton(
                        label: 'Masuk',
                        icon: Icons.arrow_forward_rounded,
                        isLoading: isLoading,
                        onPressed: isLoading ? null : _submit,
                      ),
                    ],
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

/// Visual header login yang memberi siluet seperti kartu referensi, tetapi
/// memakai pola geometris dan logo Keikaicraft sendiri.
class _LoginVisual extends StatelessWidget {
  const _LoginVisual({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: ClipPath(
        clipper: const _LoginVisualClipper(),
        child: SizedBox(
          height: compact ? 178 : 210,
          child: CustomPaint(
            painter: const _LoginVisualPainter(),
            child: Center(child: KkLogo(size: 64, showWordmark: false)),
          ),
        ),
      ),
    );
  }
}

class _LoginVisualClipper extends CustomClipper<Path> {
  const _LoginVisualClipper();

  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.72)
      ..quadraticBezierTo(
        size.width * 0.62,
        size.height * 0.98,
        size.width * 0.25,
        size.height * 0.83,
      )
      ..quadraticBezierTo(
        size.width * 0.08,
        size.height * 0.77,
        0,
        size.height * 0.7,
      )
      ..close();
  }

  @override
  bool shouldReclip(covariant _LoginVisualClipper oldClipper) => false;
}

class _LoginVisualPainter extends CustomPainter {
  const _LoginVisualPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint background = Paint()..color = AppColors.tealText;
    canvas.drawRect(Offset.zero & size, background);

    final Paint soft = Paint()..color = AppColors.teal.withValues(alpha: 0.35);
    final Paint dark = Paint()
      ..color = AppColors.forest.withValues(alpha: 0.28);

    for (int index = 0; index < 7; index++) {
      final double x = (index * 83.0) - 25;
      final double y = 24 + (index.isEven ? 18.0 : 72.0);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: 116, height: 46),
        index.isEven ? soft : dark,
      );
    }

    final Paint line = Paint()
      ..color = AppColors.lime.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawArc(
      Rect.fromLTWH(size.width * 0.08, 18, size.width * 0.84, 130),
      0.2,
      2.3,
      false,
      line,
    );
  }

  @override
  bool shouldRepaint(covariant _LoginVisualPainter oldDelegate) => false;
}

/// Tombol login khusus halaman ini tanpa bayangan, agar tampil lebih bersih
/// pada layout mobile.
class _LoginButton extends StatelessWidget {
  const _LoginButton({
    required this.label,
    required this.onPressed,
    required this.isLoading,
    required this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null && !isLoading;
    final ThemeData theme = Theme.of(context);

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: GestureDetector(
        onTap: enabled ? onPressed : null,
        child: Container(
          width: double.infinity,
          height: 52,
          decoration: BoxDecoration(
            color: enabled
                ? AppColors.forest
                : AppColors.forest.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: AppColors.lime,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: enabled
                            ? AppColors.white
                            : AppColors.forest.withValues(alpha: 0.4),
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Icon(
                      icon,
                      size: 18,
                      color: enabled
                          ? AppColors.white
                          : AppColors.forest.withValues(alpha: 0.4),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
