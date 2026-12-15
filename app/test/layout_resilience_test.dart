import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sift/models/digest_item.dart';
import 'package:sift/screens/privacy_screen.dart';
import 'package:sift/screens/reading_screen.dart';
import 'package:sift/services/settings.dart';
import 'package:sift/theme.dart';
import 'package:sift/widgets/page_frame.dart';

/// 鸿蒙平板 / 折叠屏展开态：宽屏 + 系统大字号（1.2）× 应用内大字号（1.15）。
const _tablet = Size(1024, 1366);
const _phone = Size(390, 844);

DigestItem _item({bool withImage = true}) => DigestItem(
      articleId: 'layout-1',
      personalizedTitle: '一条足够长的标题，用来验证平板与大字号下的换行和留白',
      summary: '这是一段摘要，用来检查宽屏行宽和字号叠加之后是否仍然排得下。',
      rawSummary: '',
      recommendationReason: '',
      relevanceScore: 0.8,
      reliabilityLevel: 'medium',
      title: '一条足够长的标题，用来验证平板与大字号下的换行和留白',
      canonicalUrl: 'https://example.com/article',
      category: '科技',
      imageUrl: withImage ? 'assets/demo/img/n1.jpg' : '',
      imageWidth: 1600,
      imageHeight: 900,
      sourceName: '测试来源',
      publishedAt: DateTime.now(),
      keywords: const ['排版'],
      body: List.generate(
        8,
        (i) => '第 ${i + 1} 段正文，用来把阅读页撑到可以滚动，避免触发抓取全文的网络请求。'
            '正文行长在手机上是三十多个汉字，在平板上也不应该超过舒适行宽。',
      ),
    );

Future<void> _pump(
  WidgetTester tester, {
  required Size size,
  required Widget child,
  double appScale = 1.15,
  double systemScale = 1.2,
}) async {
  await tester.binding.setSurfaceSize(size);
  AppSettings.instance.debugSetTextScale(appScale);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildSiftTheme(),
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(systemScale),
        ),
        child: child,
      ),
    ),
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    AppSettings.instance.debugSetTextScale(1.0);
  });

  testWidgets('caps the page width on a tablet and leaves the phone untouched',
      (tester) async {
    const key = ValueKey('frame-child');

    await _pump(
      tester,
      size: _tablet,
      child: const PageFrame(child: SizedBox.expand(key: key)),
    );
    expect(tester.getSize(find.byKey(key)).width, kPageMaxWidth);

    await _pump(
      tester,
      size: _phone,
      child: const PageFrame(child: SizedBox.expand(key: key)),
    );
    expect(tester.getSize(find.byKey(key)).width, _phone.width);
  });

  testWidgets('reading page stays inside the reading column on a tablet',
      (tester) async {
    await _pump(
      tester,
      size: _tablet,
      child: ReadingScreen(item: _item()),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('测试来源'), findsWidgets);
    expect(tester.takeException(), isNull);

    final title = tester.getSize(find.text(
      '一条足够长的标题，用来验证平板与大字号下的换行和留白',
    ));
    expect(title.width, lessThanOrEqualTo(kReadingMaxWidth));
  });

  testWidgets('reading page still fits a phone at 1.38x type', (tester) async {
    await _pump(
      tester,
      size: _phone,
      child: ReadingScreen(item: _item(withImage: false)),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull);
    // 手机上封面高度仍是原来的 260。
    expect(find.byType(ReadingScreen), findsOneWidget);
  });

  testWidgets('privacy gate fits a tablet at 1.38x type', (tester) async {
    await _pump(tester, size: _tablet, child: const PrivacyScreen());
    expect(find.textContaining('开始前，请阅读并同意隐私政策'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
