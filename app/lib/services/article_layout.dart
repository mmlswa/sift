import 'dart:ui' show Size;

import '../models/digest_item.dart';

/// 图片在卡片里的呈现方式。
///
/// 只按“图片本身的尺寸/比例”和“这一页有几条”决定，不绑定某个固定宽高比：
/// - tiny：分辨率太低，直接放弃；
/// - side：低清图或双条页，缩成侧边小图；
/// - long：极端长图，首页只展示上半部分；
/// - top：正常横图/方图，按原始比例给高度。
enum ArticleImageMode { none, side, top, long }

class ArticleImageLayout {
  ArticleImageLayout._();

  static ArticleImageMode modeFor(
    DigestItem item, {
    required bool compact,
    int? width,
    int? height,
  }) {
    if (item.imageUrl.isEmpty) return ArticleImageMode.none;
    final w = width ?? item.imageWidth;
    final h = height ?? item.imageHeight;
    final hasSize = w > 0 && h > 0;
    if (hasSize && (w < 240 || h < 140)) return ArticleImageMode.none;
    if (compact) return ArticleImageMode.side;
    if (hasSize && (w < 480 || h < 240)) return ArticleImageMode.side;
    if (hasSize && w / h < 0.55) return ArticleImageMode.long;
    return ArticleImageMode.top;
  }

  /// 侧图缩略图的最大外框；尺寸按图片比例收缩，避免用一块灰底把图包住。
  static Size thumbSize(
    DigestItem item, {
    required bool compact,
    int? width,
    int? height,
  }) {
    final maxWidth = compact ? 104.0 : 120.0;
    final maxHeight = compact ? 96.0 : 120.0;
    final w = width ?? item.imageWidth;
    final h = height ?? item.imageHeight;
    final aspect = w > 0 && h > 0 ? w / h : item.imageAspect;
    if (aspect == null || aspect <= 0) {
      return Size(compact ? 84 : 104, compact ? 84 : 104);
    }
    if (aspect >= maxWidth / maxHeight) {
      return Size(maxWidth, maxWidth / aspect);
    }
    return Size(maxHeight * aspect, maxHeight);
  }
}
