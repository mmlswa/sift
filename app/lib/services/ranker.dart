import 'dart:math';

import 'dedupe.dart';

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
    this.lang = 'zh',
    this.categoryFeedback = 0,
    this.sourceFeedback = 0,
    this.publishedAt,
    this.hasImage = false,
    this.exploreSuggested = false,
    this.payload,
  });

  final String id;
  final String title;
  final String source;
  final String category;

  /// 内容语言标签，用于系统语言配额，不参与内容价值评分。
  final String lang;

  /// 画像匹配，0–1。主要来自标题提词与主题，不包含来源偏好。
  final double match;

  /// 模型或本地给出的内容价值，0–1。
  final double relevance;

  /// 来源表现，0–1。由抓取成功率和稳定产出构成。
  final double quality;

  /// 标题具体度，0–1。
  final double specificity;

  /// 标题党程度，0–1。
  final double clickbait;

  /// 用户对领域的反馈，-1..1。
  final double categoryFeedback;

  /// 用户对来源的反馈，-1..1。单次动作只产生很小的值。
  final double sourceFeedback;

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

  /// 画像置信度：0 表示冷启动，1 表示已有足够反馈。
  ///
  /// 不用 `profileStrength < 0.9` 这种硬阈值，避免一次收藏就让信息流
  /// 从“新鲜优先”跳到“画像优先”。这里用指数饱和，5.0 的尺度让一次
  /// 收藏只把个性化抬到中低区间，反馈积累后才接近 1。
  static double profileConfidence(double profileStrength) {
    final value = 1 - exp(-max(0.0, profileStrength) / 5.0);
    return value.clamp(0.0, 1.0);
  }

  /// 融合分。冷启动偏向新鲜、来源表现和主题覆盖；反馈积累后逐步把
  /// 画像匹配和领域/来源反馈抬起来，但保留固定的新鲜度底盘。
  double baseScore(double profileStrength) {
    final confidence = profileConfidence(profileStrength);
    final rel = 0.40 - 0.02 * confidence;
    final mat = 0.10 + 0.24 * confidence;
    final fresh = 0.26 - 0.12 * confidence;
    final qualityWeight = 0.16 - 0.07 * confidence;
    final spec = 0.08 - 0.03 * confidence;
    final value = rel * relevance.clamp(0.0, 1.0) +
        mat * match.clamp(0.0, 1.0) +
        fresh * freshness +
        qualityWeight * quality.clamp(0.0, 1.0) +
        spec * specificity.clamp(0.0, 1.0) +
        0.04 * categoryFeedback.clamp(-1.0, 1.0) +
        0.03 * sourceFeedback.clamp(-1.0, 1.0) -
        0.14 * clickbait.clamp(0.0, 1.0);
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
/// 推荐位用「融合分 + 同源/同领域/同主题软惩罚」做贪心挑选；
/// 探索位单独算「新鲜 + 来源表现 + 低匹配 + 新领域」，不拿推荐剩下的
/// 边角料凑数。去重只处理同一篇文章，主题集中则用软惩罚，不直接把
/// 用户明确喜欢的主题封死。
class Ranker {
  Ranker._();

  static const _sourcePenalty = 0.09;
  static const _categoryPenalty = 0.05;
  static const _topicPenalty = 0.06;

  static const _maxPerSource = 2;
  static const _maxPerCategory = 4;
  static const _maxPerTopic = 2;

  static List<RankedCandidate> rank(
    List<RankCandidate> pool, {
    required int limit,
    required double profileStrength,
    Set<String> excludeIds = const {},
    Set<String> excludeTitles = const {},
    bool explore = false,
    int minImages = 0,
    String preferredLang = '',
    int minPreferred = 0,
  }) {
    if (pool.isEmpty || limit <= 0) return const [];
    final language = preferredLang.trim().toLowerCase();
    final languageQuota = language.isEmpty ? 0 : minPreferred.clamp(0, limit);
    final available = pool
        .where((item) =>
            !excludeIds.contains(item.id) &&
            !_matchesExcludedTitle(item.title, excludeTitles))
        .toList(growable: true);
    final picked = <RankedCandidate>[];
    final sourceCount = <String, int>{};
    final categoryCount = <String, int>{};
    final topicCount = <String, int>{};
    var preferredCount = 0;

    while (picked.length < limit && available.isNotEmpty) {
      final needImage = picked.length < minImages;
      final needLanguage = languageQuota > 0 && preferredCount < languageQuota;
      var bestIndex = -1;
      var bestValue = double.negativeInfinity;
      var fallbackIndex = 0;
      var fallbackValue = double.negativeInfinity;
      var imageFallbackIndex = -1;
      var imageFallbackValue = double.negativeInfinity;

      for (var i = 0; i < available.length; i++) {
        final item = available[i];
        final sourceLoad = sourceCount[item.source] ?? 0;
        final categoryLoad = categoryCount[item.category] ?? 0;
        final topicLoad = _topicLoad(item.keywords, topicCount);
        var value =
            explore ? _exploreScore(item) : item.baseScore(profileStrength);
        value -= _sourcePenalty * sourceLoad;
        // 第一个重复主题不罚，第三篇同主题才开始明显降权。
        value -= _categoryPenalty * max(0, categoryLoad - 1);
        value -= _topicPenalty * max(0, topicLoad - 1);

        if (value > fallbackValue) {
          fallbackValue = value;
          fallbackIndex = i;
        }
        if (needImage && item.hasImage && value > imageFallbackValue) {
          imageFallbackValue = value;
          imageFallbackIndex = i;
        }
        final eligible = sourceLoad < _maxPerSource &&
            categoryLoad < _maxPerCategory &&
            topicLoad < _maxPerTopic &&
            (!needImage || item.hasImage) &&
            (!needLanguage || _sameLanguage(item.lang, language));
        if (eligible && value > bestValue) {
          bestValue = value;
          bestIndex = i;
        }
      }

      // 池子不够多样时允许突破软上限，但优先选仍然满足约束的条目。
      // 有图片/语言配额时，先保证配额，再谈来源/领域重复。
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
      if (_sameLanguage(chosen.lang, language)) preferredCount++;
      sourceCount[chosen.source] = (sourceCount[chosen.source] ?? 0) + 1;
      categoryCount[chosen.category] =
          (categoryCount[chosen.category] ?? 0) + 1;
      for (final word in chosen.keywords) {
        topicCount[word] = (topicCount[word] ?? 0) + 1;
      }
    }
    return picked;
  }

  static bool _sameLanguage(String a, String b) {
    if (b.isEmpty) return false;
    final left = a.trim().toLowerCase().split(RegExp(r'[-_]')).first;
    final right = b.trim().toLowerCase().split(RegExp(r'[-_]')).first;
    return left == right;
  }

  /// 推荐位：正常融合排序，可指定前 N 条优先有图。
  static List<RankedCandidate> recommend(
    List<RankCandidate> pool, {
    required int limit,
    required double profileStrength,
    Set<String> excludeIds = const {},
    Set<String> excludeTitles = const {},
    int minImages = 0,
    String preferredLang = '',
    int minPreferred = 0,
  }) {
    return rank(
      pool,
      limit: limit,
      profileStrength: profileStrength,
      excludeIds: excludeIds,
      excludeTitles: excludeTitles,
      minImages: minImages,
      preferredLang: preferredLang,
      minPreferred: minPreferred,
    );
  }

  /// 探索位：先保证新领域、新来源，再按新鲜度和质量挑。
  ///
  /// `excludeCategories` / `excludeSources` / `excludeTopics` 是“推荐里
  /// 已经出现过的方向”，这里只作为软加成，不做硬过滤。这样当某个方向
  /// 没有替代内容时，探索位仍能拿到高质量内容，而不是硬塞不相关文章。
  static List<RankedCandidate> explore(
    List<RankCandidate> pool, {
    required int limit,
    required double profileStrength,
    Set<String> excludeIds = const {},
    Set<String> excludeTitles = const {},
    Set<String> excludeCategories = const {},
    Set<String> excludeSources = const {},
    Set<String> excludeTopics = const {},
    int minImages = 0,
    String preferredLang = '',
    int minPreferred = 0,
  }) {
    if (pool.isEmpty || limit <= 0) return const [];
    final language = preferredLang.trim().toLowerCase();
    final languageQuota = language.isEmpty ? 0 : minPreferred.clamp(0, limit);
    final excludedTopics = excludeTopics.map((e) => e.toLowerCase()).toSet();
    final available = pool
        .where((item) =>
            !excludeIds.contains(item.id) &&
            !_matchesExcludedTitle(item.title, excludeTitles))
        .toList(growable: true);
    final picked = <RankedCandidate>[];
    final sourceCount = <String, int>{};
    final categoryCount = <String, int>{};
    final topicCount = <String, int>{};
    var preferredCount = 0;

    while (picked.length < limit && available.isNotEmpty) {
      final needImage = picked.length < minImages;
      final needLanguage = languageQuota > 0 && preferredCount < languageQuota;
      var bestIndex = -1;
      var bestValue = double.negativeInfinity;
      var fallbackIndex = 0;
      var fallbackValue = double.negativeInfinity;
      var imageFallbackIndex = -1;
      var imageFallbackValue = double.negativeInfinity;

      for (var i = 0; i < available.length; i++) {
        final item = available[i];
        final sourceLoad = sourceCount[item.source] ?? 0;
        final categoryLoad = categoryCount[item.category] ?? 0;
        final topicLoad = _topicLoad(item.keywords, topicCount);
        var value = _exploreScore(item);
        if (!excludeCategories.contains(item.category)) value += 0.06;
        if (!excludeSources.contains(item.source)) value += 0.04;
        if (!_hasExcludedTopic(item, excludedTopics)) value += 0.03;
        value -= 0.10 * sourceLoad;
        value -= 0.06 * categoryLoad;
        value -= _topicPenalty * max(0, topicLoad - 1);

        if (value > fallbackValue) {
          fallbackValue = value;
          fallbackIndex = i;
        }
        if (needImage && item.hasImage && value > imageFallbackValue) {
          imageFallbackValue = value;
          imageFallbackIndex = i;
        }
        final eligible = sourceLoad < 2 &&
            categoryLoad < 2 &&
            topicLoad < 2 &&
            (!needImage || item.hasImage) &&
            (!needLanguage || _sameLanguage(item.lang, language));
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
      final chosen = available.removeAt(chosenIndex);
      picked.add(RankedCandidate(
        item: chosen,
        score: bestIndex >= 0 ? bestValue : fallbackValue,
        explore: true,
      ));
      if (_sameLanguage(chosen.lang, language)) preferredCount++;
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
    return item.freshness * 0.34 +
        item.quality.clamp(0.0, 1.0) * 0.22 +
        (1 - item.match.clamp(0.0, 1.0)) * 0.16 +
        item.specificity.clamp(0.0, 1.0) * 0.08 +
        (item.exploreSuggested ? 0.14 : 0.0) -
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

  static bool _matchesExcludedTitle(String title, Set<String> excluded) {
    if (excluded.isEmpty) return false;
    for (final other in excluded) {
      if (Dedupe.titleSimilarity(title, other) >= 0.80) return true;
    }
    return false;
  }
}
