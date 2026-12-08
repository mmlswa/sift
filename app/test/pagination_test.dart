import 'package:flutter_test/flutter_test.dart';
import 'package:sift/models/digest_item.dart';
import 'package:sift/services/explore.dart';

DigestItem item(
  String id, {
  String title = '短标题',
  String summary = '短摘要，足够说明这条在讲什么。',
  String image = '',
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
  });
}
