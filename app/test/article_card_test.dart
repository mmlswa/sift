import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sift/models/digest_item.dart';
import 'package:sift/services/settings.dart';
import 'package:sift/widgets/article_card.dart';

DigestItem item({
  String title = '一条足够长的标题，用来检查窄屏和大字号下的换行',
  String summary = '这是一段摘要。它不应该被卡片截断到只剩一行，也不应该撑破整个版面。',
  String image = '',
}) {
  return DigestItem(
    articleId: title.hashCode.toString(),
    personalizedTitle: title,
    summary: summary,
    recommendationReason: '你最近常看这个方向',
    relevanceScore: 0.8,
    reliabilityLevel: 'medium',
    title: title,
    canonicalUrl: 'https://example.com/article',
    category: '科技',
    imageUrl: image,
    sourceName: '测试来源',
    publishedAt: DateTime.now(),
    keywords: const ['测试', '卡片'],
  );
}

Future<void> pumpCard(
  WidgetTester tester, {
  required double width,
  required double height,
  required double scale,
  required DigestItem data,
  bool compact = false,
}) async {
  await tester.binding.setSurfaceSize(Size(width, height));
  AppSettings.instance.debugSetTextScale(scale);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: width,
          height: height,
          child: ArticleCard(item: data, compact: compact),
        ),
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

  testWidgets('fits a long text card on a narrow screen at large type',
      (tester) async {
    await pumpCard(
      tester,
      width: 320,
      height: 568,
      scale: 1.15,
      data: item(title: '很长' * 30, summary: '摘要' * 60),
    );
    expect(find.byType(ArticleCard), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a two-card compact page at large type', (tester) async {
    await pumpCard(
      tester,
      width: 320,
      height: 400,
      scale: 1.15,
      data: item(title: '很长' * 30, summary: '摘要' * 40),
      compact: true,
    );
    expect(find.byType(ArticleCard), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps a full image card readable at large type', (tester) async {
    await pumpCard(
      tester,
      width: 360,
      height: 800,
      scale: 1.15,
      data: item(
        title: '一张信息图卡片的标题',
        summary: '图片应该完整显示，标题和摘要仍然能读完。',
        image: 'assets/demo/img/n1.jpg',
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(ArticleCard), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
