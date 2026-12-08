import 'package:flutter_test/flutter_test.dart';
import 'package:sift/services/ranker.dart';

RankCandidate candidate(
  String id, {
  String source = 'source-a',
  String category = '科技',
  double relevance = 0.8,
  double match = 0.2,
  double quality = 0.7,
  double specificity = 0.6,
  double clickbait = 0,
  List<String> keywords = const ['AI'],
  DateTime? publishedAt,
  bool exploreSuggested = false,
  bool hasImage = false,
}) {
  return RankCandidate(
    id: id,
    title: id,
    source: source,
    category: category,
    match: match,
    relevance: relevance,
    quality: quality,
    specificity: specificity,
    clickbait: clickbait,
    keywords: keywords,
    publishedAt: publishedAt ?? DateTime.now(),
    exploreSuggested: exploreSuggested,
    hasImage: hasImage,
  );
}

void main() {
  group('Ranker', () {
    test('penalizes repeated source and category', () {
      final pool = [
        for (var i = 0; i < 6; i++)
          candidate('same-$i', source: 'same', category: '科技', relevance: 0.95),
        candidate('other-1', source: 'other', category: '生活', relevance: 0.70),
        candidate('other-2', source: 'other2', category: '美食', relevance: 0.68),
      ];
      final picked = Ranker.recommend(pool, limit: 5, profileStrength: 2);
      expect(picked.length, 5);
      expect(picked.first.item.source, 'same');
      expect(picked.where((e) => e.item.source == 'same').length, lessThan(5));
    });

    test('caps one topic so eight slots are not eight reposts', () {
      final topics = ['生活', '美食', '学术', '旅行'];
      final pool = [
        for (var i = 0; i < 8; i++)
          candidate(
            'qwen-$i',
            source: 'qwen-source-$i',
            category: '科技',
            relevance: 0.98,
            keywords: const ['大模型', 'Qwen4'],
          ),
        for (var i = 0; i < topics.length; i++)
          candidate(
            'other-$i',
            source: 'other-source-$i',
            category: topics[i],
            relevance: 0.62,
            keywords: [topics[i]],
          ),
      ];
      final picked = Ranker.recommend(pool, limit: 5, profileStrength: 2);
      expect(picked.where((e) => e.item.keywords.contains('大模型')).length,
          lessThanOrEqualTo(1));
      expect(picked.map((e) => e.item.category).toSet().length, greaterThan(1));
    });

    test('exploration prefers categories outside recommendation', () {
      final pool = [
        candidate('tech-1', source: 'a', category: '科技', match: 0.9),
        candidate('tech-2', source: 'b', category: '科技', match: 0.8),
        candidate('food-1', source: 'c', category: '美食', match: 0.05),
        candidate('life-1', source: 'd', category: '生活', match: 0.02),
        candidate('academic-1', source: 'e', category: '学术', match: 0.01),
        candidate('travel-1', source: 'f', category: '旅行', match: 0.03),
      ];
      final picked = Ranker.explore(
        pool,
        limit: 4,
        profileStrength: 2,
        excludeCategories: {'科技'},
      );
      expect(picked.length, 4);
      expect(picked.map((e) => e.item.category).toSet().length, greaterThan(1));
      expect(picked.first.item.category, isNot('科技'));
    });

    test('clickbait loses to a calmer headline with similar relevance', () {
      final calm = candidate('calm', relevance: 0.82, clickbait: 0);
      final loud = candidate('loud', relevance: 0.82, clickbait: 1);
      final picked = Ranker.recommend(
        [loud, calm],
        limit: 1,
        profileStrength: 2,
      );
      expect(picked.first.item.id, 'calm');
    });

    test('cold start does not let a weak profile term dominate', () {
      final relevant = candidate('relevant', match: 1.0, relevance: 0.5);
      final fresh = candidate(
        'fresh',
        match: 0,
        relevance: 0.85,
        publishedAt: DateTime.now(),
      );
      final picked = Ranker.recommend(
        [relevant, fresh],
        limit: 1,
        profileStrength: 0,
      );
      expect(picked.first.item.id, 'fresh');
    });

    test('image quota picks covers before higher-scored text cards', () {
      final pool = [
        for (var i = 0; i < 5; i++)
          candidate('text-$i',
              source: 'text-source-$i',
              category: '生活',
              relevance: 0.99),
        for (var i = 0; i < 3; i++)
          candidate('image-$i',
              source: 'image-source-$i',
              category: '科技',
              relevance: 0.30,
              hasImage: true),
      ];
      final picked = Ranker.recommend(
        pool,
        limit: 5,
        profileStrength: 2,
        minImages: 2,
      );
      expect(picked.length, 5);
      expect(picked.take(2).every((e) => e.item.hasImage), isTrue);
    });

    test('exploration image quota reaches covers outside recommendation',
        () {
      final pool = [
        candidate('image-tech',
            source: 'a', category: '科技', relevance: 0.2, hasImage: true),
        candidate('image-food',
            source: 'b', category: '美食', relevance: 0.2, hasImage: true),
        candidate('image-life',
            source: 'c', category: '生活', relevance: 0.2, hasImage: true),
        candidate('text-travel', source: 'd', category: '旅行', relevance: 0.9),
      ];
      final picked = Ranker.explore(
        pool,
        limit: 2,
        profileStrength: 2,
        excludeCategories: {'科技'},
        minImages: 1,
      );
      expect(picked.first.item.hasImage, isTrue);
    });
  });
}
