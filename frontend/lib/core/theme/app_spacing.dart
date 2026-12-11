/// Skala jarak (kelipatan 4/8 px, design.md §4).
abstract final class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 40;
  static const double xxxxl = 56;
}

/// Radius sudut komponen — membulat dan lembut.
abstract final class AppRadius {
  static const double input = 14;
  static const double button = 14;
  static const double card = 24;
  static const double pill = 999;
}

/// Batas lebar konten agar nyaman di layar lebar (Chrome/tablet).
abstract final class AppSizes {
  static const double formMaxWidth = 420;
  static const double contentMaxWidth = 720;
  static const double minTouchTarget = 48;
  static const double desktopBreakpoint = 900;
}
