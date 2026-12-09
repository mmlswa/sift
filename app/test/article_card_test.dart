import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sift/models/digest_item.dart';
import 'package:sift/services/feed_layout.dart';
import 'package:sift/services/settings.dart';
import 'package:sift/widgets/article_card.dart';

DigestItem item({
  String title = '一条足够长的标题，用来检查窄屏和大字号下的换行',
  String summary = '这是一段摘要。它不应该被卡片截断到只剩一行，也不应该撑破整个版面。',
  String rawSummary = '',
  String image = '',
  int imageWidth = 0,
  int imageHeight = 0,
}) {
  return DigestItem(
    articleId: title.hashCode.toString(),
    personalizedTitle: title,
    summary: summary,
    rawSummary: rawSummary,
    recommendationReason: '你最近常看这个方向',
    relevanceScore: 0.8,
    reliabilityLevel: 'medium',
    title: title,
    canonicalUrl: 'https://example.com/article',
    category: '科技',
    imageUrl: image,
    imageWidth: imageWidth,
    imageHeight: imageHeight,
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
  FeedCardVariant variant = FeedCardVariant.standard,
}) async {
  await tester.binding.setSurfaceSize(Size(width, height));
  AppSettings.instance.debugSetTextScale(scale);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: width,
          height: height,
          child: ArticleCard(item: data, variant: variant),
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
    AppSettings.instance.debugSetShowModelSummary(true);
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

  testWidgets('fits a brief card at large type', (tester) async {
    await pumpCard(
      tester,
      width: 320,
      height: 400,
      scale: 1.15,
      data: item(title: '很长' * 30, summary: '摘要' * 40),
      variant: FeedCardVariant.brief,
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
      variant: FeedCardVariant.lead,
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(ArticleCard), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('drops hashtags and recommendation reason from the feed card',
      (tester) async {
    await pumpCard(
      tester,
      width: 360,
      height: 800,
      scale: 1.0,
      data: item(title: '首页降噪测试'),
      variant: FeedCardVariant.standard,
    );
    expect(find.textContaining('你最近常看'), findsNothing);
    expect(find.textContaining('# 测试'), findsNothing);
    expect(find.textContaining('# 卡片'), findsNothing);
  });

  testWidgets('switches between model summary and source summary',
      (tester) async {
    final data = item(
      title: '摘要切换测试',
      summary: '模型总结：这是一段更短、更适合快速阅读的摘要。',
      rawSummary: '源站摘要：这是一段来自 RSS 的原始描述。',
    );
    AppSettings.instance.debugSetShowModelSummary(true);
    await pumpCard(
      tester,
      width: 360,
      height: 800,
      scale: 1.0,
      data: data,
    );
    expect(find.text('模型总结：这是一段更短、更适合快速阅读的摘要。'), findsOneWidget);
    expect(find.text('源站摘要：这是一段来自 RSS 的原始描述。'), findsNothing);

    AppSettings.instance.debugSetShowModelSummary(false);
    await tester.pump();
    expect(find.text('模型总结：这是一段更短、更适合快速阅读的摘要。'), findsNothing);
    expect(find.text('源站摘要：这是一段来自 RSS 的原始描述。'), findsOneWidget);
  });
}
