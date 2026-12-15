import '../services/typography.dart';

/// 源站常用「点这里看原文」当摘要，直接显示会像一条坏掉的链接。
final _placeholderSummary = RegExp(
  r'^(点击|点此|阅读|查看|继续|打开|详见)?\s*(查看|阅读|阅读全文|查看全文|查看原文|详情|原文)?\s*(全文|原文|详情|更多)?\s*[>》»…\.]*$',
);

/// 摘要清洗：去掉残留标签和导航类占位文案，其余原样保留。
String cleanSummary(String raw) {
  final text = raw
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (text.isEmpty) return '';
  if (text.length <= 12 && _placeholderSummary.hasMatch(text)) return '';
  final lower = text.toLowerCase();
  if (lower == 'read more' ||
      lower == 'continue reading' ||
      lower == 'read more…') {
    return '';
  }
  return text;
}

/// 一条个性化信息流内容，字段与后端 DigestOut 对齐。
///
/// 后端已完成排版：`layout` 决定整屏还是紧凑，`pages` 决定哪几条合在一屏。
/// 客户端只负责按这两项渲染，不自己判断排版。
class DigestItem {
  const DigestItem({
    required this.articleId,
    required this.personalizedTitle,
    required this.summary,
    required this.recommendationReason,
    required this.relevanceScore,
    required this.reliabilityLevel,
    required this.title,
    required this.canonicalUrl,
    this.category = '',
    this.imageUrl = '',
    this.imageWidth = 0,
    this.imageHeight = 0,
    this.rawSummary = '',
    this.sourceName = '',
    this.aiSummary = false,
    this.evidenceLinks = const [],
    this.keywords = const [],
    this.layout = 'full',
    this.publishedAt,
    this.body = const [],
  });

  final String articleId;
  final String personalizedTitle;
  final String summary;
  final String recommendationReason;
  final double relevanceScore;
  final String reliabilityLevel;
  final String title;
  final String canonicalUrl;
  final String category;
  final String imageUrl;
  final int imageWidth;
  final int imageHeight;

  /// 源站摘要，用于关闭大模型总结时回退。
  final String rawSummary;
  final String sourceName;

  /// 本条摘要是否为模型改写。仅当真正调用过模型时才为 true，
  /// 用于卡片上的「AI 摘要」标识；源站摘要不标注。
  final bool aiSummary;

  final List<String> evidenceLinks;
  final List<String> keywords;
  final String layout;
  final DateTime? publishedAt;

  /// 正文段落。在线时来自后端抽取，内置演示时来自 assets/demo/feed.json。
  final List<String> body;

  bool get isCompact => layout == 'compact';

  bool get hasImage => imageUrl.isNotEmpty;

  bool get hasImageSize => imageWidth > 0 && imageHeight > 0;

  double? get imageAspect => hasImageSize ? imageWidth / imageHeight : null;

  /// 大图放大会糊的图片，只做小缩略图。
  bool get isLowResImage =>
      hasImageSize && (imageWidth < 480 || imageHeight < 240);

  /// 连小缩略图都不值得占位置。
  bool get isTinyImage =>
      hasImageSize && (imageWidth < 240 || imageHeight < 140);

  /// 极端长图，首页只展示上半部分，阅读页仍可完整查看。
  bool get isLongImage => imageAspect != null && imageAspect! < 0.55;

  String get reliabilityLabel => switch (reliabilityLevel) {
        'high' => '高可信',
        'medium' => '中等可信',
        _ => '待核验',
      };

  String get publishedLabel {
    final date = publishedAt;
    if (date == null) return '';
    final local = date.toLocal();
    final now = DateTime.now();
    final diff = now.difference(local);
    if (diff.inMinutes < 60) return '${diff.inMinutes.clamp(1, 59)} 分钟前';
    if (diff.inHours < 24) return '${diff.inHours} 小时前';
    if (diff.inDays < 7) return '${diff.inDays} 天前';
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
  }

  /// 落盘用，字段与 fromJson 对齐。
  Map<String, dynamic> toJson() => {
        'article_id': articleId,
        'personalized_title': personalizedTitle,
        'summary': summary,
        'recommendation_reason': recommendationReason,
        'relevance_score': relevanceScore,
        'reliability_level': reliabilityLevel,
        'title': title,
        'canonical_url': canonicalUrl,
        'category': category,
        'image_url': imageUrl,
        'image_width': imageWidth,
        'image_height': imageHeight,
        'raw_summary': rawSummary,
        'source_name': sourceName,
        'ai_summary': aiSummary,
        'evidence_links': evidenceLinks,
        'keywords': keywords,
        'layout': layout,
        'published_at': publishedAt?.toIso8601String(),
        'body': body,
      };

  factory DigestItem.fromJson(Map<String, dynamic> json) => DigestItem(
        articleId: json['article_id'] as String,
        personalizedTitle:
            fixApostrophes((json['personalized_title'] ?? '') as String),
        summary:
            cleanSummary(fixApostrophes((json['summary'] ?? '') as String)),
        recommendationReason: (json['recommendation_reason'] ?? '') as String,
        relevanceScore: (json['relevance_score'] as num?)?.toDouble() ?? 0,
        reliabilityLevel: (json['reliability_level'] ?? 'pending') as String,
        title: fixApostrophes((json['title'] ?? '') as String),
        canonicalUrl: (json['canonical_url'] ?? '') as String,
        category: (json['category'] ?? '') as String,
        imageUrl: (json['image_url'] ?? '') as String,
        imageWidth: (json['image_width'] as num?)?.toInt() ?? 0,
        imageHeight: (json['image_height'] as num?)?.toInt() ?? 0,
        rawSummary:
            cleanSummary(fixApostrophes((json['raw_summary'] ?? '') as String)),
        sourceName: (json['source_name'] ?? '') as String,
        aiSummary: (json['ai_summary'] as bool?) ?? false,
        evidenceLinks: ((json['evidence_links'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        keywords: ((json['keywords'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        layout: (json['layout'] ?? 'full') as String,
        body: ((json['body'] as List?) ?? const [])
            .map((e) => fixApostrophes(e.toString()))
            .toList(),
        publishedAt: json['published_at'] == null
            ? null
            : DateTime.tryParse(json['published_at'] as String)?.toLocal(),
      );

  /// 内置演示数据：字段比后端少，缺失项给安全默认值。
  factory DigestItem.demo(Map<String, dynamic> json,
          {String layout = 'full'}) =>
      DigestItem(
        articleId: (json['id'] ?? '') as String,
        personalizedTitle: fixApostrophes((json['title'] ?? '') as String),
        title: fixApostrophes((json['title'] ?? '') as String),
        summary:
            cleanSummary(fixApostrophes((json['summary'] ?? '') as String)),
        recommendationReason: '',
        relevanceScore: 1,
        reliabilityLevel: 'pending',
        canonicalUrl: (json['url'] ?? '') as String,
        category: (json['category'] ?? '') as String,
        imageUrl: (json['image'] ?? '') as String,
        imageWidth: (json['image_width'] as num?)?.toInt() ?? 0,
        imageHeight: (json['image_height'] as num?)?.toInt() ?? 0,
        rawSummary: fixApostrophes((json['summary'] ?? '') as String),
        sourceName: (json['source'] ?? '') as String,
        keywords: ((json['keywords'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        body: ((json['body'] as List?) ?? const [])
            .map((e) => fixApostrophes(e.toString()))
            .toList(),
        layout: layout,
      );
}

/// 一批信息流：内容 + 后端给的分屏计划。
class FeedBatch {
  const FeedBatch(
      {required this.items, required this.pages, this.cached = false});

  final List<DigestItem> items;

  /// 每一屏包含哪些 article_id，顺序即展示顺序。
  final List<List<String>> pages;

  /// true 表示这份内容来自本地缓存（离线或后端不可达）。
  final bool cached;

  static const empty = FeedBatch(items: [], pages: []);

  /// 把 article_id 分屏还原成内容列表。
  /// 后端没给 pages（旧数据）时，每条单独一屏。
  List<List<DigestItem>> get pageItems {
    final byId = {for (final item in items) item.articleId: item};
    final used = <String>{};
    final result = <List<DigestItem>>[];

    for (final page in pages) {
      final group = <DigestItem>[];
      for (final id in page) {
        final item = byId[id];
        if (item == null || used.contains(id)) continue;
        used.add(id);
        group.add(item);
      }
      if (group.isNotEmpty) result.add(group);
    }

    for (final item in items) {
      if (used.contains(item.articleId)) continue;
      result.add([item]);
    }
    return result;
  }

  factory FeedBatch.fromJson(Map<String, dynamic> json, {bool cached = false}) {
    final items = ((json['items'] as List?) ?? const [])
        .map((e) => DigestItem.fromJson(e as Map<String, dynamic>))
        .toList();
    final pages = ((json['pages'] as List?) ?? const [])
        .map((page) =>
            ((page as List?) ?? const []).map((e) => e.toString()).toList())
        .toList();
    return FeedBatch(items: items, pages: pages, cached: cached);
  }
}
