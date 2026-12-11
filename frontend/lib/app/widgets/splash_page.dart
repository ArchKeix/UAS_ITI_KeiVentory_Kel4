import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/kk_logo.dart';

/// Layar pembuka saat memulihkan sesi dari penyimpanan lokal.
///
/// Durasi minimum diatur oleh [AppRoot] agar splash tidak berkedip.
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.sage,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            KkLogo(caption: 'Inventory'),
            SizedBox(height: AppSpacing.xxl),
            SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
          ],
        ),
      ),
    );
  }
}
