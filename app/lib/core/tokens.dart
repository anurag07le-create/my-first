import 'package:flutter/material.dart';

/// Design tokens. Colours are consumed through [AppTheme]'s ColorScheme;
/// semantic colours (success/warning/danger) and spacing live here.
class AppColors {
  static const Color seed = Color(0xFF4F46E5); // indigo
  static const Color success = Color(0xFF15803D);
  static const Color successBg = Color(0xFFDCFCE7);
  static const Color warning = Color(0xFFB45309);
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color danger = Color(0xFFB91C1C);
  static const Color dangerBg = Color(0xFFFEE2E2);
  static const Color info = Color(0xFF1D4ED8);
}

/// 4 / 8 dp spacing scale.
class Gap {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

class Radii {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double pill = 999;
}

/// Common vertical/horizontal gap widgets.
class VGap extends StatelessWidget {
  final double h;
  const VGap(this.h, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(height: h);
}

class HGap extends StatelessWidget {
  final double w;
  const HGap(this.w, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(width: w);
}
