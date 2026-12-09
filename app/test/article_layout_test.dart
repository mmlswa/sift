import 'package:flutter_test/flutter_test.dart';
import 'package:sift/models/digest_item.dart';
import 'package:sift/services/article_layout.dart';

DigestItem imageItem({
  int width = 1200,
  int height = 800,
  String id = 'image',
}) {
  return DigestItem(
    articleId: id,
    personalizedTitle: '一张配图的标题',
    summary: '一段摘要，用来检查图片和正文的排版关系。',
    recommendationReason: '',
    relevanceScore: 0.5,
    reliabilityLevel: 'medium',
    title: '一张配图的标题',
    canonicalUrl: 'https://example.com/$id',
    imageUrl: 'https://example.com/$id.jpg',
    imageWidth: width,
    imageHeight: height,
    sourceName: '测试源',
    publishedAt: DateTime.now(),
  );
}

void main() {
  group('ArticleImageLayout', () {
    test('normal landscape image uses a proportional top image', () {
      expect(
        ArticleImageLayout.modeFor(imageItem(width: 1200, height: 800),
            compact: false),
        ArticleImageMode.top,
      );
    });

    test('low resolution image shrinks to a side thumbnail', () {
      expect(
        ArticleImageLayout.modeFor(imageItem(width: 320, height: 180),
            compact: false),
        ArticleImageMode.side,
      );
    });

    test('tiny image is dropped instead of shown blurry', () {
      expect(
        ArticleImageLayout.modeFor(imageItem(width: 160, height: 90),
            compact: false),
        ArticleImageMode.none,
      );
    });

    test('extreme long image becomes a partial banner', () {
      expect(
        ArticleImageLayout.modeFor(imageItem(width: 800, height: 2400),
            compact: false),
        ArticleImageMode.long,
      );
      expect(
        ArticleImageLayout.modeFor(imageItem(width: 800, height: 1400),
            compact: false),
        ArticleImageMode.top,
      );
      expect(
        ArticleImageLayout.modeFor(imageItem(width: 870, height: 1600),
            compact: false),
        ArticleImageMode.long,
      );
      expect(
        ArticleImageLayout.modeFor(imageItem(width: 880, height: 1600),
            compact: false),
        ArticleImageMode.top,
      );
    });

    test('two-card page uses side images regardless of normal aspect', () {
      expect(
        ArticleImageLayout.modeFor(imageItem(width: 1200, height: 800),
            compact: true),
        ArticleImageMode.side,
      );
    });

    test('side thumbnails fit inside a bounded box without gray bars', () {
      final normal = imageItem(width: 1200, height: 800);
      final portrait = imageItem(width: 600, height: 1200, id: 'portrait');
      final wide = imageItem(width: 1600, height: 500, id: 'wide');
      for (final item in [normal, portrait, wide]) {
        final size = ArticleImageLayout.thumbSize(item, compact: true);
        expect(size.width, lessThanOrEqualTo(104));
        expect(size.height, lessThanOrEqualTo(96));
        final expected = item.imageWidth / item.imageHeight;
        expect(size.width / size.height, closeTo(expected, 0.01));
      }
    });

    test('clarity thresholds are explicit at the edge', () {
      expect(
        ArticleImageLayout.modeFor(imageItem(width: 479, height: 300),
            compact: false),
        ArticleImageMode.side,
      );
      expect(
        ArticleImageLayout.modeFor(imageItem(width: 480, height: 300),
            compact: false),
        ArticleImageMode.top,
      );
      expect(
        ArticleImageLayout.modeFor(imageItem(width: 160, height: 90),
            compact: false),
        ArticleImageMode.none,
      );
    });
  });
}
