import 'package:flutter_test/flutter_test.dart';
import 'package:sift/services/dedupe.dart';

void main() {
  group('Dedupe', () {
    test('strips tracking params and normalizes host', () {
      final a = Dedupe.normalizeUrl(
        'https://www.example.com/post/1/?utm_source=x&id=7#top',
      );
      final b = Dedupe.normalizeUrl('http://example.com/post/1?id=7');
      expect(a, 'https://example.com/post/1?id=7');
      expect(a, b);
    });

    test('merges near-identical headlines and keeps the higher score', () {
      final items = [
        ('OpenAI 发布 GPT-6，上下文扩大到 200 万 token', 7.0),
        ('OpenAI发布GPT-6 上下文扩大到200万token', 9.0),
        ('完全不同的消息：某地调整公积金政策', 4.0),
      ];
      final kept = Dedupe.byTitle(
        items,
        titleOf: (e) => e.$1,
        urlOf: (e) => 'https://example.com/${e.$1.hashCode}',
        scoreOf: (e) => e.$2,
      );
      expect(kept.length, 2);
      expect(kept.first.$2, 9.0);
    });

    test('strips a short site suffix before comparing headlines', () {
      const a = '阿里开源 Qwen4-35B-A3B 模型，推理只激活 3B';
      const b = '$a · IT之家';
      expect(Dedupe.titleSimilarity(a, b), greaterThan(0.9));
    });

    test('does not merge a short prefix with a longer distinct headline', () {
      const a = '苹果发布新款 MacBook';
      const b = '苹果发布新款 MacBook Pro，起售价 12999 元';
      expect(Dedupe.titleSimilarity(a, b), lessThan(0.8));
    });

    test('stable id does not depend on runtime hash', () {
      expect(Dedupe.stableHash('https://example.com/a'),
          Dedupe.stableHash('https://example.com/a'));
      expect(Dedupe.stableHash('a'), isNot(Dedupe.stableHash('b')));
    });
  });
}
