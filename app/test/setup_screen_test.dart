import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sift/app_info.dart';
import 'package:sift/screens/setup_screen.dart';
import 'package:sift/services/settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    AppSettings.instance.debugSetTextScale(1.0);
  });

  testWidgets('setup screen needs no key and fits a phone', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    AppSettings.instance.debugSetTextScale(1.0);
    await tester.pumpWidget(const MaterialApp(home: SetupScreen()));
    await tester.pump();

    expect(find.byType(SetupScreen), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 关闸时不该出现任何模型配置入口。
    if (!AppInfo.aiSummaryEnabled) {
      expect(find.text('模型 Key'), findsNothing);
      expect(find.text('测试模型'), findsNothing);
      expect(find.text('开始阅读'), findsOneWidget);
    }
  });

  testWidgets('setup screen fits a small screen at 1.38x type',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    AppSettings.instance.debugSetTextScale(1.38);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: 0.9,
          maxScaleFactor: 1.2,
          child: child ?? const SizedBox.shrink(),
        ),
        home: const SetupScreen(),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
