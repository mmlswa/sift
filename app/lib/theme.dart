import 'package:flutter/material.dart';

/// 视觉方向参考高品质数字杂志：留白、清晰字级、克制动效。
ThemeData buildSiftTheme() {
  const seed = Color(0xFF1A1A1A);
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.light),
    scaffoldBackgroundColor: const Color(0xFFFBFBF9),
  );

  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      displaySmall: const TextStyle(
        fontSize: 30,
        height: 1.25,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
        color: Color(0xFF141414),
      ),
      titleLarge: const TextStyle(
        fontSize: 20,
        height: 1.5,
        fontWeight: FontWeight.w500,
        color: Color(0xFF1A1A1A),
      ),
      bodyLarge: const TextStyle(fontSize: 16, height: 1.75, color: Color(0xFF3C3C3C)),
      bodyMedium: const TextStyle(fontSize: 14, height: 1.6, color: Color(0xFF6B6B6B)),
      labelSmall: const TextStyle(
        fontSize: 11,
        height: 1.2,
        letterSpacing: 1.6,
        fontWeight: FontWeight.w600,
        color: Color(0xFF8A8A8A),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
  );
}

extension ReliabilityStyle on String {
  /// 可靠性标记配色：只用低饱和，不做警示红。
  Color get reliabilityColor => switch (this) {
        'high' => const Color(0xFF2F6E4F),
        'medium' => const Color(0xFF8A6A2F),
        _ => const Color(0xFF7A7A7A),
      };
}
