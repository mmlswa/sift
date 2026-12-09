import '../services/title_analyzer.dart';
import 'feed_image.dart';

/// 抓取阶段的候选。这里只保留本地筛选需要的字段，
/// 模型输出会再包一层 [CuratedItem]。
class Candidate {
  const Candidate({
    required this.title,
    required this.summary,
    required this.url,
    required this.source,
    required this.image,
    this.imageWidth = 0,
    this.imageHeight = 0,
    this.sourceUrl = '',
    this.category = '综合',
    this.lang = 'zh',
    this.sourceQuality = 0.6,
    this.publishedAt,
    this.signal,
  });

  final String title;
  final String summary;
  final String url;
  final String source;

  /// 源在目录里的地址，用来读取抓取健康度；展示时仍只用名字。
  final String sourceUrl;

  final String image;
  final int imageWidth;
  final int imageHeight;
  final String category;
  final String lang;
  final double sourceQuality;
  final DateTime? publishedAt;
  final TitleSignal? signal;

  Candidate copyWith({
    TitleSignal? signal,
    String? image,
    int? imageWidth,
    int? imageHeight,
  }) =>
      Candidate(
        title: title,
        summary: summary,
        url: url,
        source: source,
        sourceUrl: sourceUrl,
        image: image ?? this.image,
        imageWidth: imageWidth ?? (image == null ? this.imageWidth : 0),
        imageHeight: imageHeight ?? (image == null ? this.imageHeight : 0),
        category: category,
        lang: lang,
        sourceQuality: sourceQuality,
        publishedAt: publishedAt,
        signal: signal ?? this.signal,
      );
}

/// 已经由模型或本地改写过的条目，是最终排序器的输入。
class CuratedItem {
  const CuratedItem({
    required this.candidate,
    required this.title,
    required this.summary,
    required this.reason,
    required this.keywords,
    required this.weight,
    this.suggestedExplore = false,
  });

  final Candidate candidate;
  final String title;
  final String summary;
  final String reason;
  final List<String> keywords;
  final double weight;
  final bool suggestedExplore;

  CuratedItem withImage(FeedImage image) => CuratedItem(
        candidate: candidate.copyWith(
          image: image.url,
          imageWidth: image.width,
          imageHeight: image.height,
        ),
        title: title,
        summary: summary,
        reason: reason,
        keywords: keywords,
        weight: weight,
        suggestedExplore: suggestedExplore,
      );
}
