import 'dart:ui' show ImageFilter;

import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../app_info.dart';
import '../models/digest_item.dart';
import '../services/article_layout.dart';
import '../services/feed_layout.dart';
import '../services/settings.dart';
import '../theme.dart';

/// 首页的一条内容卡片。
///
/// 0.8 起卡片高度由内容决定，不再撑满整屏。三种版式：
/// - lead：每 6–8 条一张，16:9 封面 + 26 号标题；
/// - standard：默认图文卡，正文 + 96 侧图；
/// - brief：无图/弱图快讯，两条可以并排。
///
/// 首页不再展示关键词 hashtag 和推荐理由；它们留在阅读页，避免把
/// 一张卡片切成四五段。图片规则继续由 ArticleImageLayout 决定。
class ArticleCard extends StatefulWidget {
  const ArticleCard({
    super.key,
    required this.item,
    this.onTap,
    this.onLongPress,
    this.onSave,
    this.onLater,
    this.variant = FeedCardVariant.standard,
    this.saved = false,
    this.readLater = false,
    this.opinion,
    this.explore = false,
  });

  final DigestItem item;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onSave;
  final VoidCallback? onLater;
  final FeedCardVariant variant;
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
  bool get saved => widget.saved;
  bool get readLater => widget.readLater;
  String? get opinion => widget.opinion;
  bool get explore => widget.explore;
  VoidCallback? get onTap => widget.onTap;
  VoidCallback? get onLongPress => widget.onLongPress;
  VoidCallback? get onSave => widget.onSave;
  VoidCallback? get onLater => widget.onLater;

  int get _imageWidth =>
      _actualImageWidth > 0 ? _actualImageWidth : item.imageWidth;

  int get _imageHeight =>
      _actualImageHeight > 0 ? _actualImageHeight : item.imageHeight;

  /// 大图/侧图失败时直接收缩成快讯，避免留下一个大灰块。
  FeedCardVariant get _effectiveVariant =>
      _imageFailed ? FeedCardVariant.brief : widget.variant;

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

  /// RSS 没写图片尺寸时，用真实解码后的宽高补一次；低清图会缩成侧图，
  /// 极端长图会走 ArticleImageLayout.long 的展示规则。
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
        final width =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 350.0;
        final child = switch (_effectiveVariant) {
          FeedCardVariant.lead => _buildLead(width),
          FeedCardVariant.standard => _buildStandard(),
          FeedCardVariant.brief => _buildBrief(),
        };
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          onLongPress: onLongPress,
          child: child,
        );
      },
    );
  }

  String get _category {
    final value = item.category.trim();
    return value.isEmpty ? '综合' : value;
  }

  /// 首页优先展示模型改写后的摘要；关闭设置、模型没有产出或本版本停用 AI 时回退源站摘要。
  String get _displaySummary {
    final modelSummary = item.summary.trim();
    final rawSummary = item.rawSummary.trim();
    if (AppInfo.aiSummaryEnabled &&
        AppSettings.instance.showModelSummary &&
        item.aiSummary) {
      return modelSummary.isNotEmpty ? modelSummary : rawSummary;
    }
    return rawSummary.isNotEmpty ? rawSummary : modelSummary;
  }

  /// 当前展示的是否为模型改写摘要，用于卡片上的“AI 摘要”标识。
  bool get _usingModelSummary =>
      AppInfo.aiSummaryEnabled &&
      item.aiSummary &&
      AppSettings.instance.showModelSummary &&
      item.summary.trim().isNotEmpty;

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
              spacing: 1.2,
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
            spacing: 1.4,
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
              spacing: 0.1,
              height: 1.1,
              color: kSecondary,
            ),
          ),
        ),
        if (time.isNotEmpty) ...[
          const _Dot(),
          Text(
            time,
            maxLines: 1,
            style: siftText(size: 10.5, height: 1.1, color: kTertiary),
          ),
        ],
      ],
    );
  }

  Widget _title({
    required double size,
    required int maxLines,
    double height = 1.25,
  }) {
    // 标题标成「标题」层级，读屏可以用按标题跳转的方式在信息流里移动。
    return Semantics(
      header: true,
      child: Text(
        item.personalizedTitle.isEmpty ? item.title : item.personalizedTitle,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: siftText(
          size: size,
          damp: 0.5,
          height: height,
          spacing: size >= 24 ? -0.8 : -0.45,
          weight: FontWeight.w700,
          color: kInk,
        ),
      ),
    );
  }

  Widget _summary({
    required double size,
    required int maxLines,
    double height = 1.6,
  }) {
    final text = _displaySummary;
    if (text.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_usingModelSummary)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: kInk.withValues(alpha: 0.055),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                'AI 摘要',
                style: siftText(
                  size: 9,
                  height: 1.4,
                  spacing: 0.6,
                  weight: FontWeight.w600,
                  color: kTertiary,
                ),
              ),
            ),
          ),
        Text(
          text,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          style: siftText(size: size, height: height, color: kSecondary),
        ),
      ],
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
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          if (opinion == 'like')
            const _StateMark('已赞', Icons.thumb_up_outlined),
          if (opinion == 'dislike')
            const _StateMark('少推', Icons.thumb_down_outlined),
          const Spacer(),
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

  Widget _buildLead(double width) {
    final aspect = item.imageAspect;
    final natural =
        aspect == null || aspect <= 0 ? width * 9 / 16 : width / aspect;
    final imageHeight = natural.clamp(168.0, 210.0).toDouble();

    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _metaRow(),
          const SizedBox(height: 12),
          SizedBox(
            key: const ValueKey('article-image-lead'),
            width: width,
            height: imageHeight,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: _Cover(
                url: item.imageUrl,
                width: width,
                onError: _markImageFailed,
              ),
            ),
          ),
          const SizedBox(height: 12),
          _title(size: 26, maxLines: 3, height: 1.28),
          const SizedBox(height: 7),
          _summary(size: 14, maxLines: 2, height: 1.6),
          _footer(),
        ],
      ),
    );
  }

  Widget _buildStandard() {
    final showImage = !_imageFailed && item.hasImage;
    final mode = showImage
        ? ArticleImageLayout.modeFor(
            item,
            compact: true,
            width: _imageWidth,
            height: _imageHeight,
          )
        : ArticleImageMode.none;
    final thumb = mode == ArticleImageMode.none
        ? null
        : ArticleImageLayout.thumbSize(
            item,
            compact: true,
            width: _imageWidth,
            height: _imageHeight,
          );

    final copy = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(size: 21, maxLines: 3, height: 1.3),
        const SizedBox(height: 6),
        _summary(size: 13.5, maxLines: 2, height: 1.55),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _metaRow(),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: copy),
              if (thumb != null) ...[
                const SizedBox(width: 14),
                SizedBox(
                  key: const ValueKey('article-image-standard'),
                  width: thumb.width,
                  height: thumb.height,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: _Cover(
                      url: item.imageUrl,
                      width: thumb.width,
                      compact: true,
                      onError: _markImageFailed,
                    ),
                  ),
                ),
              ],
            ],
          ),
          _footer(),
        ],
      ),
    );
  }

  Widget _buildBrief() {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 176),
      child: Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _metaRow(),
            const SizedBox(height: 8),
            _title(size: 16.5, maxLines: 3, height: 1.4),
            const SizedBox(height: 6),
            _summary(size: 13, maxLines: 2, height: 1.55),
            _footer(),
          ],
        ),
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

/// 配图占位：比纸白略深一点的灰，加载中/失败时不会显得整块空白。
const _kLoadingBlock = Color(0xFFF0F0F2);

/// 配图：本地演示用 asset，线上内容用缓存网络图。
///
/// 普通图用 `contain` 完整显示，背后铺同一张图的模糊放大版；
/// 不做裁切，信息图和极端长图也不会丢关键区域。
class _Cover extends StatelessWidget {
  const _Cover({
    required this.url,
    this.width,
    this.compact = false,
    this.onError,
  });

  final String url;
  final double? width;
  final bool compact;
  final VoidCallback? onError;

  ImageProvider get _provider => url.startsWith('assets/')
      ? AssetImage(url) as ImageProvider
      : CachedNetworkImageProvider(url) as ImageProvider;

  Widget _placeholder() => Container(
        width: width,
        // 和纸白背景区分开一点：图片没回来时是「一块待加载的位置」，
        // 而不是一片看起来像排版断掉的白。
        color: _kLoadingBlock,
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
        color: _kLoadingBlock,
        child: _image(provider, BoxFit.contain, fill: true),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        // 铺一层底色：图片解码前 blur 层是透明的，没有底色会露出纯白。
        const ColoredBox(color: _kLoadingBlock),
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Image(
            image: provider,
            fit: BoxFit.cover,
            color: Colors.black.withValues(alpha: 0.22),
            colorBlendMode: BlendMode.darken,
            errorBuilder: (_, __, ___) {
              _notifyError();
              return const SizedBox.shrink();
            },
          ),
        ),
        Center(
          child: _image(
            provider,
            BoxFit.contain,
            alignment: Alignment.center,
            fill: true,
          ),
        ),
      ],
    );
  }
}
