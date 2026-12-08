import 'dart:math';

/// 排序候选。把「内容本身值不值得看」和「跟你有没有关系」拆开，
/// 最后再融合；模型权重只是其中一项，不再直接决定最终顺序。
class RankCandidate {
  const RankCandidate({
    required this.id,
    required this.title,
    required this.source,
    required this.category,
    required this.match,
    required this.relevance,
    required this.quality,
    required this.specificity,
    required this.clickbait,
    required this.keywords,
    this.publishedAt,
    this.hasImage = false,
    this.exploreSuggested = false,
    this.payload,
  });

  final String id;
  final String title;
  final String source;
  final String category;

  /// 画像匹配，0–1。
  final double match;

  /// 模型或本地给出的内容价值，0–1。
  final double relevance;

  /// 来源质量，0–1。
  final double quality;

  /// 标题具体度，0–1。
  final double specificity;

  /// 标题党程度，0–1。
  final double clickbait;

  final List<String> keywords;
  final DateTime? publishedAt;
  final bool hasImage;
  final bool exploreSuggested;
  final Object? payload;

  /// 新鲜度：36 小时半衰，超过三天接近 0。
  double get freshness {
    final time = publishedAt;
    if (time == null) return 0.35;
    final hours = DateTime.now().difference(time).inMinutes / 60.0;
    return exp(-max(0.0, hours) / 36.0).clamp(0.0, 1.0);
  }

  /// 融合分。没有画像时降低 match 权重，避免冷启动全是随机内容；
  /// 画像稳定后再把「跟你相关」抬到主位。
  double baseScore(double profileStrength) {
    final cold = profileStrength < 0.9;
    final rel = cold ? 0.40 : 0.38;
    final mat = cold ? 0.10 : 0.34;
    final fresh = cold ? 0.26 : 0.14;
    final quality = cold ? 0.16 : 0.09;
    final spec = cold ? 0.08 : 0.05;
    final value = rel * relevance.clamp(0.0, 1.0) +
        mat * match.clamp(0.0, 1.0) +
        fresh * freshness +
        quality * this.quality.clamp(0.0, 1.0) +
        spec * specificity.clamp(0.0, 1.0) -
        0.16 * clickbait.clamp(0.0, 1.0);
    return value;
  }
}

class RankedCandidate {
  const RankedCandidate({
    required this.item,
    required this.score,
    this.explore = false,
  });

  final RankCandidate item;
  final double score;
  final bool explore;
}

/// 本地排序器。
///
/// 推荐位用「融合分 + 同源/同领域/同关键词惩罚」做贪心挑选；
/// 探索位单独算「新鲜 + 来源质量 + 低匹配 + 新领域」，不拿推荐剩下的
/// 边角料凑数。这样模型只负责判断内容值不值得看，不再独自决定版面。
class Ranker {
  Ranker._();

  static const _sourcePenalty = 0.16;
  static const _categoryPenalty = 0.08;
  static const _keywordPenalty = 0.08;

  static const _maxPerSource = 1;
  static const _maxPerCategory = 3;
  static const _maxPerTopic = 1;

  static List<RankedCandidate> rank(
    List<RankCandidate> pool, {
    required int limit,
    required double profileStrength,
    Set<String> excludeIds = const {},
    bool explore = false,
    int minImages = 0,
  }) {
    if (pool.isEmpty || limit <= 0) return const [];
    final available = pool
        .where((item) => !excludeIds.contains(item.id))
        .toList(growable: true);
    final picked = <RankedCandidate>[];
    final sourceCount = <String, int>{};
    final categoryCount = <String, int>{};
    final topicCount = <String, int>{};

    while (picked.length < limit && available.isNotEmpty) {
      final needImage = picked.length < minImages;
      var bestIndex = -1;
      var bestValue = double.negativeInfinity;
      var fallbackIndex = 0;
      var fallbackValue = double.negativeInfinity;
      var imageFallbackIndex = -1;
      var imageFallbackValue = double.negativeInfinity;

      for (var i = 0; i < available.length; i++) {
        final item = available[i];
        final load = _topicLoad(item.keywords, topicCount);
        var value =
            explore ? _exploreScore(item) : item.baseScore(profileStrength);
        value -= _sourcePenalty * (sourceCount[item.source] ?? 0);
        value -= _categoryPenalty * (categoryCount[item.category] ?? 0);
        value -= _keywordPenalty * load;

        if (value > fallbackValue) {
          fallbackValue = value;
          fallbackIndex = i;
        }
        if (needImage && item.hasImage && value > imageFallbackValue) {
          imageFallbackValue = value;
          imageFallbackIndex = i;
        }
        final eligible = (sourceCount[item.source] ?? 0) < _maxPerSource &&
            (categoryCount[item.category] ?? 0) < _maxPerCategory &&
            load < _maxPerTopic &&
            (!needImage || item.hasImage);
        if (eligible && value > bestValue) {
          bestValue = value;
          bestIndex = i;
        }
      }

      // 池子不够多样时允许突破软上限，但优先选仍然满足约束的条目。
      // 有图片配额时，先保证图片，再谈来源/领域重复。
      final chosenIndex = bestIndex >= 0
          ? bestIndex
          : (needImage && imageFallbackIndex >= 0
              ? imageFallbackIndex
              : fallbackIndex);
      final chosen = available.removeAt(chosenIndex);
      picked.add(RankedCandidate(
        item: chosen,
        score: bestIndex >= 0 ? bestValue : fallbackValue,
        explore: explore,
      ));
      sourceCount[chosen.source] = (sourceCount[chosen.source] ?? 0) + 1;
      categoryCount[chosen.category] =
          (categoryCount[chosen.category] ?? 0) + 1;
      for (final word in chosen.keywords) {
        topicCount[word] = (topicCount[word] ?? 0) + 1;
      }
    }
    return picked;
  }

  /// 推荐位：正常融合排序，可指定前 N 条优先有图。
  static List<RankedCandidate> recommend(
    List<RankCandidate> pool, {
    required int limit,
    required double profileStrength,
    Set<String> excludeIds = const {},
    int minImages = 0,
  }) {
    return rank(
      pool,
      limit: limit,
      profileStrength: profileStrength,
      excludeIds: excludeIds,
      minImages: minImages,
    );
  }

  /// 探索位：先保证新领域、新来源，再按新鲜度和质量挑。
  static List<RankedCandidate> explore(
    List<RankCandidate> pool, {
    required int limit,
    required double profileStrength,
    Set<String> excludeIds = const {},
    Set<String> excludeCategories = const {},
    Set<String> excludeSources = const {},
    Set<String> excludeTopics = const {},
    int minImages = 0,
  }) {
    if (pool.isEmpty || limit <= 0) return const [];
    final excludedTopics = excludeTopics.map((e) => e.toLowerCase()).toSet();
    final available = pool
        .where((item) => !excludeIds.contains(item.id))
        .toList(growable: true);
    final preferred = available
        .where((item) =>
            !excludeCategories.contains(item.category) &&
            !excludeSources.contains(item.source) &&
            !_hasExcludedTopic(item, excludedTopics))
        .toList();
    final preferredIds = preferred.map((e) => e.id).toSet();
    // 新领域/新来源/新主题优先；只有这些条目被挑完或都不满足约束时，
    // 才退回推荐里已经出现过的方向，保证探索位仍有内容。
    final candidates = List<RankCandidate>.of(available);
    final picked = <RankedCandidate>[];
    final sourceCount = <String, int>{};
    final categoryCount = <String, int>{};
    final topicCount = <String, int>{};

    while (picked.length < limit &&
        (candidates.isNotEmpty || available.isNotEmpty)) {
      if (candidates.isEmpty) {
        // 新领域候选不够时，再把推荐用过的领域补进来，避免探索位缺卡。
        candidates.addAll(available);
        available.clear();
      }
      final needImage = picked.length < minImages;
      if (needImage &&
          !candidates.any((e) => e.hasImage) &&
          available.any((e) => e.hasImage)) {
        // 探索位也要凑图片配额，把池里现成的有图候选提前拿进来。
        final imageCandidates =
            available.where((e) => e.hasImage).toList(growable: false);
        candidates.addAll(imageCandidates);
        available.removeWhere((e) => e.hasImage);
      }
      var bestIndex = -1;
      var bestValue = double.negativeInfinity;
      var fallbackIndex = 0;
      var fallbackValue = double.negativeInfinity;
      var imageFallbackIndex = -1;
      var imageFallbackValue = double.negativeInfinity;
      final requirePreferred = preferredIds.isNotEmpty;

      for (var i = 0; i < candidates.length; i++) {
        final item = candidates[i];
        final load = _topicLoad(item.keywords, topicCount);
        var value = _exploreScore(item);
        if (!excludeCategories.contains(item.category)) value += 0.06;
        if (!excludeSources.contains(item.source)) value += 0.04;
        value -= 0.18 * (sourceCount[item.source] ?? 0);
        value -= 0.10 * (categoryCount[item.category] ?? 0);
        value -= _keywordPenalty * load;

        if (value > fallbackValue) {
          fallbackValue = value;
          fallbackIndex = i;
        }
        if (needImage && item.hasImage && value > imageFallbackValue) {
          imageFallbackValue = value;
          imageFallbackIndex = i;
        }
        final eligible = (sourceCount[item.source] ?? 0) < _maxPerSource &&
            (categoryCount[item.category] ?? 0) < 2 &&
            load < 1 &&
            !_hasExcludedTopic(item, excludedTopics) &&
            (!needImage || item.hasImage) &&
            (!requirePreferred || preferredIds.contains(item.id) || needImage);
        if (eligible && value > bestValue) {
          bestValue = value;
          bestIndex = i;
        }
      }

      final chosenIndex = bestIndex >= 0
          ? bestIndex
          : (needImage && imageFallbackIndex >= 0
              ? imageFallbackIndex
              : fallbackIndex);
      final chosen = candidates.removeAt(chosenIndex);
      preferredIds.remove(chosen.id);
      available.remove(chosen);
      picked.add(RankedCandidate(
        item: chosen,
        score: bestIndex >= 0 ? bestValue : fallbackValue,
        explore: true,
      ));
      sourceCount[chosen.source] = (sourceCount[chosen.source] ?? 0) + 1;
      categoryCount[chosen.category] =
          (categoryCount[chosen.category] ?? 0) + 1;
      for (final word in chosen.keywords) {
        topicCount[word] = (topicCount[word] ?? 0) + 1;
      }
    }
    return picked;
  }

  static double _exploreScore(RankCandidate item) {
    return item.freshness * 0.38 +
        item.quality.clamp(0.0, 1.0) * 0.24 +
        (1 - item.match.clamp(0.0, 1.0)) * 0.18 +
        item.specificity.clamp(0.0, 1.0) * 0.08 +
        (item.exploreSuggested ? 0.10 : 0.0) -
        item.clickbait.clamp(0.0, 1.0) * 0.10;
  }

  static double _topicLoad(List<String> words, Map<String, int> counts) {
    var load = 0;
    for (final word in words) {
      load = max(load, counts[word] ?? 0);
    }
    return load.toDouble();
  }

  static bool _hasExcludedTopic(RankCandidate item, Set<String> excluded) {
    if (excluded.isEmpty || item.keywords.isEmpty) return false;
    return excluded.contains(item.keywords.first.toLowerCase());
  }
}
