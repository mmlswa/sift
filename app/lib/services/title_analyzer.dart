import 'dart:math';

import 'keyword_library.dart';
import 'profile_store.dart';

/// 一条标题的本地分析结果。
class TitleSignal {
  const TitleSignal({
    required this.keywords,
    required this.profileTerms,
    required this.keywordScore,
    required this.profileScore,
    required this.specificity,
    required this.clickbait,
    required this.category,
  });

  /// 从标题里提取出的重要词，按相关度排序，最多 8 个。
  final List<String> keywords;

  /// 标题命中的画像词。
  final List<ProfileTerm> profileTerms;

  /// 词库命中强度，0–1。
  final double keywordScore;

  /// 画像匹配，0–1。
  final double profileScore;

  /// 标题具体度：型号、数字、专有名词越多越高，0–1。
  final double specificity;

  /// 标题党程度，0–1。排序时扣分，不直接丢弃。
  final double clickbait;

  final String category;

  /// 兼容旧调用的综合分，0–1。
  double get score {
    return (keywordScore * 0.45 +
            profileScore * 0.45 +
            specificity * 0.10 -
            clickbait * 0.35)
        .clamp(0.0, 1.0);
  }

  String get reason {
    final all = <String>[...profileTerms.map((e) => e.term), ...keywords];
    final seen = <String>{};
    return all.where((e) => e.isNotEmpty && seen.add(e)).take(4).join(' · ');
  }
}

/// 标题关键词提取器。
///
/// 只分析标题，不读正文，目的是在几百条候选里先做一轮便宜、可解释的
/// 预排序：标题命中词库越具体、越贴近画像，分越高。模型只是在这批已经
/// 排过序的候选里做最终挑选和改写，不再从零理解全部内容。
class TitleAnalyzer {
  TitleAnalyzer._();

  static final TitleAnalyzer instance = TitleAnalyzer._();

  static const _stopwords = <String>{
    '我们',
    '他们',
    '你们',
    '如何',
    '什么',
    '为什么',
    '怎么',
    '这个',
    '那个',
    '这些',
    '那些',
    '一个',
    '一种',
    '可以',
    '已经',
    '今天',
    '昨天',
    '明天',
    '最新',
    '刚刚',
    '现在',
    '真的',
    '第一',
    '终于',
    '居然',
    '竟然',
    '原来',
    '一文',
    '盘点',
    '速览',
    '全文',
    '组图',
    '视频',
    '重磅',
    '炸裂',
    '官宣',
    '突发',
    '热议',
    '刷屏',
    '必看',
    '收藏',
    '干货',
    '揭秘',
    '全网',
    '热搜',
    '速看',
    '绝了',
    '封神',
    '天花板',
    'the',
    'this',
    'that',
    'these',
    'those',
    'how',
    'why',
    'what',
    'when',
    'where',
    'who',
    'new',
    'best',
    'top',
    'and',
    'for',
    'with',
    'from',
    'into',
    'your',
    'you',
    'are',
    'was',
    'will',
    'can',
    'not',
    'but',
    'its',
    'his',
    'her',
    'our',
    'their',
    'about',
    'after',
  };

  static const _clickbait = <String>[
    '震惊',
    '重磅',
    '炸裂',
    '官宣',
    '突发',
    '全网',
    '热搜',
    '刷屏',
    '必看',
    '揭秘',
    '一文看懂',
    '速看',
    '刚刚',
    '真的太',
    '绝了',
    '封神',
    '天花板',
    '不可思议',
    '胆小勿入',
  ];

  static final _latin = RegExp(r'\b[A-Z][A-Za-z0-9.+-]{1,23}\b');
  static final _word = RegExp(r'[A-Za-z][A-Za-z0-9.+-]{2,23}');
  static final _spec = RegExp(
    r'\d+(?:\.\d+)?\s?(?:nm|GB|TB|MB|GHz|MHz|kW|W|英寸|亿|万|%|核|Hz)',
    caseSensitive: false,
  );
  static final _quoted = RegExp(r'[「“"《]([^」”"》]{2,16})[」”"》]');
  static final _split = RegExp(r'[：:，,。！？!?｜|、；;/—（）()\[\]【】]+');

  /// 需要先 await KeywordLibrary.load() 与 ProfileStore.load()。
  TitleSignal analyzeSync(String title) {
    final clean = title.trim();
    if (clean.isEmpty) {
      return const TitleSignal(
        keywords: [],
        profileTerms: [],
        keywordScore: 0,
        profileScore: 0,
        specificity: 0,
        clickbait: 0,
        category: '综合',
      );
    }

    final hits = KeywordLibrary.instance.match(clean, limit: 8);
    final keywords = <String>[];
    final seen = <String>{};
    void push(String value) {
      final term = value.trim();
      if (term.length < 2 || term.length > 24) return;
      if (_stopwords.contains(term.toLowerCase())) return;
      if (seen.add(term.toLowerCase())) keywords.add(term);
    }

    for (final hit in hits) {
      push(hit.term);
    }
    for (final match in _quoted.allMatches(clean)) {
      push(match.group(1) ?? '');
    }
    for (final match in _spec.allMatches(clean)) {
      push(match.group(0) ?? '');
    }
    for (final match in _latin.allMatches(clean)) {
      push(match.group(0) ?? '');
    }
    if (keywords.isEmpty) {
      // 英文标题没有大小写线索时，退回普通单词，跳过 the/and 这类虚词。
      for (final match in _word.allMatches(clean)) {
        push(match.group(0) ?? '');
        if (keywords.length >= 4) break;
      }
    }
    if (keywords.isEmpty) {
      for (final part in clean.split(_split)) {
        final segment = part.trim();
        if (segment.length < 2 || segment.length > 12) continue;
        if (RegExp(r'^\d+$').hasMatch(segment)) continue;
        push(segment);
        if (keywords.length >= 2) break;
      }
    }

    final category = hits.isEmpty ? '综合' : hits.first.category;
    final profile = ProfileStore.instance.matchTerms(clean, limit: 6);
    final profileScore =
        ProfileStore.instance.matchScore(clean, category: category);

    final raw = hits.take(6).fold<double>(
          0,
          (sum, hit) =>
              sum + hit.weight * (1 - min(hits.indexOf(hit), 4) * 0.06),
        );
    final keywordScore = (1 - exp(-raw / 1.9)).clamp(0.0, 1.0);

    var specificity = keywords.isEmpty ? 0.0 : 0.32;
    if (hits.isNotEmpty) {
      final top = hits.take(3).fold<double>(0, (sum, hit) => sum + hit.weight);
      specificity = max(specificity, (top / 2.8).clamp(0.0, 0.72));
    }
    if (_quoted.hasMatch(clean)) specificity += 0.08;
    if (_spec.hasMatch(clean)) specificity += 0.10;
    if (_latin.hasMatch(clean)) specificity += 0.05;
    if (keywords.isEmpty) specificity -= 0.15;
    specificity = specificity.clamp(0.0, 1.0);

    var clickbait = 0.0;
    for (final word in _clickbait) {
      if (clean.contains(word)) clickbait += 0.30;
    }
    if (RegExp(r'[!！?？]{2,}').hasMatch(clean)) clickbait += 0.12;
    clickbait = clickbait.clamp(0.0, 1.0);

    return TitleSignal(
      keywords: keywords.take(8).toList(),
      profileTerms: profile,
      keywordScore: keywordScore,
      profileScore: profileScore,
      specificity: specificity,
      clickbait: clickbait,
      category: category,
    );
  }

  Future<TitleSignal> analyze(String title) async {
    await KeywordLibrary.instance.load();
    await ProfileStore.instance.load();
    return analyzeSync(title);
  }
}
