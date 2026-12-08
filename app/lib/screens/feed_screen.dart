import 'dart:async';

import 'package:flutter/material.dart';

import '../models/digest_item.dart';
import '../services/explore.dart';
import '../services/local_feed.dart';
import '../services/library_store.dart';
import '../services/model_feed.dart';
import '../services/profile_store.dart';
import '../services/settings.dart';
import '../theme.dart';
import '../widgets/article_card.dart';
import '../widgets/swipe_card.dart';
import 'reading_screen.dart';
import 'settings_screen.dart';

/// 唯一主界面：顶部两个栏目，一屏一条或两条，上滑下一屏。
///
/// 推荐是画像排序后的内容，探索是同一内容池里换一批；两栏各自向后端取缓存、
/// 各自落盘。快滑到底时后台补一批，不让人停在"没有更多了"。
class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  /// 离线演示：内容全部来自 assets，不连后端、不调模型。
  static const _localMode = bool.fromEnvironment('SIFT_LOCAL');

  final _recController = PageController();
  final _expController = PageController();
  final _feed = ModelFeed();

  final Map<int, List<DigestItem>> _items = {0: const [], 1: const []};
  final Map<int, List<List<DigestItem>>> _pages = {0: const [], 1: const []};
  final Map<int, int> _index = {0: 0, 1: 0};
  final Map<int, bool> _offlineTab = {0: false, 1: false};
  final Map<int, bool> _localTab = {0: false, 1: false};
  final Map<String, String> _opinions = {};
  final Set<int> _loaded = {};
  final Set<int> _busy = {};
  final Set<int> _moreBusy = {};
  final Map<int, DateTime> _moreAfter = {};

  int _tab = 0;
  bool _booting = true;
  bool _backgroundRefreshing = false;
  bool _userMoved = false;
  FeedDoc? _pendingDoc;
  String? _error;
  DateTime _pageEnteredAt = DateTime.now();

  List<List<DigestItem>> get _currentPages => _pages[_tab] ?? const [];

  int get _currentIndex => _index[_tab] ?? 0;

  @override
  void initState() {
    super.initState();
    _tab = AppSettings.instance.startTab;
    _boot();
  }

  @override
  void dispose() {
    _recController.dispose();
    _expController.dispose();
    super.dispose();
  }

  String _mode(int tab) => tab == 0 ? 'recommend' : 'explore';

  Future<void> _boot() async {
    await LibraryStore.instance.load();
    if (_localMode) {
      final batch = await LocalFeed().load();
      if (!mounted) return;
      setState(() {
        _apply(0, batch);
        _apply(1, exploreOf(batch), force: true);
        _loaded.addAll([0, 1]);
        _booting = false;
      });
      return;
    }

    // 先读本地内容库，让用户马上开始读；抓取和模型调用放到后台，
    // 不阻塞首屏。没有缓存时才等第一轮生成。
    final cached = await _feed.readCached();
    if (cached != null && _feed.isQueueReady(cached)) {
      if (!mounted) return;
      setState(() {
        _applyDoc(cached, reset: true);
        _booting = false;
      });
      // 缓存先上屏；刷新放到阅读的同时进行。刚生成不久的缓存不重复消耗额度。
      final age = DateTime.now().difference(cached.generatedAt);
      if (age > const Duration(minutes: 5)) {
        unawaited(_refreshInBackground());
      }
      return;
    }

    await _ensure(0, initial: true);
    if (!mounted) return;
    setState(() => _booting = false);
    if (_tab == 1) await _ensure(1);
  }

  /// 把一份 FeedDoc 同时铺到推荐和探索两栏；没有内容的栏目留给 _ensure。
  void _applyDoc(FeedDoc doc, {required bool reset}) {
    for (final tab in const [0, 1]) {
      final items = doc.forMode(_mode(tab));
      _localTab[tab] = !doc.modelUsed;
      if (items.isEmpty) {
        _loaded.remove(tab);
        continue;
      }
      _apply(
        tab,
        FeedBatch(items: items, pages: const []),
        reset: reset,
      );
      _loaded.add(tab);
    }
  }

  /// 本地快速版上屏：先让用户有内容可读，模型精排完成后再就地替换。
  void _showLocalDoc(FeedDoc doc) {
    if (!mounted) return;
    if (_userMoved && _currentPages.isNotEmpty) {
      // 用户已经翻页或进入阅读，不把版面重置回第一页；等用户主动打开。
      setState(() => _pendingDoc = doc);
      return;
    }
    setState(() {
      _applyDoc(doc, reset: true);
      _booting = false;
      _userMoved = false;
      _pendingDoc = null;
      if (doc.recommend.isNotEmpty || doc.explore.isNotEmpty) {
        _error = null;
      }
    });
  }

  /// 启动后阅读时静默刷新。用户已经翻页时不抢当前阅读位置，
  /// 只挂一个“有新内容”提示，等用户主动切换。
  Future<void> _refreshInBackground() async {
    if (_localMode || _backgroundRefreshing) return;
    _backgroundRefreshing = true;
    if (mounted) setState(() {});
    try {
      final doc = await _feed.load(force: true);
      if (!mounted) return;
      if (_userMoved) {
        setState(() => _pendingDoc = doc);
      } else {
        setState(() {
          _applyDoc(doc, reset: false);
          _pendingDoc = null;
        });
      }
    } catch (_) {
      // 后台刷新失败保留当前缓存，不打断阅读。
    } finally {
      _backgroundRefreshing = false;
      if (mounted) setState(() {});
    }
  }

  void _applyPending() {
    final doc = _pendingDoc;
    if (doc == null) return;
    setState(() {
      _applyDoc(doc, reset: true);
      _pendingDoc = null;
    });
    _toast('已更新内容');
  }

  /// 首次进入某一栏：读本地内容库；没有就现场生成一份。
  Future<void> _ensure(int tab, {bool initial = false}) async {
    if (_localMode || _loaded.contains(tab) || _busy.contains(tab)) return;
    _busy.add(tab);
    if (mounted) setState(() {});
    try {
      final doc = await _feed.load(onLocalReady: _showLocalDoc);
      if (!mounted) return;
      final items = doc.forMode(_mode(tab));
      setState(() {
        _applyDoc(doc, reset: false);
        if (items.isNotEmpty && _error != null) _error = null;
      });
      if (items.isEmpty) {
        await _refresh(tab, silent: initial);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loaded.add(tab);
        _error = e is FormatException ? e.message : '内容生成失败，检查模型 API';
      });
    } finally {
      _busy.remove(tab);
      if (mounted) setState(() {});
    }
  }

  /// 重新生成一份本地内容库：后台检索 + 模型挑选，界面只等结果。
  Future<void> _refresh(int tab, {bool silent = false}) async {
    if (_localMode) {
      _toast('演示内容是内置的');
      return;
    }
    if (_busy.contains(tab) ||
        _moreBusy.contains(tab) ||
        _backgroundRefreshing) {
      return;
    }
    _busy.add(tab);
    if (mounted) setState(() {});
    try {
      final doc = await _feed.refresh(onLocalReady: (local) {
        if (!mounted) return;
        _showLocalDoc(local);
        if (!silent) _toast('已先显示本地筛选，AI 精排中…');
      });
      if (!mounted) return;
      if (_userMoved) {
        setState(() => _pendingDoc = doc);
      } else {
        setState(() {
          _applyDoc(doc, reset: false);
          _pendingDoc = null;
          if (doc.recommend.isNotEmpty || doc.explore.isNotEmpty) {
            _error = null;
          }
        });
      }
      if (!silent) {
        _toast('已更新 ${doc.forMode(_mode(tab)).length} 条内容');
      }
    } catch (e) {
      if (!mounted) return;
      final message = e is FormatException ? e.message : '更新失败，已保留现有内容';
      if (!silent) _toast(message);
      if (_currentPages.isEmpty) setState(() => _error = message);
    } finally {
      _busy.remove(tab);
      if (mounted) setState(() {});
    }
  }

  /// 合并进当前栏；append=false 时整批替换。reset=false 用于后台刷新，
  /// 保留当前阅读页，不把用户从正在读的位置踢回第一页。
  void _apply(int tab, FeedBatch batch,
      {bool append = false, bool force = false, bool reset = true}) {
    final merged = <String, DigestItem>{};
    if (append && !force) {
      for (final item in _items[tab] ?? const <DigestItem>[]) {
        merged[item.articleId] = item;
      }
    }
    for (final item in batch.items) {
      merged.putIfAbsent(item.articleId, () => item);
    }
    final items = merged.values.toList();
    _items[tab] = items;
    _pages[tab] = FeedBatch(items: items, pages: paginate(items)).pageItems;
    _offlineTab[tab] = batch.cached;
    if (!append && reset) {
      _index[tab] = 0;
      final controller = tab == 0 ? _recController : _expController;
      if (controller.hasClients) controller.jumpToPage(0);
    } else if (!append) {
      final pages = _pages[tab] ?? const <List<DigestItem>>[];
      final current = _index[tab] ?? 0;
      if (pages.isNotEmpty && current >= pages.length) {
        _index[tab] = pages.length - 1;
      }
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text,
              style: siftText(size: 13, color: Colors.white, height: 1.4)),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 1500),
          backgroundColor: const Color(0xFF232323),
        ),
      );
  }

  Future<void> _feedback(DigestItem item, String action, {int? dwellMs}) async {
    await ProfileStore.instance.record(item, action, dwellMs: dwellMs);
  }

  Future<void> _save(DigestItem item) async {
    final added = await LibraryStore.instance.save(item);
    if (added) await _feedback(item, 'save');
    if (mounted) setState(() {});
    _toast(added ? '已收藏，会多推这类内容' : '已经在收藏里了');
  }

  Future<void> _readLater(DigestItem item) async {
    final added = await LibraryStore.instance.later(item);
    if (added) await _feedback(item, 'read_later');
    if (mounted) setState(() {});
    _toast(added ? '已加入稍后再看' : '已经在稍后再看里了');
  }

  Future<void> _showFeedbackSheet(DigestItem item) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kPaper,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFDDDDDD),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.thumb_up_outlined),
              title: const Text('还不错'),
              onTap: () => Navigator.pop(context, 'like'),
            ),
            ListTile(
              leading: const Icon(Icons.thumb_down_outlined),
              title: const Text('不喜欢'),
              onTap: () => Navigator.pop(context, 'dislike'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (action == null) return;

    final dwell = DateTime.now().difference(_pageEnteredAt).inMilliseconds;
    _feedback(item, action, dwellMs: dwell);
    if (mounted) {
      setState(() => _opinions[item.articleId] = action);
    }
    _toast(action == 'like' ? '记住了，会多推这类内容' : '记住了，会少推这类内容');
    if (action == 'dislike') _nextPage();
  }

  /// 点卡片进入阅读页；原文链接放在阅读页底部，不再直接跳出应用。
  Future<void> _open(DigestItem item) async {
    _userMoved = true;
    await _feedback(item, 'open');
    if (!mounted) return;
    final started = DateTime.now();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReadingScreen(
          item: item,
          onSave: () => _save(item),
          onLater: () => _readLater(item),
        ),
      ),
    );
    if (!mounted) return;
    final dwell = DateTime.now().difference(started).inMilliseconds;
    if (dwell > 3000) {
      await _feedback(item, 'read', dwellMs: dwell);
    }
  }

  PageController get _controller => _tab == 0 ? _recController : _expController;

  void _nextPage() {
    if (_currentIndex + 1 >= _currentPages.length) {
      if (_localMode) {
        _toast('这批就是全部演示内容，回到第一条');
        _controller.jumpToPage(0);
        return;
      }
      _maybePrefetch(_tab, force: true);
      _toast(_moreBusy.contains(_tab) ? '正在补充后面的内容…' : '后面还有，正在补充');
      return;
    }
    _controller.nextPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic);
  }

  void _switchTab(int index) {
    if (_tab == index) return;
    setState(() {
      _tab = index;
      _userMoved = true;
      _pageEnteredAt = DateTime.now();
    });
    _ensure(index);
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }

  /// 内容一次生成一批，但队列接近末尾时自动续抓一小批，追加到当前栏尾部。
  /// 这样用户从首屏开始可以连续下滑，不需要停下来点右上角刷新。
  void _maybePrefetch(int tab, {bool force = false}) {
    if (_localMode ||
        _busy.contains(tab) ||
        _moreBusy.contains(tab) ||
        _backgroundRefreshing) {
      return;
    }
    final pages = _pages[tab] ?? const <List<DigestItem>>[];
    if (pages.isEmpty) return;
    final remaining = pages.length - ((_index[tab] ?? 0) + 1);
    if (!force && remaining > 8) return;
    final after = _moreAfter[tab];
    if (after != null && DateTime.now().isBefore(after)) return;
    unawaited(_loadMore(tab));
  }

  Future<void> _loadMore(int tab) async {
    if (_localMode ||
        _moreBusy.contains(tab) ||
        _busy.contains(tab) ||
        _backgroundRefreshing) {
      return;
    }
    _moreBusy.add(tab);
    if (mounted) setState(() {});
    try {
      final doc = await _feed.loadMore();
      if (!mounted) return;
      final incoming = doc.forMode(_mode(tab));
      final existing = {
        for (final item in _items[tab] ?? const <DigestItem>[]) item.articleId,
      };
      final fresh =
          incoming.where((item) => !existing.contains(item.articleId)).toList();
      if (fresh.isEmpty) {
        // 连续两轮都撞到已有内容时先停一会儿，避免每翻一页都打模型。
        _moreAfter[tab] = DateTime.now().add(const Duration(seconds: 20));
        return;
      }
      setState(() {
        _localTab[tab] = !doc.modelUsed;
        _apply(
          tab,
          FeedBatch(items: fresh, pages: const [], cached: false),
          append: true,
        );
      });
    } catch (_) {
      _moreAfter[tab] = DateTime.now().add(const Duration(seconds: 20));
    } finally {
      _moreBusy.remove(tab);
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(body: SafeArea(child: _buildBody()));
  }

  Widget _buildBody() {
    if (_booting) {
      return Column(
        children: [
          _Header(
              tab: _tab,
              onTab: _switchTab,
              onSettings: _openSettings,
              onRefresh: null,
              busy: false),
          const Expanded(child: _LoadingFeed()),
        ],
      );
    }

    if (_currentPages.isEmpty) {
      return Column(
        children: [
          _Header(
              tab: _tab,
              onTab: _switchTab,
              onSettings: _openSettings,
              onRefresh: () => _refresh(_tab),
              busy: _busy.contains(_tab) ||
                  _moreBusy.contains(_tab) ||
                  _backgroundRefreshing),
          Expanded(
            child: _EmptyState(
              message: _error ?? '这一栏还没有内容。重新加载一批，或先检查模型设置。',
              busy: _busy.contains(_tab) ||
                  _moreBusy.contains(_tab) ||
                  _backgroundRefreshing,
              onRetry: () => _refresh(_tab),
              onSettings: _openSettings,
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        _Header(
          tab: _tab,
          onTab: _switchTab,
          onSettings: _openSettings,
          onRefresh: () => _refresh(_tab),
          busy: _busy.contains(_tab) ||
              _moreBusy.contains(_tab) ||
              _backgroundRefreshing,
        ),
        Expanded(
          child: IndexedStack(
            index: _tab,
            sizing: StackFit.expand,
            children: [
              _buildFeed(0, _recController),
              _buildFeed(1, _expController),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFeed(int tab, PageController controller) {
    final pages = _pages[tab] ?? const <List<DigestItem>>[];
    if (pages.isEmpty) {
      return Center(
        child: _busy.contains(tab) || _moreBusy.contains(tab)
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2))
            : Text('这一栏暂时没有内容', style: siftText(size: 14, color: kTertiary)),
      );
    }
    final status = _offlineTab[tab] == true
        ? const _OfflineBadge()
        : _localTab[tab] == true
            ? _LocalBadge(
                preview: _busy.contains(tab) ||
                    _moreBusy.contains(tab) ||
                    _backgroundRefreshing,
              )
            : null;
    return Stack(
      fit: StackFit.expand,
      children: [
        Padding(
          padding: EdgeInsets.only(top: status == null ? 0 : 24),
          child: PageView.builder(
            controller: controller,
            scrollDirection: Axis.vertical,
            itemCount: pages.length,
            onPageChanged: (i) {
              final previous = _pages[tab]![_index[tab] ?? 0];
              final dwell =
                  DateTime.now().difference(_pageEnteredAt).inMilliseconds;
              if (i != (_index[tab] ?? 0)) _userMoved = true;
              // 连续快滑是很强的"不感兴趣"信号，但只在很快时才记。
              if (dwell < 1200 && previous.isNotEmpty) {
                _feedback(previous.first, 'skip_fast', dwellMs: dwell);
              }
              setState(() {
                _index[tab] = i;
                _pageEnteredAt = DateTime.now();
              });
              _maybePrefetch(tab);
            },
            itemBuilder: (context, i) => _buildPage(tab, i),
          ),
        ),
        if (_pendingDoc != null)
          Positioned(
            top: 8,
            right: 16,
            child: _UpdatePill(onTap: _applyPending),
          ),
        if (status != null) Positioned(top: 4, left: 20, child: status),
        if (_error != null && tab == _tab)
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF232323),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _error!,
                      style: siftText(
                          size: 12.5, color: Colors.white, height: 1.4),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _refresh(tab),
                    child:
                        const Text('重试', style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// 一屏可能有 1 条（整屏）或 2 条（两条紧凑内容）。
  /// 整屏包一层跟手滑动；双条页按整页滑，动作作用于这一屏的第一条。
  Widget _buildPage(int tab, int pageIndex) {
    final pages = _pages[tab] ?? const <List<DigestItem>>[];
    final items = pages[pageIndex];
    final primary = items.first;

    final Widget content = items.length == 1
        ? ArticleCard(
            item: primary,
            compact: false,
            explore: tab == 1,
            saved: LibraryStore.instance.isSaved(primary.articleId),
            readLater: LibraryStore.instance.isLater(primary.articleId),
            opinion: _opinions[primary.articleId],
            onTap: () => _open(primary),
            onSave: () => _save(primary),
            onLater: () => _readLater(primary),
          )
        : Column(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: ArticleCard(
                    item: items[i],
                    compact: true,
                    explore: tab == 1,
                    saved: LibraryStore.instance.isSaved(items[i].articleId),
                    readLater:
                        LibraryStore.instance.isLater(items[i].articleId),
                    opinion: _opinions[items[i].articleId],
                    onTap: () => _open(items[i]),
                    onSave: () => _save(items[i]),
                    onLater: () => _readLater(items[i]),
                  ),
                ),
            ],
          );

    return SwipeablePage(
      key: ValueKey('$tab-$pageIndex-${primary.articleId}'),
      onSave: () => _save(primary),
      onLater: () => _readLater(primary),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: () => _showFeedbackSheet(primary),
        child: content,
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.tab,
    required this.onTab,
    required this.onSettings,
    required this.onRefresh,
    required this.busy,
  });

  final int tab;
  final ValueChanged<int> onTab;
  final VoidCallback onSettings;
  final VoidCallback? onRefresh;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 2, 10, 4),
      child: Row(
        children: [
          Text(
            'Sift',
            style: siftText(
                size: 22, weight: FontWeight.w800, spacing: -0.8, height: 1.15),
          ),
          const SizedBox(width: 24),
          _TabLabel(text: '推荐', active: tab == 0, onTap: () => onTab(0)),
          const SizedBox(width: 20),
          _TabLabel(text: '探索', active: tab == 1, onTap: () => onTab(1)),
          const Spacer(),
          IconButton(
            onPressed: busy ? null : onRefresh,
            icon: busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh, size: 20, color: kSecondary),
            splashRadius: 20,
            tooltip: '补充内容',
          ),
          IconButton(
            onPressed: onSettings,
            icon: const Icon(Icons.tune, size: 19, color: kSecondary),
            splashRadius: 20,
            tooltip: '设置',
          ),
        ],
      ),
    );
  }
}

class _TabLabel extends StatelessWidget {
  const _TabLabel(
      {required this.text, required this.active, required this.onTap});

  final String text;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.only(bottom: 7),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? kInk : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          text,
          style: siftText(
            size: 16.5,
            weight: active ? FontWeight.w700 : FontWeight.w400,
            spacing: -0.2,
            color: active ? kInk : kTertiary,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}

class _OfflineBadge extends StatelessWidget {
  const _OfflineBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F1EE),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text('离线内容',
          style: siftText(size: 11, color: kSecondary, height: 1.2)),
    );
  }
}

class _LocalBadge extends StatelessWidget {
  const _LocalBadge({this.preview = false});

  final bool preview;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F1EE),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(preview ? '本地先读' : '本地筛选',
          style: siftText(size: 11, color: kSecondary, height: 1.2)),
    );
  }
}

class _UpdatePill extends StatelessWidget {
  const _UpdatePill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: kInk,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.auto_awesome, size: 12, color: Colors.white),
              const SizedBox(width: 5),
              Text('有新内容',
                  style: siftText(size: 11, color: Colors.white, height: 1.2)),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadingFeed extends StatelessWidget {
  const _LoadingFeed();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
      children: [
        Text(
          '正在取内容',
          style: siftText(
              size: 24, weight: FontWeight.w700, spacing: -0.4, height: 1.2),
        ),
        const SizedBox(height: 6),
        Text(
          '先读本地内容，后台继续刷新',
          style: siftText(size: 13, color: kTertiary, height: 1.4),
        ),
        const SizedBox(height: 20),
        const _SkeletonCard(height: 250, wide: true),
        const SizedBox(height: 14),
        const _SkeletonCard(height: 148),
        const SizedBox(height: 14),
        const _SkeletonCard(height: 148),
      ],
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard({required this.height, this.wide = false});

  final double height;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kHairline.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 92,
            height: 8,
            decoration: BoxDecoration(
              color: const Color(0xFFEAEAEC),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          if (wide) ...[
            const SizedBox(height: 12),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F0F2),
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            height: 20,
            decoration: BoxDecoration(
              color: const Color(0xFFEAEAEC),
              borderRadius: BorderRadius.circular(5),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: wide ? 230 : 190,
            height: 12,
            decoration: BoxDecoration(
              color: const Color(0xFFF0F0F2),
              borderRadius: BorderRadius.circular(5),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.message,
    required this.busy,
    required this.onRetry,
    required this.onSettings,
  });

  final String message;
  final bool busy;
  final VoidCallback onRetry;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Sift', style: theme.textTheme.displaySmall),
            const SizedBox(height: 16),
            Text(message,
                textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: busy ? null : onRetry,
              child: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('重新加载'),
            ),
            const SizedBox(height: 6),
            TextButton(onPressed: onSettings, child: const Text('检查设置')),
          ],
        ),
      ),
    );
  }
}
