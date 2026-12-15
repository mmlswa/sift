import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_info.dart';
import '../models/model_config.dart';
import '../services/article_cache.dart';
import '../services/feed_cache.dart';
import '../services/key_store.dart';
import '../services/keyword_library.dart';
import '../services/library_store.dart';
import '../services/model_feed.dart';
import '../services/profile_store.dart';
import '../services/settings.dart';
import '../services/sources.dart';
import '../theme.dart';
import '../widgets/page_frame.dart';
import 'library_screen.dart';

/// 设置：服务状态、模型、字号、默认栏目、关键词画像、缓存。
///
/// 内容服务固定在云端，界面只允许配置模型 API。
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _feed = ModelFeed();

  FeedDoc? _doc;
  List<KeywordWeight> _keywords = const [];
  List<ProfileTerm> _profile = const [];
  int _libraryCount = 0;
  int _sourceCount = 0;
  int _categoryCount = 0;
  int _savedCount = 0;
  int _laterCount = 0;
  int _offlineCount = 0;
  String _offlineSize = '0 KB';
  bool _loading = true;
  String? _error;

  String _modelBase = ModelConfig.defaultBaseUrl;
  String _modelName = ModelConfig.defaultModel;
  bool _hasModelKey = false;

  @override
  void initState() {
    super.initState();
    _load();
    _loadModel();
  }

  Future<void> _loadModel() async {
    final saved = await KeyStore.instance.load();
    if (!mounted) return;
    setState(() {
      _modelBase = saved?.baseUrl ?? ModelConfig.defaultBaseUrl;
      _modelName = saved?.model ?? ModelConfig.defaultModel;
      _hasModelKey = saved != null && saved.apiKey.isNotEmpty;
    });
  }

  Future<void> _openUrl(String raw) async {
    final uri = Uri.tryParse(raw);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('链接打不开，请稍后再试')),
      );
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final doc = await _feed.readCached();
      final sources = await SourceStore().load();
      await KeywordLibrary.instance.load();
      await ProfileStore.instance.load();
      await LibraryStore.instance.load();
      await ArticleCache.instance.load();
      if (!mounted) return;
      setState(() {
        _doc = doc;
        _keywords = doc?.keywords ?? const [];
        _profile = ProfileStore.instance.topTerms(12);
        _libraryCount = KeywordLibrary.instance.size;
        _sourceCount = sources.sources.length;
        _categoryCount = sources.sources.map((e) => e.category).toSet().length;
        _savedCount = LibraryStore.instance.savedCount;
        _laterCount = LibraryStore.instance.laterCount;
        _offlineCount = ArticleCache.instance.count;
        _offlineSize = ArticleCache.instance.sizeLabel;
        _loading = false;
        _error = doc == null ? '还没有生成内容库，回到信息流刷新一次。' : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is FormatException ? e.message : '内容库还没有生成';
        _loading = false;
      });
    }
  }

  Future<void> _editModel() async {
    final saved = await KeyStore.instance.load();
    if (!mounted) return;
    final keyCtrl = TextEditingController(text: saved?.apiKey ?? '');
    final baseCtrl = TextEditingController(
        text: saved?.baseUrl ?? ModelConfig.defaultBaseUrl);
    final modelCtrl =
        TextEditingController(text: saved?.model ?? ModelConfig.defaultModel);
    var obscure = true;

    final savedOk = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: kPaper,
          title: const Text('模型 API'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: baseCtrl,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: '模型 API 地址',
                    hintText: 'https://api.deepseek.com',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: modelCtrl,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: '模型名称',
                    hintText: 'deepseek-flash',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: keyCtrl,
                  obscureText: obscure,
                  decoration: InputDecoration(
                    labelText: '模型 Key',
                    hintText: 'sk-...',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(
                          obscure ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setDialogState(() => obscure = !obscure),
                      tooltip: obscure ? '显示密钥' : '隐藏密钥',
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '只填网络上的模型接口，不填隧道或端口。Key 只保存在本机安全存储里，不上传。',
                  style: siftText(size: 12, color: kTertiary, height: 1.6),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('取消')),
            TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('保存')),
          ],
        ),
      ),
    );

    if (savedOk == true) {
      final key = keyCtrl.text.trim();
      if (key.isEmpty) {
        await KeyStore.instance.clear();
      } else {
        await KeyStore.instance.save(
          ModelConfig(
            baseUrl: baseCtrl.text.trim().isEmpty
                ? ModelConfig.defaultBaseUrl
                : baseCtrl.text.trim(),
            apiKey: key,
            model: modelCtrl.text.trim().isEmpty
                ? ModelConfig.defaultModel
                : modelCtrl.text.trim(),
          ),
        );
      }
      await _loadModel();
    }
    keyCtrl.dispose();
    baseCtrl.dispose();
    modelCtrl.dispose();
  }

  Future<void> _clearCache() async {
    await FeedCache.clearAll();
    await _feed.clear();
    if (!mounted) return;
    setState(() {
      _doc = null;
      _keywords = const [];
      _error = '内容库已清空，回到信息流刷新一次。';
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content:
              Text('已清空本地内容缓存', style: siftText(size: 13, color: Colors.white)),
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(
              16, 0, 16, 12 + MediaQuery.paddingOf(context).bottom),
          backgroundColor: const Color(0xFF232323),
        ),
      );
  }

  /// 清掉离线正文，只影响「不联网也能读」的那份副本，收藏条目还在。
  Future<void> _clearOffline() async {
    await ArticleCache.instance.clear();
    if (!mounted) return;
    setState(() {
      _offlineCount = ArticleCache.instance.count;
      _offlineSize = ArticleCache.instance.sizeLabel;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content:
              Text('已清理离线全文', style: siftText(size: 13, color: Colors.white)),
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(
              16, 0, 16, 12 + MediaQuery.paddingOf(context).bottom),
          backgroundColor: const Color(0xFF232323),
        ),
      );
  }

  Future<void> _clearProfile() async {
    await ProfileStore.instance.clear();
    if (!mounted) return;
    setState(() => _profile = const []);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content:
              Text('关键词画像已重置', style: siftText(size: 13, color: Colors.white)),
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(
              16, 0, 16, 12 + MediaQuery.paddingOf(context).bottom),
          backgroundColor: const Color(0xFF232323),
        ),
      );
  }

  void _openLibrary(int tab) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => LibraryScreen(initialTab: tab)))
        .then((_) {
      if (mounted) _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    return Scaffold(
      backgroundColor: kPaper,
      body: SafeArea(
        child: PageFrame(
          maxWidth: kFormMaxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _TopBar(onRefresh: _loading ? null : _load),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 48),
                  children: [
                    const _Label('内容库'),
                    const SizedBox(height: 12),
                    _ContentCard(
                      doc: _doc,
                      sourceCount: _sourceCount,
                      categoryCount: _categoryCount,
                      loading: _loading,
                      error: _error,
                      onRetry: _load,
                    ),
                    const SizedBox(height: 32),
                    const _Label('阅读库'),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _LibraryCard(
                            icon: Icons.bookmark_border,
                            label: '收藏',
                            count: _savedCount,
                            onTap: () => _openLibrary(0),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _LibraryCard(
                            icon: Icons.schedule,
                            label: '稍后再看',
                            count: _laterCount,
                            onTap: () => _openLibrary(1),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                    if (AppInfo.aiSummaryEnabled) ...[
                      const _Label('模型'),
                      const SizedBox(height: 14),
                      _ModelCard(
                        baseUrl: _modelBase,
                        model: _modelName,
                        hasKey: _hasModelKey,
                        onEdit: _editModel,
                      ),
                      const SizedBox(height: 32),
                      const _Label('首页展示'),
                      const SizedBox(height: 12),
                      AnimatedBuilder(
                        animation: settings,
                        builder: (context, _) => Container(
                          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: kHairline),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'AI 摘要',
                                      style: siftText(
                                          size: 13, color: kInk, height: 1.3),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      settings.showModelSummary
                                          ? '首页优先展示模型改写摘要，并标注 AI 摘要'
                                          : '首页显示源站摘要，保留原始表述',
                                      style: siftText(
                                          size: 11.5,
                                          color: kTertiary,
                                          height: 1.45),
                                    ),
                                  ],
                                ),
                              ),
                              Switch(
                                value: settings.showModelSummary,
                                onChanged: settings.setShowModelSummary,
                                activeThumbColor: Colors.white,
                                activeTrackColor: kInk,
                                inactiveThumbColor: Colors.white,
                                inactiveTrackColor: kHairline,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),
                    ],
                    const _Label('字号'),
                    const SizedBox(height: 14),
                    AnimatedBuilder(
                      animation: settings,
                      builder: (context, _) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              for (var i = 0;
                                  i < AppSettings.scaleOptions.length;
                                  i++) ...[
                                if (i > 0) const SizedBox(width: 10),
                                Expanded(
                                  child: _ScaleChip(
                                    label: AppSettings.scaleLabels[i],
                                    selected: (settings.textScale -
                                                AppSettings.scaleOptions[i])
                                            .abs() <
                                        0.001,
                                    onTap: () => settings.setTextScale(
                                        AppSettings.scaleOptions[i]),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 18),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              '这一行是预览。字号只影响正文和标题，栏目标签、来源行这些保持不变。',
                              style: siftText(
                                  size: 16, height: 1.75, color: kSecondary),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    const _Label('打开时先看'),
                    const SizedBox(height: 14),
                    AnimatedBuilder(
                      animation: settings,
                      builder: (context, _) => Row(
                        children: [
                          Expanded(
                            child: _ScaleChip(
                              label: '推荐',
                              selected: settings.startTab == 0,
                              onTap: () => settings.setStartTab(0),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _ScaleChip(
                              label: '探索',
                              selected: settings.startTab == 1,
                              onTap: () => settings.setStartTab(1),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    const _Label('关键词画像'),
                    const SizedBox(height: 10),
                    Text(
                      '本地词库 $_libraryCount 词 · 画像 ${_profile.length} 个词。'
                      '收藏、稍后再看、读完和快速划过都会调整权重，21 天不用会衰减。',
                      style: siftText(size: 12, color: kTertiary, height: 1.65),
                    ),
                    const SizedBox(height: 12),
                    if (_profile.isEmpty && _keywords.isEmpty)
                      Text(
                        _error == null ? '还没有形成画像，多读几篇就会出来。' : '还没有生成画像。',
                        style:
                            siftText(size: 13, color: kTertiary, height: 1.6),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (_profile.isNotEmpty)
                            for (final keyword in _profile)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: kHairline),
                                ),
                                child: Text(
                                  '${keyword.term}  ${keyword.weight.toStringAsFixed(1)}',
                                  style: siftText(
                                      size: 12.5,
                                      color: kSecondary,
                                      height: 1.2),
                                ),
                              )
                          else
                            for (final keyword in _keywords)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: kHairline),
                                ),
                                child: Text(
                                  '${keyword.term}  ${keyword.weight.toStringAsFixed(2)}',
                                  style: siftText(
                                      size: 12.5,
                                      color: kSecondary,
                                      height: 1.2),
                                ),
                              ),
                        ],
                      ),
                    const SizedBox(height: 32),
                    const _Label('缓存'),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: _clearCache,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        foregroundColor: kInk,
                        alignment: Alignment.centerLeft,
                      ),
                      child: const Text('清空本地内容缓存'),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            '离线全文 · $_offlineCount 篇 · $_offlineSize',
                            style: siftText(
                                size: 12.5, color: kTertiary, height: 1.3),
                          ),
                        ),
                        Semantics(
                          button: true,
                          label: '清理离线全文',
                          excludeSemantics: true,
                          child: TextButton(
                            onPressed:
                                _offlineCount == 0 ? null : _clearOffline,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              foregroundColor: kInk,
                            ),
                            child: const Text('清理'),
                          ),
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: _clearProfile,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        foregroundColor: kTertiary,
                        alignment: Alignment.centerLeft,
                      ),
                      child: const Text('重置关键词画像'),
                    ),
                    const SizedBox(height: 18),
                    const _Label('关于'),
                    const SizedBox(height: 12),
                    const _AboutLine('版本', AppInfo.version),
                    const _AboutLine('内容', '152 个随包源 · 系统语言优先 · 连续流排版'),
                    const _AboutLine('推荐', '40 条待读 · 一屏 2–4 条 · 触底续抓 12 条'),
                    _AboutLine('词库', '$_libraryCount 个本地关键词 · 不上传'),
                    const _AboutLine('摘要', '源站原文摘要 · 不使用生成式模型'),
                    const _AboutLine('字体', '思源黑体 Noto Sans SC · SIL OFL 1.1'),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () => _openUrl(AppInfo.privacyPolicyUrl),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        foregroundColor: kSecondary,
                        alignment: Alignment.centerLeft,
                      ),
                      child: const Text('隐私政策'),
                    ),
                    if (AppInfo.userAgreementUrl.isNotEmpty)
                      TextButton(
                        onPressed: () => _openUrl(AppInfo.userAgreementUrl),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          foregroundColor: kSecondary,
                          alignment: Alignment.centerLeft,
                        ),
                        child: const Text('用户协议'),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      'Sift 只做信息筛选，不判断新闻真假。所有内容都保留来源与原文链接。',
                      style:
                          siftText(size: 12.5, height: 1.75, color: kTertiary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContentCard extends StatelessWidget {
  const _ContentCard({
    required this.doc,
    required this.sourceCount,
    required this.categoryCount,
    required this.loading,
    required this.error,
    required this.onRetry,
  });

  final FeedDoc? doc;
  final int sourceCount;
  final int categoryCount;
  final bool loading;
  final String? error;
  final VoidCallback onRetry;

  String _timeLabel(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return '刚刚';
    if (diff.inMinutes < 60) return '${diff.inMinutes} 分钟前';
    if (diff.inHours < 24) return '${diff.inHours} 小时前';
    return '${diff.inDays} 天前';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kHairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('本地内容库',
                  style: siftText(size: 13, color: kInk, height: 1.3)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFEDF5EF),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '本地',
                  style: siftText(
                      size: 10.5, color: const Color(0xFF2F6E4F), height: 1.2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (loading)
            Text('检查中…',
                style: siftText(size: 12.5, color: kTertiary, height: 1.5))
          else if (error != null) ...[
            Text(error!,
                style: siftText(
                    size: 12.5, color: const Color(0xFFB3261E), height: 1.5)),
            const SizedBox(height: 6),
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                  padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
              child: const Text('重试'),
            ),
          ] else if (doc != null) ...[
            Text(
              '更新于 ${_timeLabel(doc!.generatedAt)} · 源库 $sourceCount（$categoryCount 类） · '
              '本轮抓取 ${doc!.fetchedSourceCount == 0 ? '未抓取' : '${doc!.fetchedSourceCount} 个'}',
              style: siftText(size: 12, color: kTertiary, height: 1.6),
            ),
            const SizedBox(height: 2),
            Text(
              '候选 ${doc!.candidateCount == 0 ? '暂无' : '${doc!.candidateCount} 条'}，'
              '本地候选池 ${doc!.localPoolCount == 0 ? '暂无' : '${doc!.localPoolCount} 条'}，'
              '去重 ${doc!.dedupedCount == 0 ? '暂无' : '${doc!.dedupedCount} 条'}',
              style: siftText(size: 12, color: kTertiary, height: 1.6),
            ),
            Text(
              '排序池 ${doc!.rankedCount == 0 ? '暂无' : '${doc!.rankedCount} 条'} · '
              '${doc!.modelUsed ? '模型精排' : '本地筛选'} · '
              '推荐 ${doc!.recommend.length} · 探索 ${doc!.explore.length} · 关键词 ${doc!.keywords.length}',
              style: siftText(size: 12, color: kTertiary, height: 1.6),
            ),
          ],
        ],
      ),
    );
  }
}

class _ModelCard extends StatelessWidget {
  const _ModelCard({
    required this.baseUrl,
    required this.model,
    required this.hasKey,
    required this.onEdit,
  });

  final String baseUrl;
  final String model;
  final bool hasKey;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kHairline),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  model,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: siftText(size: 13, color: kInk, height: 1.3),
                ),
                const SizedBox(height: 4),
                Text(
                  '$baseUrl · ${hasKey ? '使用本机 Key' : '尚未配置 Key'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: siftText(size: 11.5, color: kTertiary, height: 1.4),
                ),
              ],
            ),
          ),
          TextButton(onPressed: onEdit, child: const Text('修改')),
        ],
      ),
    );
  }
}

class _LibraryCard extends StatelessWidget {
  const _LibraryCard({
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kHairline),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: kSecondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '$label $count',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: siftText(size: 13, color: kInk, height: 1.2),
              ),
            ),
            const Icon(Icons.chevron_right, size: 17, color: kTertiary),
          ],
        ),
      ),
    );
  }
}

class _ScaleChip extends StatelessWidget {
  const _ScaleChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? kInk : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? kInk : kHairline, width: 1),
        ),
        child: Text(
          label,
          style: siftText(
            size: 15,
            weight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? Colors.white : kSecondary,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}

class _AboutLine extends StatelessWidget {
  const _AboutLine(this.title, this.value);

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 56,
            child: Text(title,
                style: siftText(size: 13, color: kTertiary, height: 1.5)),
          ),
          Expanded(
            child: Text(value,
                style: siftText(size: 13, color: kInk, height: 1.5)),
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: siftText(
          size: 11,
          weight: FontWeight.w600,
          spacing: 2.0,
          color: kTertiary,
          height: 1.2),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onRefresh});

  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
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
              '设置',
              textAlign: TextAlign.center,
              style: siftText(size: 15, weight: FontWeight.w600, height: 1.2),
            ),
          ),
          IconButton(
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh, size: 18, color: kSecondary),
            splashRadius: 22,
            tooltip: '刷新状态',
          ),
        ],
      ),
    );
  }
}
