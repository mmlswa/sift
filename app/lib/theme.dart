import 'package:flutter/material.dart';

import 'services/settings.dart';

/// 版式参考苹果官网：
/// 单一无衬线字族、超大标题配收紧字距、宽松行高，
/// 灰阶只用 #1d1d1f / #6e6e73 / #86868b / #d2d2d7，
/// 纸面近白 #fbfbfd，强调色只用一处 #0071e3。
const kInk = Color(0xFF1D1D1F);
const kSecondary = Color(0xFF6E6E73);
const kTertiary = Color(0xFF86868B);
const kHairline = Color(0xFFD2D2D7);
const kPaper = Color(0xFFFBFBFD);
const kAccent = Color(0xFF0071E3);
const kFont = 'NotoSansSC';

/// 字号缩放系数来自设置页，全局只读这一份。
double get siftScale => AppSettings.instance.textScale;

/// 按设置缩放字号。`damp` 用来给标题降权：
/// 标题本来就有 31pt，跟着放大会先撑破版面，所以只吃一半。
double siftSize(double base, {double damp = 1}) =>
    base * (1 + (siftScale - 1) * damp);

/// 统一字体工厂，避免各处 TextStyle 漏掉字族回落到系统字体。
TextStyle siftText({
  double size = 17,
  FontWeight weight = FontWeight.w400,
  double height = 1.6,
  double? spacing,
  Color color = kInk,
  double damp = 1,
}) =>
    TextStyle(
      fontFamily: kFont,
      fontSize: siftSize(size, damp: damp),
      fontWeight: weight,
      height: height,
      letterSpacing: spacing,
      color: color,
    );

ThemeData buildSiftTheme() {
  // fromSeed 会给按钮和进度条配一个带色相的 primary，在纸白页面里很跳。
  // 这里直接把 primary 收成墨色、secondary 收成唯一的强调蓝，
  // 组件默认色就跟版式规则一致了。
  final scheme = ColorScheme.fromSeed(
    seedColor: kInk,
    brightness: Brightness.light,
  ).copyWith(
    primary: kInk,
    onPrimary: Colors.white,
    primaryContainer: kInk,
    onPrimaryContainer: Colors.white,
    secondary: kAccent,
    onSecondary: Colors.white,
    surface: kPaper,
    onSurface: kInk,
    outline: kHairline,
  );

  final base = ThemeData(
    useMaterial3: true,
    fontFamily: kFont,
    colorScheme: scheme,
    scaffoldBackgroundColor: kPaper,
  );

  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      displaySmall: siftText(
          size: 34, weight: FontWeight.w700, height: 1.12, spacing: -1.0),
      titleLarge: siftText(
          size: 22, weight: FontWeight.w600, height: 1.3, spacing: -0.4),
      bodyLarge: siftText(size: 17, height: 1.7, color: kInk),
      bodyMedium: siftText(size: 15, height: 1.65, color: kSecondary),
      labelSmall: siftText(
          size: 11,
          weight: FontWeight.w600,
          height: 1.2,
          spacing: 1.6,
          color: kTertiary),
    ),
    // 主按钮用墨色实心、14 的圆角；胶囊按钮太 Material，和卡片圆角也不搭。
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: kInk,
        foregroundColor: Colors.white,
        disabledBackgroundColor: kInk.withValues(alpha: 0.3),
        disabledForegroundColor: Colors.white,
        minimumSize: const Size(0, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: siftText(
            size: 16, weight: FontWeight.w600, height: 1.2),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: kAccent,
        textStyle: siftText(size: 15, height: 1.3),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    ),
  );
}

extension ReliabilityStyle on String {
  /// 卡片上已不展示可信度，保留给设置页与调试使用。
  Color get reliabilityColor => switch (this) {
        'high' => const Color(0xFF2F6E4F),
        'medium' => const Color(0xFF8A6A2F),
        _ => const Color(0xFF7A7A7A),
      };
}
