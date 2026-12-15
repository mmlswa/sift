import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_info.dart';
import 'screens/feed_screen.dart';
import 'screens/privacy_screen.dart';
import 'screens/setup_screen.dart';
import 'services/settings.dart';
import 'theme.dart';

/// 演示模式：跳过配置页直接进信息流，只用于本机跑模拟器看界面。
/// SIFT_LOCAL 同时启用内置内容，适合没有后端时验证 OHOS 首页。
const bool _demoMode =
    bool.fromEnvironment('SIFT_DEMO') || bool.fromEnvironment('SIFT_LOCAL');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 首页是米白纸面；状态栏和手势区也保持纸色，避免底部出现一条黑边。
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: kPaper,
    statusBarIconBrightness: Brightness.dark,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarColor: kPaper,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  ));
  await AppSettings.instance.load();
  if (_demoMode) {
    // 演示包不弹配置页，直接用本地模式；隐私弹窗仍然保留。
    await AppSettings.instance.completeOnboarding();
  }
  runApp(const SiftApp());
}

class SiftApp extends StatelessWidget {
  const SiftApp({super.key});

  @override
  Widget build(BuildContext context) {
    // 字号、服务地址变了整棵树重建一次，比在每个 Text 上挂监听省事。
    return AnimatedBuilder(
      animation: AppSettings.instance,
      builder: (context, _) => MaterialApp(
        title: AppInfo.displayName,
        debugShowCheckedModeBanner: false,
        theme: buildSiftTheme(),
        // 纸白版式是产品的一部分：系统切到深色时也不反色，
        // 否则卡片、图片和状态栏会在半深半浅之间打架。
        themeMode: ThemeMode.light,
        // 系统字号最多跟到 1.2 倍。应用内还有小 / 标准 / 大三档，
        // 两者叠加到约 1.38 倍时，卡片、顶栏和阅读页仍能排下。
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: 0.9,
          maxScaleFactor: 1.2,
          child: child ?? const SizedBox.shrink(),
        ),
        home: !AppSettings.instance.privacyAccepted
            ? const PrivacyScreen()
            : AppSettings.instance.ready
                ? const FeedScreen()
                : const SetupScreen(),
      ),
    );
  }
}
