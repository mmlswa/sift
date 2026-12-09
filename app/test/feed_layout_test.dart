import 'package:flutter_test/flutter_test.dart';
import 'package:sift/models/digest_item.dart';
import 'package:sift/services/feed_layout.dart';

DigestItem item(
  String id, {
  String title = '一条短标题',
  String summary = '一段短摘要。',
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
  group('FeedLayout', () {
    test('keeps the original order and never drops an item', () {
      final items = [
        item('a', image: 'https://example.com/a.jpg',
            imageWidth: 1200, imageHeight: 800),
        item('b'),
        item('c'),
        item('d', image: 'https://example.com/d.jpg',
            imageWidth: 1200, imageHeight: 800),
      ];
      final slots = FeedLayout.slots(items);
      final flat = slots.expand((slot) => slot.items).map((e) => e.articleId);
      expect(flat, ['a', 'b', 'c', 'd']);
    });

    test('keeps consecutive brief items as separate full-width rows', () {
      final slots = FeedLayout.slots([
        item('a', image: 'https://example.com/a.jpg',
            imageWidth: 1200, imageHeight: 800),
        item('b'),
        item('c'),
      ]);
      expect(slots[0].variant, FeedCardVariant.lead);
      expect(slots[1].variant, FeedCardVariant.brief);
      expect(slots[1].isPair, isFalse);
      expect(slots[2].variant, FeedCardVariant.brief);
      expect(slots[2].isPair, isFalse);
    });

    test('does not lead with a text-only item or a low-res image', () {
      final slots = FeedLayout.slots([
        item('text-only'),
        item('tiny', image: 'https://example.com/t.jpg',
            imageWidth: 200, imageHeight: 120),
        item('normal', image: 'https://example.com/n.jpg',
            imageWidth: 1200, imageHeight: 800),
      ]);
      expect(slots.every((slot) => slot.variant != FeedCardVariant.lead),
          isTrue);
    });

    test('uses a lead about every six to eight items', () {
      final items = [
        for (var i = 0; i < 20; i++)
          item('img-$i', image: 'https://example.com/$i.jpg',
              imageWidth: 1200, imageHeight: 800),
      ];
      final slots = FeedLayout.slots(items);
      final leadIndexes = <int>[];
      var index = 0;
      for (final slot in slots) {
        if (slot.variant == FeedCardVariant.lead) leadIndexes.add(index);
        index += slot.items.length;
      }
      expect(leadIndexes.first, 0);
      for (var i = 1; i < leadIndexes.length; i++) {
        expect(leadIndexes[i] - leadIndexes[i - 1], inInclusiveRange(6, 8));
      }
    });

    test('a long image is standard, not a lead', () {
      final slots = FeedLayout.slots([
        item('long', image: 'https://example.com/long.jpg',
            imageWidth: 800, imageHeight: 2400),
      ]);
      expect(slots.single.variant, FeedCardVariant.standard);
    });
  });
}
