import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/digest_item.dart';
import '../services/library_store.dart';
import '../theme.dart';
import '../widgets/page_frame.dart';
import 'reading_screen.dart';

/// 收藏与稍后再看。
///
/// 只读本地快照，原文链接失效也能看到标题、摘要和来源。
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _store = LibraryStore.instance;

  @override
  void initState() {
    super.initState();
    _tabs =
        TabController(length: 2, vsync: this, initialIndex: widget.initialTab);
    _store.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _remove(DigestItem item, int tab) async {
    if (tab == 0) {
      await _store.removeSaved(item.articleId);
    } else {
      await _store.removeLater(item.articleId);
    }
    if (mounted) setState(() {});
  }

  Future<void> _open(DigestItem item) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReadingScreen(
          item: item,
          onSave: () async {
            await _store.save(item);
          },
          onLater: () async {
            await _store.later(item);
          },
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kPaper,
      body: SafeArea(
        child: PageFrame(
          maxWidth: kFormMaxWidth,
          child: Column(
            children: [
              SizedBox(
                height: 56,
                child: Row(
                  children: [
                    Semantics(
                      button: true,
                      label: '返回',
                      excludeSemantics: true,
                      child: IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.arrow_back_ios_new,
                            size: 18, color: kInk),
                        splashRadius: 22,
                        tooltip: '返回',
                      ),
                    ),
                    Expanded(
                      child: Text(
                        '阅读库',
                        textAlign: TextAlign.center,
                        style: siftText(
                            size: 15, weight: FontWeight.w600, height: 1.2),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),
              TabBar(
                controller: _tabs,
                labelColor: kInk,
                unselectedLabelColor: kTertiary,
                indicatorColor: kInk,
                indicatorSize: TabBarIndicatorSize.label,
                dividerColor: Colors.transparent,
                labelStyle:
                    siftText(size: 15, weight: FontWeight.w600, height: 1.2),
                unselectedLabelStyle: siftText(size: 15, height: 1.2),
                tabs: [
                  Tab(text: '收藏 ${_store.savedCount}'),
                  Tab(text: '稍后再看 ${_store.laterCount}'),
                ],
              ),
              const SizedBox(height: 6),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    _buildList(_store.savedItems, 0),
                    _buildList(_store.laterItems, 1),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildList(List<DigestItem> items, int tab) {
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              tab == 0 ? Icons.bookmark_border : Icons.schedule,
              size: 34,
              color: kTertiary,
            ),
            const SizedBox(height: 14),
            Text(
              tab == 0 ? '在阅读页点收藏，文章会留在这里' : '在阅读页点稍后再看，文章会留在这里',
              style: siftText(size: 13.5, color: kTertiary, height: 1.6),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 40),
      itemCount: items.length,
      separatorBuilder: (_, __) => Container(height: 1, color: kHairline),
      itemBuilder: (context, i) {
        final item = items[i];
        return InkWell(
          onTap: () => _open(item),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (item.imageUrl.isNotEmpty) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 78,
                      height: 78,
                      child: _Thumb(url: item.imageUrl),
                    ),
                  ),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.personalizedTitle.isEmpty
                            ? item.title
                            : item.personalizedTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: siftText(
                            size: 16,
                            weight: FontWeight.w600,
                            height: 1.45,
                            spacing: -0.2),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        [item.sourceName, item.publishedLabel]
                            .where((e) => e.isNotEmpty)
                            .join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            siftText(size: 11.5, color: kTertiary, height: 1.3),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _remove(item, tab),
                  icon: const Icon(Icons.close, size: 17, color: kTertiary),
                  splashRadius: 18,
                  tooltip: '移除',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    if (url.startsWith('assets/')) {
      return Image.asset(url, fit: BoxFit.cover);
    }
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      placeholder: (_, __) => Container(color: const Color(0xFFF0F0F2)),
      errorBuilder: (_, __, ___) => Container(color: const Color(0xFFF0F0F2)),
    );
  }
}
