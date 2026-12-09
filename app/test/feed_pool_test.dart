import 'package:flutter_test/flutter_test.dart';
import 'package:sift/models/feed_candidate.dart';
import 'package:sift/services/feed_pool.dart';

Candidate c(
  String id, {
  String source = 'source-a',
  String category = '科技',
  String lang = 'zh',
  String? url,
}) {
  return Candidate(
    title: id,
    summary: '摘要 $id',
    url: url ?? 'https://example.com/$id',
    source: source,
    image: '',
    category: category,
    lang: lang,
  );
}

void main() {
  group('FeedPoolPlanner', () {
    test('keeps a representative from every category before filling scores',
        () {
      final ranked = <Candidate>[
        // 大源的高分科技内容先出现，旧逻辑会把它顶满候选池。
        for (var i = 0; i < 30; i++) c('tech-$i', source: 'big-source'),
        c('life-1', source: 'life-source', category: '生活'),
        c('food-1', source: 'food-source', category: '美食'),
        c('academic-1', source: 'academic-source', category: '学术'),
        c('travel-1', source: 'travel-source', category: '旅行'),
        for (var i = 0; i < 8; i++)
          c('other-$i', source: 'small-$i', category: '文化'),
      ];

      final selected = FeedPoolPlanner.forModel(ranked, limit: 64);

      expect(selected.length, greaterThan(10));
      expect(selected.map((e) => e.category),
          containsAll(['生活', '美食', '学术', '旅行', '文化']));
      expect(selected.map((e) => e.source).toSet().length, greaterThan(3));
    });

    test('local fallback covers categories and sources, not just top scores',
        () {
      final ranked = <Candidate>[
        for (var i = 0; i < 8; i++) c('tech-$i', source: 'big-source'),
        c('life-1', source: 'life-source', category: '生活'),
        c('food-1', source: 'food-source', category: '美食'),
        c('academic-1', source: 'academic-source', category: '学术'),
        c('travel-1', source: 'travel-source', category: '旅行'),
        for (var i = 0; i < 20; i++)
          c('culture-$i', source: 'culture-$i', category: '文化'),
      ];

      final selected = FeedPoolPlanner.local(ranked, limit: 40);

      expect(selected.length, greaterThan(10));
      expect(selected.map((e) => e.category),
          containsAll(['科技', '生活', '美食', '学术', '旅行', '文化']));
      expect(selected.map((e) => e.source).toSet().length, greaterThan(4));
    });

    test('does not repeat a URL inside the selected pool', () {
      final ranked = [
        c('a', url: 'https://example.com/same'),
        c('b', url: 'https://example.com/same?utm_source=x'),
        c('c', source: 'other'),
      ];
      final selected = FeedPoolPlanner.forModel(ranked, limit: 10);
      expect(selected.where((e) => e.url.contains('same')).length, 1);
    });

    test('reserves the model pool for the system language first', () {
      final ranked = [
        for (var i = 0; i < 40; i++)
          c('en-$i', source: 'en-source-$i', category: 'cat-en-$i', lang: 'en'),
        for (var i = 0; i < 40; i++)
          c('zh-$i', source: 'zh-source-$i', category: 'cat-zh-$i', lang: 'zh'),
      ];
      final selected = FeedPoolPlanner.forModel(
        ranked,
        limit: 20,
        preferredLang: 'zh',
        minPreferred: 12,
      );
      expect(selected.where((e) => e.lang == 'zh').length,
          greaterThanOrEqualTo(12));
      expect(selected.where((e) => e.lang == 'en'), isNotEmpty);
    });
  });
}
