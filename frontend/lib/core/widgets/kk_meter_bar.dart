import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';

/// Batang isi stok (terhadap 2× batas minimum) dengan warna status.
class KkMeterBar extends StatelessWidget {
  const KkMeterBar({
    super.key,
    required this.ratio,
    required this.color,
    this.height = 6,
  });

  final double ratio;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Container(
            height: height,
            color: const Color(0xFF0F1F16).withValues(alpha: 0.07),
            alignment: Alignment.centerLeft,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOut,
              width: constraints.maxWidth * ratio.clamp(0.02, 1.0),
              height: height,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
          );
        },
      ),
    );
  }
}
