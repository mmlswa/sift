/// 一条个性化信息流内容，字段与后端 DigestOut 对齐。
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
    this.publishedAt,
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
  final DateTime? publishedAt;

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
        evidenceLinks: ((json['evidence_links'] as List?) ?? const []).map((e) => e.toString()).toList(),
        publishedAt: json['published_at'] == null
            ? null
            : DateTime.tryParse(json['published_at'] as String)?.toLocal(),
      );
}
