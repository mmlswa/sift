import 'package:flutter_test/flutter_test.dart';
import 'package:sift/models/digest_item.dart';
import 'package:sift/services/article_cache.dart';

DigestItem _item({
  String id = 'a1',
  String url = '',
  List<String> body = const [],
}) {
  return DigestItem(
    articleId: id,
    personalizedTitle: '标题',
    summary: '摘要',
    recommendationReason: '',
    relevanceScore: 0.5,
    reliabilityLevel: 'high',
    title: '标题',
    canonicalUrl: url,
    body: body,
  );
}

String _paragraph(String seed) => '这是$seed的正文段落，用来验证离线缓存能否完整落盘。' * 8;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    ArticleCache.debugMemoryOnly = true;
    await ArticleCache.instance.clear();
  });

  group('ArticleCache', () {
    test('正文按 articleId 存取', () async {
      await ArticleCache.instance
          .write('a1', [_paragraph('一'), _paragraph('二')]);

      final body = await ArticleCache.instance.read('a1');
      expect(body, isNotNull);
      expect(body!.length, 2);
      expect(ArticleCache.instance.count, 1);
      expect(await ArticleCache.instance.read('missing'), isNull);
    });

    test('过短的正文不落盘', () async {
      await ArticleCache.instance.write('a1', ['太短']);
      expect(await ArticleCache.instance.read('a1'), isNull);
      expect(ArticleCache.instance.count, 0);
    });

    test('重复段落只留一份', () async {
      final paragraph = _paragraph('重复');
      await ArticleCache.instance.write('a1', [paragraph, paragraph]);
      final body = await ArticleCache.instance.read('a1');
      expect(body!.length, 1);
    });

    test('超出篇数上限时淘汰最旧的一条', () async {
      for (var i = 0; i <= ArticleCache.maxEntries; i++) {
        await ArticleCache.instance.write('id$i', [_paragraph('$i')]);
      }
      expect(ArticleCache.instance.count,
          lessThanOrEqualTo(ArticleCache.maxEntries));
      expect(await ArticleCache.instance.read('id0'), isNull);
      expect(await ArticleCache.instance.read('id${ArticleCache.maxEntries}'),
          isNotNull);
    });

    test('只缓存内置正文时不联网', () async {
      final item = _item(body: [_paragraph('内置'), _paragraph('正文')]);
      await ArticleCache.instance.prime(item);
      final body = await ArticleCache.instance.read(item.articleId);
      expect(body, isNotNull);
      expect(body!.length, 2);
    });

    test('数量与体积文案随内容变化', () async {
      expect(ArticleCache.instance.sizeLabel, '0.0 KB');
      await ArticleCache.instance.write('a1', [_paragraph('体积')]);
      expect(ArticleCache.instance.count, 1);
      expect(ArticleCache.instance.sizeLabel, isNot('0.0 KB'));
    });
  });
}
