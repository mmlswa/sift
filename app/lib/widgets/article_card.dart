import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/digest_item.dart';
import '../theme.dart';

/// 一条内容卡片。
///
/// 版式借了杂志内页的骨架：顶部一条很细的来源/时间，正文先标题后摘要，
/// 推荐理由单独一行，底部才是关键词和操作。无图内容不再放巨型关键词
/// 水印，也不重复关键词，而是把正文整块居中，留白只做呼吸，不抢内容。
///
/// 图片按原始横纵比适配：全屏卡用 `contain` 完整显示，背后铺同一张图的
/// 模糊放大版填满剩余区域；缩略图也尽量不裁掉信息图。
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

  DigestItem get item => widget.item;
  bool get compact => widget.compact;
  bool get saved => widget.saved;
  bool get readLater => widget.readLater;
  String? get opinion => widget.opinion;
  bool get explore => widget.explore;
  VoidCallback? get onTap => widget.onTap;
  VoidCallback? get onSave => widget.onSave;
  VoidCallback? get onLater => widget.onLater;

  @override
  void didUpdateWidget(covariant ArticleCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.imageUrl != widget.item.imageUrl) {
      _imageFailed = false;
    }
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
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox.expand(
            child: useCompact ? _buildCompact() : _buildFull(),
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

  Widget _buildFull() {
    final hasImage = item.imageUrl.isNotEmpty && !_imageFailed;
    final title = Text(
      item.personalizedTitle.isEmpty ? item.title : item.personalizedTitle,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      style: siftText(
        size: 30,
        damp: 0.5,
        height: 1.2,
        spacing: -0.8,
        weight: FontWeight.w700,
        color: kInk,
      ),
    );
    final rule = Container(width: 26, height: 2, color: kInk);

    if (hasImage) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _metaRow(),
            const SizedBox(height: 8),
            Container(height: 1, color: kHairline),
            const SizedBox(height: 12),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: _Cover(
                  url: item.imageUrl,
                  width: double.infinity,
                  onError: _markImageFailed,
                ),
              ),
            ),
            const SizedBox(height: 14),
            title,
            const SizedBox(height: 8),
            rule,
            const SizedBox(height: 10),
            Text(
              item.summary,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: siftText(size: 15.5, height: 1.7, color: kSecondary),
            ),
            _reasonLine(),
            _footer(),
          ],
        ),
      );
    }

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
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 18),
                      title,
                      const SizedBox(height: 10),
                      rule,
                      const SizedBox(height: 12),
                      Text(
                        item.summary,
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

  Widget _buildCompact() {
    final hasImage = item.imageUrl.isNotEmpty && !_imageFailed;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.personalizedTitle.isEmpty ? item.title : item.personalizedTitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: siftText(
            size: 20,
            damp: 0.5,
            height: 1.28,
            spacing: -0.3,
            weight: FontWeight.w700,
            color: kInk,
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Text(
            item.summary,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: siftText(size: 14, height: 1.6, color: kSecondary),
          ),
        ),
        _footer(),
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _metaRow(),
          const SizedBox(height: 6),
          Container(height: 1, color: kHairline),
          const SizedBox(height: 7),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: body),
                if (hasImage) ...[
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 84,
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
/// 全屏卡不裁切任何图片：前景用 `BoxFit.contain` 完整显示，
/// 背后铺同一张图的模糊放大版填满剩余区域。这样竖图、横图、信息图
/// 都能读到完整画面，也不会在两侧或上下留下生硬的白块。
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
        color: const Color(0xFFF0F0F2),
      );

  void _notifyError() {
    final callback = onError;
    if (callback == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => callback());
  }

  Widget _image(ImageProvider provider, BoxFit fit) => Image(
        image: provider,
        width: width,
        fit: fit,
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
        child: _image(provider, BoxFit.contain),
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
        Center(child: _image(provider, BoxFit.contain)),
      ],
    );
  }
}
