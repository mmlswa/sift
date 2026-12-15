import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'dart:ui' show ImageFilter;
import 'package:url_launcher/url_launcher.dart';

import '../models/digest_item.dart';
import '../services/article_cache.dart';
import '../services/article_reader.dart';
import '../services/library_store.dart';
import '../theme.dart';
import '../widgets/page_frame.dart';

/// 阅读页：把内置内容完整读出来。
///
/// 排版规则对齐苹果官网：顶部只有返回和栏目名，
/// 标题大、字距紧，正文 17pt / 行高 1.8，段落之间留白而不是缩进。
/// 底部是常驻操作栏，收藏和稍后再看不会随正文滚走。
class ReadingScreen extends StatefulWidget {
  const ReadingScreen({
    super.key,
    required this.item,
    this.onSave,
    this.onLater,
  });

  final DigestItem item;
  final Future<void> Function()? onSave;
  final Future<void> Function()? onLater;

  @override
  State<ReadingScreen> createState() => _ReadingScreenState();
}

class _ReadingScreenState extends State<ReadingScreen> {
  final _scroll = ScrollController();
  double _progress = 0;
  bool _saved = false;
  bool _later = false;
  List<String> _fullBody = const [];
  bool _loadingFull = false;
  bool _fullTried = false;

  /// 当前正文来自离线缓存，用来在标题栏下面标一句「已缓存」。
  bool _fromCache = false;

  DigestItem get item => widget.item;

  int get _readingMinutes {
    // 用屏幕上真正显示的那份正文估时：只按内置摘要算，长文会一直写「约 1 分钟」。
    final length = _visibleBody().join(' ').length;
    return (length / 380).ceil().clamp(1, 30);
  }

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    LibraryStore.instance.load().then((_) {
      if (!mounted) return;
      setState(() {
        _saved = LibraryStore.instance.isSaved(item.articleId);
        _later = LibraryStore.instance.isLater(item.articleId);
      });
    });
    // 有离线副本就先读副本：内置正文只有摘要的文章，联网后也能直接续上。
    _restoreBody();
  }

  /// 先看离线缓存，再看要不要联网补全文。
  ///
  /// 缓存命中就不再请求原文，地铁里、飞机上打开也是完整的；没命中时，
  /// 内置正文够长就直接用它，只有「只有摘要」的内容才值得多抓一次。
  Future<void> _restoreBody() async {
    final cached = await ArticleCache.instance.read(item.articleId);
    if (!mounted) return;
    if (cached != null && cached.isNotEmpty) {
      // 缓存不一定比内置正文长（源站后来补过正文时），只在不吃亏时替换。
      final cachedLength = cached.join().length;
      final builtInLength = _bodyWithoutLead().join().length;
      if (cachedLength >= builtInLength) {
        setState(() {
          _fullBody = cached;
          _fromCache = true;
          _fullTried = true;
        });
      }
      return;
    }
    if (_needsFullText) {
      await _loadFullText();
    }
  }

  bool get _needsFullText =>
      _bodyWithoutLead().join().length < 260 &&
      (item.canonicalUrl.startsWith('http://') ||
          item.canonicalUrl.startsWith('https://'));

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    final next = max <= 0 ? 0.0 : (_scroll.offset / max).clamp(0.0, 1.0);
    if ((next - _progress).abs() < 0.01) return;
    setState(() => _progress = next);
  }

  Future<void> _save() async {
    final callback = widget.onSave;
    if (callback == null) return;
    await callback();
    if (!mounted) return;
    setState(() => _saved = LibraryStore.instance.isSaved(item.articleId));
  }

  Future<void> _addLater() async {
    final callback = widget.onLater;
    if (callback == null) return;
    await callback();
    if (!mounted) return;
    setState(() => _later = LibraryStore.instance.isLater(item.articleId));
  }

  Future<void> _loadFullText() async {
    if (_loadingFull) return;
    setState(() => _loadingFull = true);
    final paragraphs = await ArticleReader.instance.fetch(item.canonicalUrl);
    if (!mounted) return;
    final lead = item.summary;
    final cleaned = paragraphs.where((p) {
      final head = p.length > 24 ? p.substring(0, 24) : p;
      return !(lead.isNotEmpty && lead.contains(head));
    }).toList();
    setState(() {
      _fullBody = cleaned;
      _loadingFull = false;
      _fullTried = true;
    });
    // 抓到的正文顺手落盘，下次打开就不用再看网络脸色。
    if (cleaned.isNotEmpty) {
      await ArticleCache.instance.write(item.articleId, cleaned);
    }
  }

  List<String> _visibleBody() {
    if (_fullBody.isNotEmpty) return _fullBody;
    return _bodyWithoutLead();
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = item.imageUrl.isNotEmpty;
    final body = _visibleBody();
    // 封面跟着可用宽度走：手机上仍是 260，宽屏上封顶 340，
    // 不让一张图占掉大半个平板屏幕。
    final width = MediaQuery.sizeOf(context).width;
    final coverHeight =
        (width.clamp(0.0, kReadingMaxWidth) * 0.62).clamp(220.0, 340.0);

    return Scaffold(
      backgroundColor: kPaper,
      bottomNavigationBar: PageFrame(
          maxWidth: kReadingMaxWidth,
          shrinkWrapHeight: true,
          child: _BottomBar(
            saved: _saved,
            later: _later,
            onSave: widget.onSave == null ? null : _save,
            onLater: widget.onLater == null ? null : _addLater,
            onOriginal: () => _openOriginal(context),
          )),
      body: SafeArea(
        child: PageFrame(
          maxWidth: kReadingMaxWidth,
          child: Column(
            children: [
              _TopBar(
                  title: item.category.isEmpty
                      ? '阅读'
                      : item.category.toUpperCase()),
              // 阅读进度只做一条很轻的线，不抢正文的注意力。
              // 读屏顺序是「标签 → 数值」，所以百分比直接写进标签，
              // 否则 TalkBack 会先念「0%」再念「阅读进度」。
              Semantics(
                container: true,
                label: '阅读进度 ${(_progress * 100).round()}%',
                child: ExcludeSemantics(
                  child: SizedBox(
                    height: 2,
                    child: LinearProgressIndicator(
                      value: _progress,
                      minHeight: 2,
                      backgroundColor: Colors.transparent,
                      color: kInk.withValues(alpha: 0.22),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scroll,
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (hasImage) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          height: coverHeight,
                          width: double.infinity,
                          child: _CoverImage(url: item.imageUrl),
                        ),
                        const SizedBox(height: 26),
                      ] else
                        const SizedBox(height: 26),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              [
                                item.category,
                                item.sourceName,
                                '约 $_readingMinutes 分钟',
                                if (_fromCache) '已缓存全文',
                              ].where((e) => e.isNotEmpty).join(' · '),
                              style: siftText(
                                size: 11,
                                weight: FontWeight.w600,
                                spacing: 1.4,
                                color: kTertiary,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              item.personalizedTitle.isEmpty
                                  ? item.title
                                  : item.personalizedTitle,
                              style: siftText(
                                  size: 32,
                                  damp: 0.5,
                                  weight: FontWeight.w700,
                                  height: 1.18,
                                  spacing: -0.9),
                            ),
                            const SizedBox(height: 20),
                            if (item.summary.isNotEmpty)
                              Text(
                                item.summary,
                                style: siftText(
                                    size: 19,
                                    height: 1.55,
                                    spacing: -0.2,
                                    color: kSecondary),
                              ),
                            const SizedBox(height: 26),
                            Container(height: 1, color: kHairline),
                            const SizedBox(height: 26),
                            if (_loadingFull && body.isEmpty)
                              Row(
                                children: [
                                  const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 1.5, color: kTertiary),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '正在补齐全文…',
                                    style: siftText(size: 15, color: kTertiary),
                                  ),
                                ],
                              )
                            else
                              for (final paragraph in body) ...[
                                Text(
                                  paragraph,
                                  style: siftText(size: 17, height: 1.85),
                                ),
                                const SizedBox(height: 22),
                              ],
                            if (!_loadingFull && body.isEmpty)
                              Text(
                                '这条内容只抓到了摘要，点下面的原文看全文。',
                                style: siftText(
                                    size: 17, height: 1.85, color: kSecondary),
                              ),
                            if (!_loadingFull &&
                                body.isEmpty &&
                                _fullTried &&
                                item.canonicalUrl.isNotEmpty)
                              TextButton(
                                onPressed: _loadFullText,
                                style: TextButton.styleFrom(
                                  foregroundColor: kAccent,
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(0, 40),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: Text('重新抓取全文',
                                    style: siftText(size: 14, color: kAccent)),
                              ),
                            const SizedBox(height: 10),
                            Container(height: 1, color: kHairline),
                            const SizedBox(height: 16),
                            Text(
                              item.sourceName,
                              style: siftText(size: 13, color: kTertiary),
                            ),
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 导语已经展示过摘要，正文里重复的那段不再出现。
  List<String> _bodyWithoutLead() {
    final lead = item.summary;
    return item.body.where((p) {
      final head = p.length > 18 ? p.substring(0, 18) : p;
      return !lead.contains(head);
    }).toList();
  }

  Future<void> _openOriginal(BuildContext context) async {
    final uri = Uri.tryParse(item.canonicalUrl);
    if (uri == null ||
        !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!context.mounted) return;
      final bottom = MediaQuery.paddingOf(context).bottom;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: const Text('打不开原文链接，检查一下网络'),
            behavior: SnackBarBehavior.floating,
            margin: EdgeInsets.fromLTRB(16, 0, 16, 12 + bottom)));
    }
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.saved,
    required this.later,
    this.onSave,
    this.onLater,
    required this.onOriginal,
  });

  final bool saved;
  final bool later;
  final Future<void> Function()? onSave;
  final Future<void> Function()? onLater;
  final VoidCallback onOriginal;

  @override
  Widget build(BuildContext context) {
    final actions = <Widget>[
      if (onSave != null)
        _BarAction(
          icon: saved ? Icons.bookmark : Icons.bookmark_border,
          label: saved ? '已收藏' : '收藏',
          active: saved,
          onTap: () => onSave!(),
        ),
      if (onLater != null)
        _BarAction(
          icon: later ? Icons.schedule : Icons.schedule_outlined,
          label: later ? '已加入' : '稍后再看',
          active: later,
          onTap: () => onLater!(),
        ),
      _BarAction(icon: Icons.open_in_new, label: '原文', onTap: onOriginal),
    ];
    return Container(
      decoration: const BoxDecoration(
        color: kPaper,
        border: Border(top: BorderSide(color: kHairline)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              for (final action in actions) Expanded(child: action),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarAction extends StatelessWidget {
  const _BarAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? kInk : kSecondary;
    // 图标 + 小字按钮在外面看很清楚，读屏需要一句完整的话和「已选中」状态。
    return Semantics(
      button: true,
      selected: active,
      label: label,
      excludeSemantics: true,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: color,
          shape: const RoundedRectangleBorder(),
          minimumSize: const Size(0, 56),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(height: 2),
            Text(label, style: siftText(size: 11, color: color, height: 1.1)),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Row(
        children: [
          Semantics(
            button: true,
            label: '返回',
            excludeSemantics: true,
            child: IconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_ios_new, size: 18, color: kInk),
              splashRadius: 22,
              tooltip: '返回',
            ),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: siftText(
                  size: 12, weight: FontWeight.w600, spacing: 2.4, height: 1.2),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}

class _CoverImage extends StatelessWidget {
  const _CoverImage({required this.url});

  final String url;

  ImageProvider get _provider => url.startsWith('assets/')
      ? AssetImage(url) as ImageProvider
      : CachedNetworkImageProvider(url) as ImageProvider;

  @override
  Widget build(BuildContext context) {
    final provider = _provider;
    return Semantics(
      image: true,
      label: '文章封面',
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 背景只负责填满，不裁掉前景信息图。
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Image(
              image: provider,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              color: Colors.black.withValues(alpha: 0.20),
              colorBlendMode: BlendMode.darken,
              errorBuilder: (_, __, ___) =>
                  const ColoredBox(color: Color(0xFFE8E8EA)),
            ),
          ),
          Center(
            child: Image(
              image: provider,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              errorBuilder: (_, __, ___) =>
                  const ColoredBox(color: Color(0xFFF0F0F2)),
            ),
          ),
        ],
      ),
    );
  }
}
