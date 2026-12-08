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
    this.sourceName = '',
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
  final String sourceName;
  final List<String> evidenceLinks;
  final List<String> keywords;
  final String layout;
  final DateTime? publishedAt;

  /// 正文段落。在线时来自后端抽取，内置演示时来自 assets/demo/feed.json。
  final List<String> body;

  bool get isCompact => layout == 'compact';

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
        'source_name': sourceName,
        'evidence_links': evidenceLinks,
        'keywords': keywords,
        'layout': layout,
        'published_at': publishedAt?.toIso8601String(),
        'body': body,
      };

  factory DigestItem.fromJson(Map<String, dynamic> json) => DigestItem(
        articleId: json['article_id'] as String,
        personalizedTitle: (json['personalized_title'] ?? '') as String,
        summary: (json['summary'] ?? '') as String,
        recommendationReason: (json['recommendation_reason'] ?? '') as String,
        relevanceScore: (json['relevance_score'] as num?)?.toDouble() ?? 0,
        reliabilityLevel: (json['reliability_level'] ?? 'pending') as String,
        title: (json['title'] ?? '') as String,
        canonicalUrl: (json['canonical_url'] ?? '') as String,
        category: (json['category'] ?? '') as String,
        imageUrl: (json['image_url'] ?? '') as String,
        sourceName: (json['source_name'] ?? '') as String,
        evidenceLinks: ((json['evidence_links'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        keywords: ((json['keywords'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        layout: (json['layout'] ?? 'full') as String,
        body: ((json['body'] as List?) ?? const [])
            .map((e) => e.toString())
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
        personalizedTitle: (json['title'] ?? '') as String,
        title: (json['title'] ?? '') as String,
        summary: (json['summary'] ?? '') as String,
        recommendationReason: '',
        relevanceScore: 1,
        reliabilityLevel: 'pending',
        canonicalUrl: (json['url'] ?? '') as String,
        category: (json['category'] ?? '') as String,
        imageUrl: (json['image'] ?? '') as String,
        sourceName: (json['source'] ?? '') as String,
        keywords: ((json['keywords'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        body: ((json['body'] as List?) ?? const [])
            .map((e) => e.toString())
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
