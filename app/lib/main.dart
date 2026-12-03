import 'package:flutter/material.dart';

import 'models/model_config.dart';
import 'screens/feed_screen.dart';
import 'screens/setup_screen.dart';
import 'services/key_store.dart';
import 'theme.dart';

/// 演示模式：跳过配置页直接进信息流，只用于本机跑模拟器看界面。
/// 正常构建（不加 --dart-define=SIFT_DEMO=true）不受影响。
const bool _demoMode = bool.fromEnvironment('SIFT_DEMO');

const ModelConfig _demoConfig = ModelConfig(
  baseUrl: 'http://10.0.2.2:8000',
  apiKey: 'demo',
  model: 'demo',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = await KeyStore.instance.load();
  runApp(SiftApp(initialConfig: config ?? (_demoMode ? _demoConfig : null)));
}

class SiftApp extends StatelessWidget {
  const SiftApp({super.key, this.initialConfig});

  final ModelConfig? initialConfig;

  @override
  Widget build(BuildContext context) {
    final config = initialConfig;
    return MaterialApp(
      title: 'Sift',
      debugShowCheckedModeBanner: false,
      theme: buildSiftTheme(),
      home: config == null ? const SetupScreen() : FeedScreen(config: config),
    );
  }
}
