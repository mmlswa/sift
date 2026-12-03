import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/digest_item.dart';
import '../models/model_config.dart';
import '../services/api_client.dart';
import '../widgets/article_card.dart';

/// 唯一主界面：一屏一条或两条，上滑下一屏。
/// 手势：上滑下一条 / 长按反馈 / 左滑收藏 / 右滑稍后再看 / 点击看原文。
///
/// 分屏由后端 `pages` 决定，客户端只按页渲染，不自己拼版面。
class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key, required this.config});

  final ModelConfig config;

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final _api = ApiClient();
  final _controller = PageController();

  List<List<DigestItem>> _pages = const [];
  bool _loading = true;
  bool _refreshing = false;
  bool _offline = false;
  String? _error;
  int _index = 0;
  DateTime _pageEnteredAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    _loadCached();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _applyBatch(FeedBatch batch) {
    _pages = batch.pageItems;
    _offline = batch.cached;
  }

  Future<void> _loadCached() async {
    try {
      final batch = await _api.fetchFeed(limit: 20);
      if (!mounted) return;
      setState(() {
        _applyBatch(batch);
        _loading = false;
      });
      if (_pages.isEmpty) {
        await _refresh(silent: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is ApiException ? e.message : '无法连接服务，请检查网络';
      });
    }
  }

  Future<void> _refresh({bool silent = false}) async {
    if (_refreshing) return;
    setState(() {
      _refreshing = true;
      if (!silent) _error = null;
    });
    try {
      final batch = await _api.refreshFeed(widget.config, limit: 20);
      if (!mounted) return;
      setState(() {
        _applyBatch(batch);
        _index = 0;
        _error = null;
      });
      if (_controller.hasClients) _controller.jumpToPage(0);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : '刷新失败，已保留缓存内容';
      });
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 1400),
          backgroundColor: const Color(0xFF232323),
        ),
      );
  }

  Future<void> _save(DigestItem item) async {
    _toast('已收藏');
    await _api.sendFeedback(item.articleId, 'save');
  }

  Future<void> _readLater(DigestItem item) async {
    _toast('已加入稍后再看');
    await _api.sendFeedback(item.articleId, 'read_later');
  }

  Future<void> _openArticle(DigestItem item) async {
    if (item.canonicalUrl.isEmpty) {
      _toast('这条内容缺少原文链接');
      return;
    }
    _api.sendFeedback(item.articleId, 'open');
    final uri = Uri.tryParse(item.canonicalUrl);
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      _toast('无法打开原文链接');
    }
  }

  Future<void> _showFeedbackSheet(DigestItem item) async {
    final action = await showModalBottomSheet<String>(
      context: context,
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
    await _api.sendFeedback(item.articleId, action, dwellMs: dwell);
    _toast(action == 'like' ? '记住了，会多推这类内容' : '记住了，会少推这类内容');
    if (action == 'dislike') _nextPage();
  }

  void _nextPage() {
    if (_index + 1 >= _pages.length) {
      _toast('这批看完了，正在补充…');
      _refresh(silent: true);
      return;
    }
    _controller.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

    if (_pages.isEmpty) {
      return _EmptyState(
        message: _error ?? '还没有内容。确认模型配置可用后点「生成一批」。',
        busy: _refreshing,
        onRetry: () => _refresh(),
      );
    }

    return Stack(
      children: [
        PageView.builder(
          controller: _controller,
          scrollDirection: Axis.vertical,
          itemCount: _pages.length,
          onPageChanged: (i) {
            setState(() {
              _index = i;
              _pageEnteredAt = DateTime.now();
            });
          },
          itemBuilder: (context, i) => _buildPage(i),
        ),
        if (_refreshing)
          const Positioned(
            top: 8,
            left: 0,
            right: 0,
            child: Center(
              child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            ),
          ),
        if (_offline)
          const Positioned(
            top: 10,
            left: 20,
            child: _OfflineBadge(),
          ),
        if (_error != null)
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
                      style: const TextStyle(color: Colors.white, fontSize: 12.5),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _refresh(),
                    child: const Text('重试', style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// 序号按整批内容的顺序连续排，翻页不重置。
  int _startIndex(int pageIndex) {
    var n = 0;
    for (var i = 0; i < pageIndex; i++) {
      n += _pages[i].length;
    }
    return n;
  }

  /// 一屏可能有 1 条（整屏）或 2 条（两条紧凑内容）。
  Widget _buildPage(int pageIndex) {
    final items = _pages[pageIndex];
    final start = _startIndex(pageIndex);
    if (items.length == 1) {
      final item = items.first;
      return _withGestures(
        item,
        ArticleCard(item: item, compact: item.isCompact, ordinal: start + 1, onTap: () => _openArticle(item)),
      );
    }
    return Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 28),
              child: Divider(height: 1, thickness: 0.6, color: Color(0xFFE7E4DE)),
            ),
          Expanded(
            child: _withGestures(
              items[i],
              ArticleCard(item: items[i], compact: true, ordinal: start + i + 1, onTap: () => _openArticle(items[i])),
            ),
          ),
        ],
      ],
    );
  }

  Widget _withGestures(DigestItem item, Widget child) {
    return GestureDetector(
      onLongPress: () => _showFeedbackSheet(item),
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity < -180) {
          _save(item);
        } else if (velocity > 180) {
          _readLater(item);
        }
      },
      child: child,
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
      child: const Text('离线内容', style: TextStyle(fontSize: 11, color: Color(0xFF6B6B6B))),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message, required this.busy, required this.onRetry});

  final String message;
  final bool busy;
  final VoidCallback onRetry;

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
            Text(message, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: busy ? null : onRetry,
              child: busy
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('生成一批'),
            ),
          ],
        ),
      ),
    );
  }
}
