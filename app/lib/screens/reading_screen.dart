import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'dart:ui' show ImageFilter;
import 'package:url_launcher/url_launcher.dart';

import '../models/digest_item.dart';
import '../services/article_reader.dart';
import '../services/library_store.dart';
import '../theme.dart';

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

  DigestItem get item => widget.item;

  int get _readingMinutes {
    final length = item.body.join(' ').length;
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
    if (_needsFullText) _loadFullText();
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
  }

  List<String> _visibleBody() {
    if (_fullBody.isNotEmpty) return _fullBody;
    return _bodyWithoutLead();
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = item.imageUrl.isNotEmpty;
    final body = _visibleBody();

    return Scaffold(
      backgroundColor: kPaper,
      bottomNavigationBar: _BottomBar(
        saved: _saved,
        later: _later,
        onSave: widget.onSave == null ? null : _save,
        onLater: widget.onLater == null ? null : _addLater,
        onOriginal: () => _openOriginal(context),
      ),
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(
                title:
                    item.category.isEmpty ? '阅读' : item.category.toUpperCase()),
            // 阅读进度只做一条很轻的线，不抢正文的注意力。
            SizedBox(
              height: 2,
              child: LinearProgressIndicator(
                value: _progress,
                minHeight: 2,
                backgroundColor: Colors.transparent,
                color: kInk.withValues(alpha: 0.22),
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
                        height: 260,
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
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('打不开原文链接，检查一下网络'),
            behavior: SnackBarBehavior.floating));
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
    return TextButton(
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
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_ios_new, size: 18, color: kInk),
            splashRadius: 22,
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
    return Stack(
      fit: StackFit.expand,
      children: [
        // 背景只负责填满，不裁掉前景信息图。
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Image(
            image: provider,
            fit: BoxFit.cover,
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
            errorBuilder: (_, __, ___) =>
                const ColoredBox(color: Color(0xFFF0F0F2)),
          ),
        ),
      ],
    );
  }
}
