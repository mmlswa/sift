/// 一张从 RSS 或原文页拿到的配图。
///
/// 尺寸不一定存在：不少源只给 URL。排版层把 0 当作“未知”，
/// 不会因为缺少尺寸就误判成低清图。
class FeedImage {
  const FeedImage({required this.url, this.width = 0, this.height = 0});

  final String url;
  final int width;
  final int height;

  bool get hasDimensions => width > 0 && height > 0;

  double? get aspect => hasDimensions ? width / height : null;

  /// 卡片大图至少需要的短边/长边。低于这个尺寸的图只做小缩略图。
  bool get isLowRes => hasDimensions && (width < 480 || height < 240);

  /// 连小缩略图都不值得占位置。
  bool get isTiny => hasDimensions && (width < 240 || height < 140);

  /// 极端长图：阅读页可以完整看，首页只展示上半部分。
  bool get isLong => aspect != null && aspect! < 0.55;

  FeedImage copyWith({String? url, int? width, int? height}) => FeedImage(
        url: url ?? this.url,
        width: width ?? this.width,
        height: height ?? this.height,
      );
}
