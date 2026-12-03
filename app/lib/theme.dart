import 'package:flutter/material.dart';

/// 视觉方向参考高品质数字杂志：留白、清晰字级、克制动效。
ThemeData buildSiftTheme() {
  const seed = Color(0xFF1A1A1A);
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.light),
    scaffoldBackgroundColor: const Color(0xFFFAF8F3),
  );

  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      displaySmall: const TextStyle(
        fontSize: 30,
        height: 1.25,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
        color: Color(0xFF101010),
      ),
      titleLarge: const TextStyle(
        fontSize: 20,
        height: 1.5,
        fontWeight: FontWeight.w500,
        color: Color(0xFF1A1A1A),
      ),
      bodyLarge: const TextStyle(fontSize: 15, height: 1.95, color: Color(0xFF4A4A4A)),
      bodyMedium: const TextStyle(fontSize: 13.5, height: 1.7, color: Color(0xFF6E6E6E)),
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
  /// 可靠性标记配色：卡片上已不展示可信度，保留给设置页与后续调试使用。
  Color get reliabilityColor => switch (this) {
        'high' => const Color(0xFF2F6E4F),
        'medium' => const Color(0xFF8A6A2F),
        _ => const Color(0xFF7A7A7A),
      };
}
