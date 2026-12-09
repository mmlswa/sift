import 'package:flutter_test/flutter_test.dart';
import 'package:sift/services/source_selector.dart';
import 'package:sift/services/sources.dart';

SourceEntry source(String name, String lang, String category) {
  return SourceEntry(
    name: name,
    url: 'https://example.com/$name',
    category: category,
    lang: lang,
  );
}

void main() {
  group('SourceSelector', () {
    final sources = [
      for (var i = 0; i < 24; i++)
        source('zh-$i', 'zh', ['科技', '开发', '游戏', '商业'][i % 4]),
      for (var i = 0; i < 16; i++)
        source('en-$i', 'en', ['科技', '开发', '科学', '设计'][i % 4]),
    ];

    test('gives system language about two thirds of each batch', () {
      final plan = SourceSelector.take(
        sources,
        size: 12,
        cursor: 0,
        preferredLang: 'zh',
      );
      expect(plan.sources.length, 12);
      expect(plan.sources.map((e) => e.url).toSet().length, 12);
      expect(
        plan.sources.where((e) => e.lang == 'zh').length,
        8,
      );
      expect(plan.sources.where((e) => e.lang == 'en').length, 4);
    });

    test('keeps rotating the preferred group instead of reusing one batch', () {
      final first = SourceSelector.take(
        sources,
        size: 12,
        cursor: 0,
        preferredLang: 'zh',
      );
      final second = SourceSelector.take(
        sources,
        size: 12,
        cursor: 1,
        preferredLang: 'zh',
      );
      final firstZh = first.sources.where((e) => e.lang == 'zh').toSet();
      final secondZh = second.sources.where((e) => e.lang == 'zh').toSet();
      expect(firstZh.length, 8);
      expect(secondZh.length, 8);
      expect(firstZh.intersection(secondZh).length, lessThan(8));
      expect(second.cursor, 2);
    });

    test('can prioritize English without dropping Chinese completely', () {
      final plan = SourceSelector.take(
        sources,
        size: 12,
        cursor: 0,
        preferredLang: 'en',
      );
      expect(plan.sources.where((e) => e.lang == 'en').length, 8);
      expect(plan.sources.where((e) => e.lang == 'zh').length, 4);
    });

    test('fills with other languages when preferred sources are short', () {
      final short = [
        source('zh-a', 'zh', '科技'),
        source('zh-b', 'zh', '开发'),
        for (var i = 0; i < 10; i++) source('en-$i', 'en', ['科技', '生活'][i % 2]),
      ];
      final plan = SourceSelector.take(
        short,
        size: 8,
        cursor: 0,
        preferredLang: 'zh',
      );
      expect(plan.sources.length, 8);
      expect(plan.sources.where((e) => e.lang == 'zh').length, 2);
      expect(plan.sources.where((e) => e.lang == 'en').length, 6);
    });

    test('does not invent duplicate sources when the catalog is smaller', () {
      final small = [
        source('a', 'zh', '科技'),
        source('b', 'zh', '科技'),
        source('c', 'en', '开发'),
      ];
      final plan = SourceSelector.take(
        small,
        size: 20,
        cursor: 0,
        preferredLang: 'zh',
      );
      expect(plan.sources.length, 3);
      expect(plan.sources.map((e) => e.url).toSet().length, 3);
    });
  });
}
