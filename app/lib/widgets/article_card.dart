import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/digest_item.dart';
import '../services/article_layout.dart';
import '../services/settings.dart';
import '../theme.dart';

/// 一条内容卡片。
///
/// 版式借了杂志内页的骨架：顶部一条很细的来源/时间，正文先标题后摘要，
/// 推荐理由单独一行，底部才是关键词和操作。
///
/// 图片不是固定一个宽高比塞进去：正常图按原始比例给高度，低清图缩小成
/// 侧边缩略图，极端长图在首页只展示上半部分；双条页则统一用侧图，
/// 把正文留出来。阅读页仍会完整显示图片。
class ArticleCard extends StatefulWidget {
  const ArticleCard({
    super.key,
    required this.item,
    this.onTap,
    this.onSave,
    this.onLater,
    this.compact = false,
    this.saved = false,
    this.readLater = false,
    this.opinion,
    this.explore = false,
  });

  final DigestItem item;
  final VoidCallback? onTap;
  final VoidCallback? onSave;
  final VoidCallback? onLater;
  final bool compact;
  final bool saved;
  final bool readLater;

  /// like / dislike。为空表示还没表态。
  final String? opinion;

  /// 探索流用一个小号文字标记区分，不额外加彩色标签。
  final bool explore;

  @override
  State<ArticleCard> createState() => _ArticleCardState();
}

class _ArticleCardState extends State<ArticleCard> {
  bool _imageFailed = false;
  int _actualImageWidth = 0;
  int _actualImageHeight = 0;
  ImageStream? _imageStream;
  ImageStreamListener? _imageListener;

  DigestItem get item => widget.item;
  bool get compact => widget.compact;
  bool get saved => widget.saved;
  bool get readLater => widget.readLater;
  String? get opinion => widget.opinion;
  bool get explore => widget.explore;
  VoidCallback? get onTap => widget.onTap;
  VoidCallback? get onSave => widget.onSave;
  VoidCallback? get onLater => widget.onLater;

  int get _imageWidth =>
      _actualImageWidth > 0 ? _actualImageWidth : item.imageWidth;

  int get _imageHeight =>
      _actualImageHeight > 0 ? _actualImageHeight : item.imageHeight;

  @override
  void initState() {
    super.initState();
    AppSettings.instance.addListener(_onSettingsChanged);
    _watchImageSize();
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant ArticleCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.imageUrl != widget.item.imageUrl) {
      _imageFailed = false;
      _actualImageWidth = 0;
      _actualImageHeight = 0;
      _watchImageSize();
    }
  }

  @override
  void dispose() {
    AppSettings.instance.removeListener(_onSettingsChanged);
    final stream = _imageStream;
    final listener = _imageListener;
    if (stream != null && listener != null) {
      stream.removeListener(listener);
    }
    super.dispose();
  }

  /// RSS 没写图片尺寸时，用真实解码后的宽高补一次；低清图会在首帧后
  /// 自动缩成侧图，极端长图会自动改成只展示上半部分。
  void _watchImageSize() {
    final oldStream = _imageStream;
    final oldListener = _imageListener;
    if (oldStream != null && oldListener != null) {
      oldStream.removeListener(oldListener);
    }
    _imageStream = null;
    _imageListener = null;
    final url = item.imageUrl;
    if (url.isEmpty) return;
    final provider = url.startsWith('assets/')
        ? AssetImage(url) as ImageProvider
        : CachedNetworkImageProvider(url) as ImageProvider;
    final stream = provider.resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener((info, _) {
      if (!mounted) return;
      final width = info.image.width;
      final height = info.image.height;
      if (width == _actualImageWidth && height == _actualImageHeight) return;
      setState(() {
        _actualImageWidth = width;
        _actualImageHeight = height;
      });
    }, onError: (_, __) {});
    _imageStream = stream;
    _imageListener = listener;
    stream.addListener(listener);
  }

  void _markImageFailed() {
    if (!mounted || _imageFailed) return;
    setState(() => _imageFailed = true);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // 矮屏或大字号下，整屏卡改为半屏的紧凑骨架，优先保证标题、
        // 摘要和操作不被裁切；普通手机仍保留完整的大图版式。
        final useCompact = compact ||
            constraints.maxHeight < 620 ||
            (siftScale > 1.12 && constraints.maxHeight < 720);
        final mode = _imageFailed
            ? ArticleImageMode.none
            : ArticleImageLayout.modeFor(
                item,
                compact: useCompact,
                width: _imageWidth,
                height: _imageHeight,
              );
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox.expand(
            child: useCompact
                ? _buildSide(compact: true, mode: mode)
                : _buildFull(constraints, mode),
          ),
        );
      },
    );
  }

  List<String> get _keywords =>
      item.keywords.where((e) => e.trim().isNotEmpty).toList();

  String get _category {
    final value = item.category.trim();
    return value.isEmpty ? '综合' : value;
  }

  /// 首页优先展示模型改写后的摘要；关闭设置或模型没有产出时回退源站摘要。
  String get _displaySummary {
    final modelSummary = item.summary.trim();
    final rawSummary = item.rawSummary.trim();
    if (AppSettings.instance.showModelSummary) {
      return modelSummary.isNotEmpty ? modelSummary : rawSummary;
    }
    return rawSummary.isNotEmpty ? rawSummary : modelSummary;
  }

  String get _timeLabel {
    final time = item.publishedAt;
    if (time == null) return '';
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 5) return '刚刚';
    if (diff.inHours < 1) return '${diff.inMinutes} 分钟前';
    if (diff.inHours < 24) return '${diff.inHours} 小时前';
    if (diff.inDays < 7) return '${diff.inDays} 天前';
    return '${time.month} 月 ${time.day} 日';
  }

  Widget _metaRow() {
    final time = _timeLabel;
    return Row(
      children: [
        if (explore) ...[
          Text(
            '探索',
            maxLines: 1,
            style: siftText(
              size: 9.5,
              weight: FontWeight.w600,
              spacing: 1.4,
              height: 1.1,
              color: kTertiary,
            ),
          ),
          const _Dot(),
        ],
        Text(
          _category.toUpperCase(),
          maxLines: 1,
          style: siftText(
            size: 9.5,
            weight: FontWeight.w700,
            spacing: 1.6,
            height: 1.1,
            color: kInk,
          ),
        ),
        const _Dot(),
        Flexible(
          child: Text(
            item.sourceName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: siftText(
              size: 10.5,
              spacing: 0.2,
              height: 1.1,
              color: kSecondary,
            ),
          ),
        ),
        if (time.isNotEmpty) ...[
          const _Dot(),
          Text(
            time,
            style: siftText(size: 10.5, height: 1.1, color: kTertiary),
          ),
        ],
      ],
    );
  }

  Widget _reasonLine({int maxLines = 2}) {
    final reason = item.recommendationReason.trim();
    if (reason.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 3,
            height: 3,
            margin: const EdgeInsets.only(top: 6),
            decoration: const BoxDecoration(
              color: kTertiary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              reason,
              maxLines: maxLines,
              overflow: TextOverflow.ellipsis,
              style: siftText(
                size: 11.5,
                height: 1.5,
                color: kTertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardAction({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onTap,
    bool active = false,
  }) {
    if (onTap == null) return const SizedBox.shrink();
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      icon: Icon(icon, size: 17, color: active ? kInk : kTertiary),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 36, height: 36),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _footer() {
    final tags = _keywords.take(3).map((e) => '# $e').join('   ');
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              tags.isEmpty ? '# 新鲜事' : tags,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: siftText(
                size: 10.5,
                height: 1.2,
                spacing: 0.1,
                color: kTertiary,
              ),
            ),
          ),
          if (opinion == 'like')
            const _StateMark('已赞', Icons.thumb_up_outlined),
          if (opinion == 'dislike')
            const _StateMark('少推', Icons.thumb_down_outlined),
          _cardAction(
            icon: saved ? Icons.bookmark : Icons.bookmark_border,
            tooltip: saved ? '已收藏' : '收藏',
            active: saved,
            onTap: onSave,
          ),
          _cardAction(
            icon: readLater ? Icons.schedule : Icons.schedule_outlined,
            tooltip: readLater ? '已在稍后再看' : '稍后再看',
            active: readLater,
            onTap: onLater,
          ),
        ],
      ),
    );
  }

  Widget _title({required double size, required int maxLines}) {
    return Text(
      item.personalizedTitle.isEmpty ? item.title : item.personalizedTitle,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      style: siftText(
        size: size,
        damp: 0.5,
        height: 1.2,
        spacing: -0.6,
        weight: FontWeight.w700,
        color: kInk,
      ),
    );
  }

  Widget _buildFull(BoxConstraints constraints, ArticleImageMode mode) {
    if (mode == ArticleImageMode.none) return _buildTextFull();
    if (mode == ArticleImageMode.side) {
      return _buildSide(compact: false, mode: mode);
    }
    return _buildTopFull(constraints, mode);
  }

  /// 无图整屏：内容在页面可用高度里居中，避免短内容堆在顶部、下面空一大片。
  Widget _buildTextFull() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _metaRow(),
          const SizedBox(height: 8),
          Container(height: 1, color: kHairline),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 18),
                      _title(size: 30, maxLines: 3),
                      const SizedBox(height: 10),
                      Container(width: 26, height: 2, color: kInk),
                      const SizedBox(height: 12),
                      Text(
                        _displaySummary,
                        maxLines: 7,
                        overflow: TextOverflow.ellipsis,
                        style: siftText(
                          size: 15.5,
                          height: 1.7,
                          color: kSecondary,
                        ),
                      ),
                      _reasonLine(maxLines: 1),
                    ],
                  ),
                ),
              ),
            ),
          ),
          _footer(),
        ],
      ),
    );
  }

  /// 正常横图/方图：按图片比例算高度，而不是把剩余空间全给图片。
  Widget _buildTopFull(BoxConstraints constraints, ArticleImageMode mode) {
    final imageHeight = _heroHeight(constraints, mode);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _metaRow(),
          const SizedBox(height: 8),
          Container(height: 1, color: kHairline),
          const SizedBox(height: 12),
          SizedBox(
            key: ValueKey('article-image-${mode.name}'),
            height: imageHeight,
            width: double.infinity,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: _Cover(
                url: item.imageUrl,
                width: double.infinity,
                crop: mode == ArticleImageMode.long,
                onError: _markImageFailed,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _title(
                    size: mode == ArticleImageMode.long ? 27 : 30,
                    maxLines: 3,
                  ),
                  const SizedBox(height: 8),
                  Container(width: 26, height: 2, color: kInk),
                  const SizedBox(height: 10),
                  Text(
                    _displaySummary,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: siftText(
                      size: 15.5,
                      height: 1.7,
                      color: kSecondary,
                    ),
                  ),
                  _reasonLine(),
                ],
              ),
            ),
          ),
          _footer(),
        ],
      ),
    );
  }

  double _heroHeight(BoxConstraints constraints, ArticleImageMode mode) {
    final contentWidth = math.max(0.0, constraints.maxWidth - 48);
    final cardCap =
        constraints.maxHeight * (mode == ArticleImageMode.long ? 0.40 : 0.46);
    final textReserve = math.max(0.0, constraints.maxHeight - 300);
    final cap = math.min(cardCap, textReserve).clamp(120.0, 440.0).toDouble();
    if (mode == ArticleImageMode.long) {
      return math.min(cap, math.max(120.0, constraints.maxHeight * 0.34));
    }
    final aspect = item.imageAspect;
    if (aspect == null || aspect <= 0) return math.min(210.0, cap);
    final natural = contentWidth / aspect;
    final floor = math.min(96.0, cap);
    return natural.clamp(floor, cap).toDouble();
  }

  /// 侧图版：低清图、双条页和矮屏共用，图片只占一小块，正文优先。
  Widget _buildSide({
    required bool compact,
    required ArticleImageMode mode,
  }) {
    final hasImage = mode != ArticleImageMode.none;
    // 双条页的半屏卡有更多垂直空间，正常字号下可以把标题和摘要放大，
    // 避免一页只有两三条短句、下面留出一大片白。大字号仍用紧凑值。
    final roomy = compact && siftScale <= 1.12;
    final titleSize = compact ? (roomy ? 24.0 : 20.0) : 26.0;
    final titleLines = compact ? (roomy ? 3 : 2) : 3;
    final summarySize = compact ? (roomy ? 15.5 : 14.0) : 15.0;
    final summaryLines = compact ? (roomy ? 4 : 3) : 5;
    final thumb = ArticleImageLayout.thumbSize(
      item,
      compact: compact,
      width: _imageWidth,
      height: _imageHeight,
    );
    final body = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(size: titleSize, maxLines: titleLines),
        const SizedBox(height: 6),
        Text(
          _displaySummary,
          maxLines: summaryLines,
          overflow: TextOverflow.ellipsis,
          style: siftText(
            size: summarySize,
            height: 1.6,
            color: kSecondary,
          ),
        ),
        const SizedBox(height: 6),
        _footer(),
      ],
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(24, compact ? 8 : 14, 24, compact ? 8 : 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _metaRow(),
          const SizedBox(height: 6),
          Container(height: 1, color: kHairline),
          const SizedBox(height: 7),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: body),
                if (hasImage) ...[
                  const SizedBox(width: 12),
                  SizedBox(
                    key: const ValueKey('article-image-side'),
                    width: thumb.width,
                    height: thumb.height,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: _Cover(
                        url: item.imageUrl,
                        width: double.infinity,
                        compact: true,
                        onError: _markImageFailed,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 2.5,
      height: 2.5,
      margin: const EdgeInsets.symmetric(horizontal: 7),
      decoration: const BoxDecoration(color: kHairline, shape: BoxShape.circle),
    );
  }
}

class _StateMark extends StatelessWidget {
  const _StateMark(this.label, this.icon);

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: kSecondary),
          const SizedBox(width: 3),
          Text(
            label,
            style: siftText(size: 9.5, height: 1.2, color: kSecondary),
          ),
        ],
      ),
    );
  }
}

/// 配图：本地演示用 asset，线上内容用缓存网络图。
///
/// 普通图用 `contain` 完整显示，背后铺同一张图的模糊放大版；
/// 只有极端长图（crop=true）才只展示上半部分，给首页留出阅读空间。
class _Cover extends StatelessWidget {
  const _Cover({
    required this.url,
    this.width,
    this.compact = false,
    this.crop = false,
    this.onError,
  });

  final String url;
  final double? width;
  final bool compact;
  final bool crop;
  final VoidCallback? onError;

  ImageProvider get _provider => url.startsWith('assets/')
      ? AssetImage(url) as ImageProvider
      : CachedNetworkImageProvider(url) as ImageProvider;

  Widget _placeholder() => Container(
        width: width,
        color: const Color(0xFFF0F0F2),
      );

  void _notifyError() {
    final callback = onError;
    if (callback == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => callback());
  }

  Widget _image(
    ImageProvider provider,
    BoxFit fit, {
    Alignment alignment = Alignment.center,
    bool fill = false,
  }) =>
      Image(
        image: provider,
        width: width,
        height: fill ? double.infinity : null,
        fit: fit,
        alignment: alignment,
        gaplessPlayback: true,
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : _placeholder(),
        errorBuilder: (_, __, ___) {
          _notifyError();
          return _placeholder();
        },
      );

  @override
  Widget build(BuildContext context) {
    final provider = _provider;
    if (compact) {
      return ColoredBox(
        color: const Color(0xFFF0F0F2),
        child: _image(provider, BoxFit.contain, fill: true),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Image(
            image: provider,
            fit: BoxFit.cover,
            color: Colors.black.withValues(alpha: 0.22),
            colorBlendMode: BlendMode.darken,
            errorBuilder: (_, __, ___) {
              _notifyError();
              return const ColoredBox(color: Color(0xFFE8E8EA));
            },
          ),
        ),
        Center(
          child: _image(
            provider,
            crop ? BoxFit.cover : BoxFit.contain,
            alignment: crop ? Alignment.topCenter : Alignment.center,
            fill: true,
          ),
        ),
        if (crop)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 42,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.18),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
