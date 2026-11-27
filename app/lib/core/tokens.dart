import 'package:flutter/material.dart';

/// Design tokens — premium indigo/violet system with gradients and soft depth.
class AppColors {
  static const Color primary = Color(0xFF5B4BE4);
  static const Color primaryDeep = Color(0xFF3A2FB8);
  static const Color accent = Color(0xFF7C3AED);
  static const Color seed = primary;

  static const Color mint = Color(0xFF10B981);
  static const Color success = Color(0xFF059669);
  static const Color successBg = Color(0xFFD1FAE5);
  static const Color warning = Color(0xFFB45309);
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color danger = Color(0xFFBE123C);
  static const Color dangerBg = Color(0xFFFFE4E6);
  static const Color info = Color(0xFF2563EB);
  static const Color infoBg = Color(0xFFDBEAFE);

  static const LinearGradient brand = LinearGradient(
    begin: Alignment.topLeft, end: Alignment.bottomRight,
    colors: [Color(0xFF6366F1), Color(0xFF7C3AED)],
  );
  static const LinearGradient hero = LinearGradient(
    begin: Alignment.topLeft, end: Alignment.bottomRight,
    colors: [Color(0xFF4F46E5), Color(0xFF7C3AED), Color(0xFFA21CAF)],
  );
  static const LinearGradient mintG = LinearGradient(
    begin: Alignment.topLeft, end: Alignment.bottomRight,
    colors: [Color(0xFF10B981), Color(0xFF059669)],
  );
}

class Gap {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

class Radii {
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 20;
  static const double xl = 28;
  static const double pill = 999;
}

/// Soft elevation used by cards/sheets for depth.
List<BoxShadow> softShadow(BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return [
    BoxShadow(
      color: Colors.black.withValues(alpha: dark ? 0.35 : 0.06),
      blurRadius: 20,
      offset: const Offset(0, 10),
    ),
  ];
}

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
