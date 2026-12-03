import 'package:flutter/material.dart';

import 'models/model_config.dart';
import 'screens/feed_screen.dart';
import 'screens/setup_screen.dart';
import 'services/key_store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = await KeyStore.instance.load();
  runApp(SiftApp(initialConfig: config));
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
