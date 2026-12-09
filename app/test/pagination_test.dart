import 'package:flutter_test/flutter_test.dart';
import 'package:sift/models/digest_item.dart';
import 'package:sift/services/explore.dart';

DigestItem item(
  String id, {
  String title = '短标题',
  String summary = '短摘要，足够说明这条在讲什么。',
  String image = '',
  int imageWidth = 0,
  int imageHeight = 0,
}) {
  return DigestItem(
    articleId: id,
    personalizedTitle: title,
    summary: summary,
    recommendationReason: '',
    relevanceScore: 0.5,
    reliabilityLevel: 'medium',
    title: title,
    canonicalUrl: 'https://example.com/$id',
    imageUrl: image,
    imageWidth: imageWidth,
    imageHeight: imageHeight,
    sourceName: '测试源',
    publishedAt: DateTime.now(),
  );
}

void main() {
  group('paginate', () {
    test('pairs two short text cards, then leaves the last one alone', () {
      final pages = paginate([
        item('a'),
        item('b'),
        item('c'),
      ]);
      expect(pages.length, 2);
      expect(pages.first, ['a', 'b']);
      expect(pages.last, ['c']);
    });

    test('never pairs an image card or a long text card', () {
      final pages = paginate([
        item('image', image: 'https://example.com/a.jpg'),
        item('long', title: '很长' * 100),
        item('short'),
      ]);
      expect(pages, [
        ['image'],
        ['long'],
        ['short'],
      ]);
    });

    test('counts wide English text as shorter than the same Chinese text', () {
      final english = item(
        'en',
        title: 'A fairly long English headline about a small product update',
        summary:
            'The company said the update would arrive later this month for all users. ' *
                3,
      );
      final chinese = item(
        'zh',
        title: '很长' * 100,
      );
      final short =
          item('en2', title: 'Another short update', summary: 'Small note.');
      final pages = paginate([english, short, chinese]);
      expect(pages, [
        ['en', 'en2'],
        ['zh'],
      ]);
    });

    test('aims for roughly 30 percent two-card pages', () {
      final items = [
        for (var i = 0; i < 12; i++)
          item('short-$i', title: '短标题 $i', summary: '短摘要 $i，够说明。'),
      ];
      final pages = paginate(items);
      final pairs = pages.where((page) => page.length == 2).length;
      expect(pairs, greaterThanOrEqualTo(2));
      expect(pairs / pages.length, inInclusiveRange(0.25, 0.40));
    });

    test('pairs two image cards only when both stay compact', () {
      final pages = paginate([
        item('img-a',
            image: 'https://example.com/a.jpg',
            imageWidth: 1200,
            imageHeight: 800),
        item('img-b',
            image: 'https://example.com/b.jpg',
            imageWidth: 1200,
            imageHeight: 800),
        item('img-c',
            image: 'https://example.com/c.jpg',
            imageWidth: 1200,
            imageHeight: 800),
        item('img-d',
            image: 'https://example.com/d.jpg',
            imageWidth: 1200,
            imageHeight: 800),
      ]);
      expect(pages.first, ['img-a', 'img-b']);
    });

    test('spends the pairing budget on the emptiest text pages first', () {
      final pages = paginate([
        item('img-a',
            image: 'https://example.com/a.jpg',
            imageWidth: 1200,
            imageHeight: 800),
        item('img-b',
            image: 'https://example.com/b.jpg',
            imageWidth: 1200,
            imageHeight: 800),
        item('img-c',
            image: 'https://example.com/c.jpg',
            imageWidth: 1200,
            imageHeight: 800),
        item('text-a'),
        item('text-b'),
        item('text-c'),
      ]);
      // 只有 1 个双卡预算时，先合两条短无图，而不是前面的两张图。
      expect(
        pages.any((page) => page.join(',') == 'text-a,text-b'),
        isTrue,
      );
      expect(pages.first, ['img-a']);
    });

    test('does not pair a long image with a short card', () {
      final pages = paginate([
        item('long-image',
            image: 'https://example.com/long.jpg',
            imageWidth: 800,
            imageHeight: 2400),
        item('short-a'),
        item('short-b'),
        item('short-c'),
      ]);
      expect(pages.first, ['long-image']);
    });
  });
}
