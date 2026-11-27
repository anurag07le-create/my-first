import 'package:flutter/material.dart';
import 'tokens.dart';

/// Line stages (match lot_lines.stage smallint 0..5).
class Stage {
  static const int pending = 0;   // not assigned
  static const int stitching = 1; // assigned, at jobber
  static const int qc = 2;        // stitched, in QC
  static const int trimming = 3;  // QC done, at trimming
  static const int ironing = 4;   // trimmed, at ironing/packing
  static const int packed = 5;    // done

  static const labels = <int, String>{
    0: 'Pending',
    1: 'At jobber',
    2: 'In QC',
    3: 'At trimming',
    4: 'At packing',
    5: 'Packed',
  };

  static String label(int s) => labels[s] ?? '-';

  /// Colour pair (fg,bg) for a stage chip.
  static (Color, Color) chipColors(int s) {
    if (s >= 5) return (AppColors.success, AppColors.successBg);
    if (s == 0) return (AppColors.warning, AppColors.warningBg);
    return (AppColors.info, const Color(0xFFDBEAFE));
  }
}
