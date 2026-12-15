import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sift/models/digest_item.dart';
import 'package:sift/screens/reading_screen.dart';
import 'package:sift/services/article_cache.dart';

DigestItem _item() {
  return const DigestItem(
    articleId: 'a11y',
    personalizedTitle: '读屏也要读得懂',
    summary: '这条内容用来验证阅读页的无障碍标签。',
    recommendationReason: '',
    relevanceScore: 0.8,
    reliabilityLevel: 'high',
    title: '读屏也要读得懂',
    canonicalUrl: '',
    category: '科技',
    sourceName: 'Sift',
    body: [
      '阅读页的返回、收藏、稍后再看都是纯图标按钮，读屏需要一句完整的中文标签，'
          '否则只会念「按钮」，用户不知道点下去会发生什么。'
          '这一段刻意写长一些，避免阅读页再去请求全文。',
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    ArticleCache.debugMemoryOnly = true;
  });

  testWidgets('阅读页的关键操作都有中文语义标签', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.binding.setSurfaceSize(const Size(390, 844));

    await tester.pumpWidget(MaterialApp(
      home: ReadingScreen(
        item: _item(),
        onSave: () async {},
        onLater: () async {},
      ),
    ));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.bySemanticsLabel('返回'), findsOneWidget);
    expect(find.bySemanticsLabel('收藏'), findsOneWidget);
    expect(find.bySemanticsLabel('稍后再看'), findsOneWidget);
    expect(find.bySemanticsLabel('原文'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^阅读进度 \d+%$')), findsOneWidget);

    handle.dispose();
  });

  testWidgets('阅读时长按正文长度估算，长文不再写 1 分钟', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final long = '字' * 1520;
    final item = DigestItem(
      articleId: 'long',
      personalizedTitle: '长文',
      summary: '',
      recommendationReason: '',
      relevanceScore: 0.5,
      reliabilityLevel: 'mid',
      title: '长文',
      canonicalUrl: '',
      category: '科技',
      sourceName: 'Sift',
      body: [long],
    );

    await tester.pumpWidget(MaterialApp(home: ReadingScreen(item: item)));
    await tester.pump();

    // 1520 字，按每 380 字一分钟，正好 4 分钟。
    expect(find.textContaining('约 4 分钟'), findsOneWidget);
  });
}
