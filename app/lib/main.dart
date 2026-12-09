import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'embedded_config.dart';
import 'screens/feed_screen.dart';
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
    // 演示包不弹配置页，直接用默认服务地址；连不上会显示离线缓存或错误提示。
    await AppSettings.instance.setServer(AppSettings.defaultServerUrl);
  }
  if (EmbeddedConfig.hasKey) {
    // 分发包已经内置模型配置，安装后直接进信息流。
    await AppSettings.instance.setServer(AppSettings.defaultServerUrl);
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
        title: 'Sift',
        debugShowCheckedModeBanner: false,
        theme: buildSiftTheme(),
        home: AppSettings.instance.ready
            ? const FeedScreen()
            : const SetupScreen(),
      ),
    );
  }
}
