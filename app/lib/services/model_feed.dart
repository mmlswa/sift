import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../models/digest_item.dart';
import '../models/model_config.dart';
import 'dedupe.dart';
import 'image_extractor.dart';
import 'key_store.dart';
import 'keyword_library.dart';
import 'profile_store.dart';
import 'ranker.dart';
import 'source_health.dart';
import 'sources.dart';
import 'title_analyzer.dart';

/// 本地内容库：不依赖任何自建服务。
///
/// 流程（全部在后台完成，界面不展示）：
/// 1. 从本地 150+ 个源里轮转一批，抓回数百条候选；
/// 2. 只用标题做关键词提取，和本地画像比对，先排一轮序、去重、做领域配额；
/// 3. 把排好序的 120 条候选交给用户配置的模型，由模型挑选、改写；
/// 4. 本地再用「价值 + 画像 + 新鲜 + 来源质量 + 多样性」重新排 8 + 6，
///    结果写进本地 feed_doc.json，信息流只读这份文档。
/// 文档超过 6 小时会在下次启动时静默重生成；下拉刷新强制重生成。
class ModelFeed {
  /// 全量源 150+，每轮抓 32 个，一轮并发抓完，优先保证首屏速度。
  static const _fetchBatch = 32;
  static const _fetchConcurrency = 32;
  static const _perSourceItems = 10;
  static const _maxCandidates = 320;

  /// 送进模型的候选上限，先本地排序再截断。
  static const _maxForModel = 64;
  static const _maxPerSource = 3;
  static const _maxPerCategory = 16;
  static const _minChinese = 36;

  static bool _discoveringSources = false;

  static const _seedKeywords = <String>[
    '人工智能',
    '大模型',
    '芯片',
    '苹果',
    '华为',
    '新能源汽车',
    '机器人',
    '创业融资',
    '开源',
    '云计算',
    '消费电子',
    '科技政策',
  ];

  Future<FeedDoc> load({
    bool force = false,
    void Function(FeedDoc)? onLocalReady,
  }) async {
    final cached = await _readDoc();
    // 有缓存先给缓存，哪怕已经过期。抓取和模型调用都要几十秒，
    // 不该让用户每次打开都盯着“正在取内容”；刷新按钮仍然强制重生成。
    if (!force &&
        cached != null &&
        (cached.recommend.isNotEmpty || cached.explore.isNotEmpty)) {
      return cached;
    }
    try {
      final fresh = await refresh(onLocalReady: onLocalReady);
      return fresh;
    } catch (_) {
      if (cached != null) return cached;
      rethrow;
    }
  }

  Future<FeedDoc> refresh({void Function(FeedDoc)? onLocalReady}) async {
    final config = await KeyStore.instance.load();
    final store = SourceStore();
    final sources = await store.load();
    await KeywordLibrary.instance.load();
    await ProfileStore.instance.load();
    final profile = ProfileStore.instance;

    // 源发现只影响下一轮，不阻塞本轮刷新。此前它排在抓取前，
    // 每天第一次刷新会白等一次模型 + 5 个源探测。
    final shouldDiscover = config != null &&
        config.apiKey.isNotEmpty &&
        DateTime.now().difference(sources.discoveredAt) >
            const Duration(hours: 24);

    final batch = await store.takeBatch(_fetchBatch);
    final collected = await _collect(batch);
    final analyzed = _analyze(collected, profile);
    final deduped = _dedupe(analyzed, profile);
    final candidates = _selectForModel(deduped);
    final totalSources = sources.sources.length;

    // 本地池先成一份可读版面，不等模型。用户点刷新后先看到这一版，
    // 模型精排完成后再在不打断阅读的前提下替换。
    final localPool = _localPool(deduped, profile, limit: 40);
    final localRankPool = _toRankPool(localPool);
    final localDoc = _buildDocFromPool(
      localRankPool,
      profile,
      totalSources: totalSources,
      fetchedSourceCount: batch.length,
      candidateCount: collected.length,
      dedupedCount: deduped.length,
      analyzedCount: analyzed.length,
    );
    if (localDoc.recommend.isNotEmpty || localDoc.explore.isNotEmpty) {
      try {
        onLocalReady?.call(localDoc);
      } catch (_) {
        // 本地内容上屏失败不影响后面的精排。
      }
    }

    // 模型给的是候选池，最终版面由本地排序器决定；模型失败时本地池仍然可用。
    var pool = <CuratedItem>[];
    if (config != null && config.apiKey.isNotEmpty && candidates.isNotEmpty) {
      try {
        final curated = await _curate(candidates, config, profile);
        pool = [...curated.recommend, ...curated.explore];
      } catch (_) {
        pool = const [];
      }
    }
    pool = _mergePool(pool, localPool);
    final rankPool = _toRankPool(pool);
    if (rankPool.isEmpty) {
      throw const FormatException('没有取到可用内容');
    }

    // 先取一个 18 条的候选窗，把缺图条目补上原文页封面，再定最终 8+6。
    // 这样图片配额不是等排版完才补，避免首页被无图卡片占满。
    final coverWindowRanked = Ranker.recommend(
      rankPool,
      limit: 18,
      profileStrength: profile.strength,
    );
    final coverWindow =
        coverWindowRanked.map((e) => e.item.payload as CuratedItem).toList();
    final enrichedWindow = await _enrichCovers(coverWindow);
    final finalRankPool = _toRankPool(enrichedWindow);

    final recommendRanked = Ranker.recommend(
      finalRankPool,
      limit: 8,
      profileStrength: profile.strength,
      minImages: 7,
    );
    final recommendItems =
        recommendRanked.map((e) => e.item.payload as CuratedItem).toList();
    final recommendIds = recommendRanked.map((e) => e.item.id).toSet();
    final recommendCategories =
        recommendRanked.map((e) => e.item.category).toSet();
    final recommendSources = recommendRanked.map((e) => e.item.source).toSet();
    final recommendTopics = {
      for (final item in recommendItems)
        if (item.keywords.isNotEmpty) item.keywords.first.toLowerCase(),
    };

    final exploreRanked = Ranker.explore(
      finalRankPool,
      limit: 6,
      profileStrength: profile.strength,
      excludeIds: recommendIds,
      excludeCategories: recommendCategories,
      excludeSources: recommendSources,
      excludeTopics: recommendTopics,
      minImages: 5,
    );
    final exploreItems =
        exploreRanked.map((e) => e.item.payload as CuratedItem).toList();

    // 池子不够时用已补过封面的候选窗补齐，不因为一次模型输出不稳定让首页缺卡。
    final paddedRecommend = _pad(recommendItems, enrichedWindow, 8);
    final paddedExplore =
        _pad(exploreItems, enrichedWindow, 6, exclude: paddedRecommend);
    final withCovers = await Future.wait([
      _enrichCovers(paddedRecommend),
      _enrichCovers(paddedExplore),
    ]);
    final filledRecommend = withCovers[0];
    final filledExplore = withCovers[1];

    final doc = FeedDoc(
      generatedAt: DateTime.now(),
      recommend: _toItems(filledRecommend),
      explore: _toItems(filledExplore),
      keywords: _keywordWeights(filledRecommend, filledExplore),
      sourceCount: totalSources,
      fetchedSourceCount: batch.length,
      candidateCount: collected.length,
      dedupedCount: deduped.length,
      analyzedCount: analyzed.length,
      rankedCount: finalRankPool.length,
    );
    await _writeDoc(doc);
    if (shouldDiscover) {
      _scheduleSourceDiscovery(store, sources, config);
    }
    return doc;
  }

  /// 本地快速版面：不做封面补抓、不调模型，先把 RSS 里已有内容排出来。
  FeedDoc _buildDocFromPool(
    List<RankCandidate> rankPool,
    ProfileStore profile, {
    required int totalSources,
    required int fetchedSourceCount,
    required int candidateCount,
    required int dedupedCount,
    required int analyzedCount,
  }) {
    final recommendRanked = Ranker.recommend(
      rankPool,
      limit: 8,
      profileStrength: profile.strength,
    );
    final recommendItems =
        recommendRanked.map((e) => e.item.payload as CuratedItem).toList();
    final recommendIds = recommendRanked.map((e) => e.item.id).toSet();
    final recommendCategories =
        recommendRanked.map((e) => e.item.category).toSet();
    final recommendSources = recommendRanked.map((e) => e.item.source).toSet();
    final recommendTopics = {
      for (final item in recommendItems)
        if (item.keywords.isNotEmpty) item.keywords.first.toLowerCase(),
    };
    final exploreRanked = Ranker.explore(
      rankPool,
      limit: 6,
      profileStrength: profile.strength,
      excludeIds: recommendIds,
      excludeCategories: recommendCategories,
      excludeSources: recommendSources,
      excludeTopics: recommendTopics,
    );
    final exploreItems =
        exploreRanked.map((e) => e.item.payload as CuratedItem).toList();
    return FeedDoc(
      generatedAt: DateTime.now(),
      recommend: _toItems(recommendItems),
      explore: _toItems(exploreItems),
      keywords: _keywordWeights(recommendItems, exploreItems),
      sourceCount: totalSources,
      fetchedSourceCount: fetchedSourceCount,
      candidateCount: candidateCount,
      dedupedCount: dedupedCount,
      analyzedCount: analyzedCount,
      rankedCount: rankPool.length,
    );
  }

  List<CuratedItem> _mergePool(
    List<CuratedItem> primary,
    List<CuratedItem> fallback,
  ) {
    final byUrl = <String, CuratedItem>{};
    for (final item in [...primary, ...fallback]) {
      final key = Dedupe.normalizeUrl(item.candidate.url);
      if (key.isEmpty) continue;
      byUrl.putIfAbsent(key, () => item);
    }
    return byUrl.values.toList();
  }

  List<CuratedItem> _pad(
    List<CuratedItem> primary,
    List<CuratedItem> fallback,
    int count, {
    List<CuratedItem> exclude = const [],
  }) {
    final result = <CuratedItem>[];
    final seen = <String>{};
    final blocked =
        exclude.map((e) => Dedupe.normalizeUrl(e.candidate.url)).toSet();
    for (final item in [...primary, ...fallback]) {
      if (result.length >= count) break;
      final key = Dedupe.normalizeUrl(item.candidate.url);
      if (blocked.contains(key)) continue;
      if (!seen.add(key)) continue;
      result.add(item);
    }
    return result;
  }

  /// 有些 RSS 只给标题和摘要，卡片会一直没有图。这里只对最终入选的
  /// 8 + 6 条做一次轻量原文页抓取，找 og:image；失败就保持无图。
  Future<List<CuratedItem>> _enrichCovers(List<CuratedItem> items) async {
    final missing =
        items.where((e) => e.candidate.image.isEmpty).toList(growable: false);
    if (missing.isEmpty) return items;

    final covers = <String, String>{};
    var cursor = 0;
    Future<void> worker() async {
      while (true) {
        final index = cursor++;
        if (index >= missing.length) return;
        final item = missing[index];
        final cover =
            await ImageExtractor.instance.fetchCover(item.candidate.url);
        if (cover.isNotEmpty) covers[item.candidate.url] = cover;
      }
    }

    final workers = min(8, missing.length);
    await Future.wait(List.generate(workers, (_) => worker()));
    return items.map((item) {
      final cover = covers[item.candidate.url];
      return cover == null ? item : item.withImage(cover);
    }).toList();
  }

  /// 用一条最小请求验证模型地址、模型名和 Key 是否真的可用。
  Future<String> testModel(ModelConfig config) async {
    final base = _normalizeBase(config.baseUrl);
    final response = await http
        .post(
          Uri.parse('$base/chat/completions'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${config.apiKey}',
          },
          body: jsonEncode({
            'model': config.model,
            'temperature': 0,
            'max_tokens': 32,
            'reasoning_effort': 'low',
            'messages': [
              {'role': 'user', 'content': '只回复 OK'},
            ],
          }),
        )
        .timeout(const Duration(seconds: 20));

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const FormatException('Key 无效或没有权限');
    }
    if (response.statusCode == 404) {
      throw const FormatException('地址或模型名不对');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FormatException('模型返回 ${response.statusCode}');
    }
    final body =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final content = ((body['choices'] as List?)?.first as Map?)?['message']
                ?['content']
            ?.toString() ??
        '';
    return content.trim().isEmpty ? '模型可用' : content.trim();
  }

  Future<FeedDoc?> readCached() => _readDoc();
  Future<void> clear() async {
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
    } catch (_) {
      // 删不掉就留着，下次仍可读。
    }
  }

  Future<FeedDoc?> _readDoc() async {
    try {
      final file = await _file();
      if (!await file.exists()) return null;
      final map = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      return FeedDoc.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeDoc(FeedDoc doc) async {
    try {
      final file = await _file();
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(doc.toJson()), flush: true);
    } catch (_) {
      // 写不进去也不影响本次阅读
    }
  }

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/feed_doc.json');
  }

  Future<List<Candidate>> _collect(List<SourceEntry> sources) async {
    final lists = <List<Candidate>>[];
    for (var start = 0; start < sources.length; start += _fetchConcurrency) {
      final end = min(start + _fetchConcurrency, sources.length);
      final chunk = sources.sublist(start, end);
      final results = await Future.wait(chunk.map(_fetchFeed));
      lists.addAll(results.where((list) => list.isNotEmpty));
    }

    final seen = <String>{};
    final seenTitles = <String>{};
    final all = <Candidate>[];
    // 各源轮流取，避免一两个大源占满候选池。
    for (var i = 0; i < 12; i++) {
      for (final list in lists) {
        if (i >= list.length) continue;
        final item = list[i];
        if (!seen.add(Dedupe.normalizeUrl(item.url))) continue;
        if (!seenTitles.add(Dedupe.normalizeTitle(item.title))) continue;
        all.add(item);
      }
    }
    return all.take(_maxCandidates).toList();
  }

  Future<List<Candidate>> _fetchFeed(SourceEntry source) async {
    final watch = Stopwatch()..start();
    try {
      final response = await http.get(
        Uri.parse(source.url),
        headers: {'User-Agent': 'Sift/0.7.2 (news reader)'},
      ).timeout(const Duration(seconds: 4));
      if (response.statusCode != 200) {
        await SourceHealthStore.instance.record(source.url, ok: false);
        return const [];
      }
      final items =
          _parseRss(response.body, source).take(_perSourceItems).toList();
      await SourceHealthStore.instance.record(
        source.url,
        ok: true,
        itemCount: items.length,
        latencyMs: watch.elapsedMilliseconds,
      );
      return items;
    } catch (_) {
      await SourceHealthStore.instance.record(source.url, ok: false);
      return const [];
    }
  }

  static const _categories = <String>{
    'AI',
    '科技',
    '开发',
    '学术',
    '科学',
    '游戏',
    '文化',
    '美食',
    '设计',
    '商业',
    '旅行',
    '健康',
    '国际',
    '生活',
    '音乐',
    '影视',
    '体育',
    '环境',
    '财经',
    '硬件',
  };

  String? _knownCategory(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;
    if (_categories.contains(value)) return value;
    for (final category in _categories) {
      if (value.contains(category)) return category;
    }
    return null;
  }

  List<Candidate> _parseRss(String xml, SourceEntry source) {
    final items = <Candidate>[];
    final blocks = <String>[
      ...RegExp(r'<item>(.*?)</item>', dotAll: true)
          .allMatches(xml)
          .map((m) => m.group(1) ?? ''),
      ...RegExp(r'<entry>(.*?)</entry>', dotAll: true)
          .allMatches(xml)
          .map((m) => m.group(1) ?? ''),
    ];

    for (final block in blocks) {
      final title = _text(block, 'title');
      var link = _entryLink(block);
      final description = _text(block, 'description').isNotEmpty
          ? _text(block, 'description')
          : (_text(block, 'summary').isNotEmpty
              ? _text(block, 'summary')
              : _text(block, 'content'));
      final date = _text(block, 'pubDate').isNotEmpty
          ? _text(block, 'pubDate')
          : (_text(block, 'published').isNotEmpty
              ? _text(block, 'published')
              : _text(block, 'updated'));
      if (title.isEmpty || link.isEmpty) continue;

      link = _decodeEntities(link).trim();
      final outer = Uri.tryParse(link);
      final real = outer?.queryParameters['url'];
      if (real != null && real.isNotEmpty) link = real;

      final decodedDesc = _decodeEntities(description);
      final rawCategory = _text(block, 'category');
      final itemCategory = _knownCategory(rawCategory) ?? source.category;
      final image = ImageExtractor.fromFeedBlock(block, link);

      items.add(Candidate(
        title: _decodeEntities(title).trim(),
        summary: _stripTags(decodedDesc),
        url: link,
        source: source.name,
        category: itemCategory,
        image: image,
        lang: source.lang,
        sourceQuality: source.origin == 'default' ? 0.72 : 0.55,
        publishedAt: _parseDate(date),
      ));
    }
    return items;
  }

  /// 标题级预排序：先从标题提词、比对画像，再按分数和领域配额截断。
  List<Candidate> _analyze(List<Candidate> candidates, ProfileStore profile) {
    final ranked = <Candidate>[];
    for (final candidate in candidates) {
      final signal = TitleAnalyzer.instance.analyzeSync(candidate.title);
      ranked.add(candidate.copyWith(signal: signal));
    }
    ranked.sort((a, b) {
      final diff = _preScore(b, profile).compareTo(_preScore(a, profile));
      if (diff != 0) return diff;
      return (b.publishedAt ?? DateTime(1970))
          .compareTo(a.publishedAt ?? DateTime(1970));
    });
    return ranked;
  }

  /// 标题相似度去重：同事件多源报道只留分最高的一条。
  List<Candidate> _dedupe(List<Candidate> ranked, ProfileStore profile) {
    return Dedupe.byTitle(
      ranked,
      titleOf: (c) => c.title,
      urlOf: (c) => c.url,
      scoreOf: (c) => _preScore(c, profile),
    );
  }

  List<Candidate> _selectForModel(List<Candidate> ranked) {
    if (ranked.isEmpty) return const [];
    final selected = <Candidate>[];
    final picked = <String>{};
    final perSource = <String, int>{};
    final perCategory = <String, int>{};

    bool canAdd(Candidate candidate) {
      if (selected.length >= _maxForModel) return false;
      if (picked.contains(Dedupe.normalizeUrl(candidate.url))) return false;
      if ((perSource[candidate.source] ?? 0) >= _maxPerSource) return false;
      if ((perCategory[candidate.category] ?? 0) >= _maxPerCategory) {
        return false;
      }
      return true;
    }

    void add(Candidate candidate) {
      selected.add(candidate);
      picked.add(Dedupe.normalizeUrl(candidate.url));
      perSource[candidate.source] = (perSource[candidate.source] ?? 0) + 1;
      perCategory[candidate.category] =
          (perCategory[candidate.category] ?? 0) + 1;
    }

    // 中文源只有二十多个，但英文源有一百多个；先给中文留出三分之一，
    // 否则模型看到的候选池会几乎全是英文。
    for (final candidate in ranked) {
      if (selected.length >= _minChinese) break;
      if (candidate.lang != 'zh' || !canAdd(candidate)) continue;
      add(candidate);
    }

    for (final candidate in ranked) {
      if (selected.length >= _maxForModel) break;
      if (!canAdd(candidate)) continue;
      add(candidate);
    }

    // 领域补位：生活、美食、学术这类源数量少，避免被科技大源挤掉。
    for (final category in ranked.map((e) => e.category).toSet()) {
      if (selected.length >= _maxForModel) break;
      if ((perCategory[category] ?? 0) > 0) continue;
      for (final candidate in ranked) {
        if (candidate.category != category || !canAdd(candidate)) continue;
        add(candidate);
        break;
      }
    }
    return selected;
  }

  /// 让模型推荐新的 RSS/Atom 源，验证可访问后才写入本地源列表。
  Future<int> _discoverSources(
    SourceStore store,
    List<SourceEntry> existing,
    ModelConfig config,
  ) async {
    try {
      final known =
          existing.take(30).map((e) => '${e.name} ${e.url}').join('\n');
      final prompt = '''
已知内容源：
$known

请再推荐 5 个可公开访问的 RSS/Atom 源，偏科技、AI、商业、产品，中文优先，不要社交平台和付费墙。只输出 JSON：
{"sources":[{"name":"名称","url":"https://..."}]}''';
      final base = _normalizeBase(config.baseUrl);
      final response = await http
          .post(
            Uri.parse('$base/chat/completions'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${config.apiKey}',
            },
            body: jsonEncode({
              'model': config.model,
              'temperature': 0.3,
              'max_tokens': 800,
              'reasoning_effort': 'low',
              'messages': [
                {
                  'role': 'system',
                  'content': '你只推荐真实存在的 RSS/Atom 订阅地址，不确定就不要写。'
                },
                {'role': 'user', 'content': prompt},
              ],
            }),
          )
          .timeout(const Duration(seconds: 30));
      if (response.statusCode < 200 || response.statusCode >= 300) return 0;
      final body =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final content = ((body['choices'] as List?)?.first as Map?)?['message']
                  ?['content']
              ?.toString() ??
          '';
      final map = jsonDecode(_extractJson(content)) as Map<String, dynamic>;
      final candidates = <SourceEntry>[];
      for (final item in (map['sources'] as List?) ?? const []) {
        if (item is! Map) continue;
        final url = (item['url'] ?? '').toString().trim();
        if (!url.startsWith('http')) continue;
        candidates.add(SourceEntry(
          name: (item['name'] ?? Uri.tryParse(url)?.host ?? '新源').toString(),
          url: url,
          origin: 'model',
        ));
      }
      return await store.addCandidates(candidates);
    } catch (_) {
      return 0;
    }
  }

  /// 源发现放到本轮内容生成之后，避免每天第一次刷新被它拖慢。
  void _scheduleSourceDiscovery(
    SourceStore store,
    SourceDoc sources,
    ModelConfig config,
  ) {
    if (_discoveringSources) return;
    _discoveringSources = true;
    unawaited(Future<void>(() async {
      try {
        await _discoverSources(store, sources.sources, config);
        await store.markDiscovered();
      } catch (_) {
        // 失败不影响本轮内容，下次刷新再试。
      } finally {
        _discoveringSources = false;
      }
    }));
  }

  String _entryLink(String block) {
    final plain = _text(block, 'link');
    if (plain.isNotEmpty) return plain;
    for (final match in RegExp(r'<link\b[^>]*>').allMatches(block)) {
      final tag = match.group(0) ?? '';
      final rel = RegExp(r'''rel\s*=\s*["']([^"']+)["']''')
              .firstMatch(tag)
              ?.group(1)
              ?.toLowerCase() ??
          '';
      if (rel == 'enclosure' || rel == 'image') continue;
      final href =
          RegExp(r'''href\s*=\s*["']([^"']+)["']''').firstMatch(tag)?.group(1);
      if (href != null && href.trim().isNotEmpty) return href;
    }
    return '';
  }

  String _text(String block, String tag) {
    final match = RegExp('<$tag>(.*?)</$tag>', dotAll: true).firstMatch(block);
    var value = match?.group(1)?.trim() ?? '';
    if (value.startsWith('<![CDATA[') && value.endsWith(']]>')) {
      value = value.substring(9, value.length - 3);
    }
    return value;
  }

  String _stripTags(String text) => text
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  String _decodeEntities(String text) {
    var value = text
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&nbsp;', ' ');
    value = value.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
      final code = int.tryParse(m.group(1) ?? '');
      return code == null ? m.group(0)! : String.fromCharCode(code);
    });
    return value;
  }

  DateTime? _parseDate(String raw) {
    if (raw.isEmpty) return null;
    final iso = DateTime.tryParse(raw);
    if (iso != null) return iso.toLocal();
    const months = {
      'Jan': 1,
      'Feb': 2,
      'Mar': 3,
      'Apr': 4,
      'May': 5,
      'Jun': 6,
      'Jul': 7,
      'Aug': 8,
      'Sep': 9,
      'Oct': 10,
      'Nov': 11,
      'Dec': 12,
    };
    final parts = raw.split(RegExp(r'\s+'));
    if (parts.length < 5) return null;
    final day = int.tryParse(parts[1]);
    final month = months[parts[2]];
    final year = int.tryParse(parts[3]);
    final clock = parts[4].split(':');
    if (day == null || month == null || year == null || clock.length < 2) {
      return null;
    }
    return DateTime.utc(
      year,
      month,
      day,
      int.tryParse(clock[0]) ?? 0,
      int.tryParse(clock[1]) ?? 0,
    ).toLocal();
  }

  Future<_Curated> _curate(
    List<Candidate> candidates,
    ModelConfig config,
    ProfileStore profile,
  ) async {
    final lines = <String>[];
    for (var i = 0; i < candidates.length; i++) {
      final c = candidates[i];
      final summary =
          c.summary.length > 60 ? '${c.summary.substring(0, 60)}…' : c.summary;
      final titleTerms = (c.signal?.keywords ?? const []).take(3).join('/');
      final match = (c.signal?.profileScore ?? 0).toStringAsFixed(2);
      lines.add(
        '[$i][${c.category}][${c.lang}]${c.image.isNotEmpty ? '[图]' : ''} ${c.title} | ${c.source}'
        ' | 匹配:$match${titleTerms.isEmpty ? '' : ' | 标题词:$titleTerms'} | $summary',
      );
    }
    final top = profile.topTerms(18);
    final cats = profile.topCategories(4);
    final profileLine = top.isEmpty
        ? '暂无行为数据，按科技从业者的通用兴趣挑选。'
        : top.map((e) => '${e.term} ${e.weight.toStringAsFixed(1)}').join('、');
    final categoryLine =
        cats.isEmpty ? '' : '\n近期常看领域：${cats.map((e) => e.term).join('、')}';
    final prompt = '''
用户长期关注（权重越高越相关）：$profileLine$categoryLine

候选项（已按标题关键词和画像预排序，编号只能用于本列表）：
${lines.join('\n')}

请只从候选项里挑选，不要编造。输出 JSON：
{"recommend":[{"i":0,"title":"中文标题","summary":"一句中文摘要","reason":"一句推荐理由","keywords":["词1","词2"],"weight":0.9}],
 "explore":[{"i":5,"title":"...","summary":"...","reason":"...","keywords":["..."],"weight":0.6}]}
recommend 8 条候选池：优先贴合上面的关注方向，同时保留信息密度；explore 6 条候选池：主动跳出画像，优先选不同领域、新鲜、可能让人眼前一亮的内容。
这是候选池，客户端会再按来源、领域和关键词多样性选出最终的 8 + 6 条，所以宁可多给几条不同方向的，不要凑重复。
同一条内容不要重复出现；recommend 里同一领域不超过 4 条，explore 尽量来自 4 个以上不同领域。
中英文都要保留，中文不少于 4 条；不要把英文标题直接丢给中文读者，标题和摘要要改写成人话。
标题和摘要要像人写的，不堆形容词，不写"重磅""炸裂"。摘要只写候选里已有的事实，不补充数字。
同等质量下优先选择带 [图] 的候选，尽量让一半以上条目有配图；没有合适图片时不要硬凑。''';

    final base = _normalizeBase(config.baseUrl);
    final response = await http
        .post(
          Uri.parse('$base/chat/completions'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${config.apiKey}',
          },
          body: jsonEncode({
            'model': config.model,
            'temperature': 0.2,
            'max_tokens': 5000,
            'reasoning_effort': 'low',
            'messages': [
              {
                'role': 'system',
                'content': '你是 Sift 的内容编辑，只根据候选内容挑选和改写，不编造事实与链接。'
              },
              {'role': 'user', 'content': prompt},
            ],
          }),
        )
        .timeout(const Duration(seconds: 90));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FormatException('模型返回 ${response.statusCode}');
    }
    final body =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final content = ((body['choices'] as List?)?.first as Map?)?['message']
                ?['content']
            ?.toString() ??
        '';
    final jsonText = _extractJson(content);
    final map = jsonDecode(jsonText) as Map<String, dynamic>;

    final recommend = _fromModel(map['recommend'], candidates);
    final explore = _fromModel(
      map['explore'],
      candidates,
      exclude: recommend,
      suggestedExplore: true,
    );
    return _Curated(recommend: recommend, explore: explore);
  }

  String _normalizeBase(String raw) {
    var value = raw.trim();
    while (value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    if (value.endsWith('/chat/completions')) {
      return value.substring(0, value.length - '/chat/completions'.length);
    }
    if (value.endsWith('/v1')) return value;
    return '$value/v1';
  }

  String _extractJson(String content) {
    var text = content.trim();
    if (text.startsWith('```')) {
      text = text
          .replaceFirst(RegExp(r'^```[a-zA-Z]*\s*'), '')
          .replaceFirst(RegExp(r'\s*```$'), '');
    }
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start >= 0 && end > start) text = text.substring(start, end + 1);
    return text;
  }

  List<CuratedItem> _fromModel(
    dynamic raw,
    List<Candidate> candidates, {
    List<CuratedItem> exclude = const [],
    bool suggestedExplore = false,
  }) {
    final list = (raw as List?) ?? const [];
    final result = <CuratedItem>[];
    final seen =
        exclude.map((e) => Dedupe.normalizeUrl(e.candidate.url)).toSet();
    for (final entry in list) {
      if (entry is! Map) continue;
      final index = (entry['i'] as num?)?.toInt();
      if (index == null || index < 0 || index >= candidates.length) continue;
      final candidate = candidates[index];
      if (!seen.add(Dedupe.normalizeUrl(candidate.url))) continue;
      final keywords = ((entry['keywords'] as List?) ?? const [])
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .take(4)
          .toList();
      result.add(CuratedItem(
        candidate: candidate,
        title: (entry['title'] ?? candidate.title).toString(),
        summary: (entry['summary'] ?? candidate.summary).toString(),
        reason: (entry['reason'] ?? '').toString(),
        keywords: keywords.isEmpty ? _keywordsOf(candidate) : keywords,
        weight: ((entry['weight'] as num?)?.toDouble() ?? 0.6).clamp(0.0, 1.0),
        suggestedExplore: suggestedExplore,
      ));
    }
    return result;
  }

  /// 本地候选池：不去争最终版面，只负责保证模型失败时仍有足够多的
  /// 不同方向可选。最终 8 + 6 由 Ranker 统一决定。
  List<CuratedItem> _localPool(
    List<Candidate> candidates,
    ProfileStore profile, {
    int limit = 40,
  }) {
    final sorted = [...candidates]..sort((a, b) {
        final score = _preScore(b, profile).compareTo(_preScore(a, profile));
        return score != 0 ? score : b.title.compareTo(a.title);
      });

    // 本地池是排序器的输入，不能把前 40 名全给同一个热点；否则模型失败
    // 时，8 个推荐位会变成同一件事的八个转载。先按来源/领域/主题限流，
    // 不够 40 条再放开限制补满。
    final picked = <Candidate>[];
    final seen = <String>{};
    final perSource = <String, int>{};
    final perCategory = <String, int>{};
    final perTopic = <String, int>{};

    bool tryAdd(Candidate candidate, {required bool limited}) {
      if (picked.length >= limit) return false;
      final url = Dedupe.normalizeUrl(candidate.url);
      if (url.isNotEmpty && seen.contains(url)) return false;
      final topic = _localTopic(candidate);
      if (limited) {
        if ((perSource[candidate.source] ?? 0) >= 2) return false;
        if ((perCategory[candidate.category] ?? 0) >= 5) return false;
        if ((perTopic[topic] ?? 0) >= 4) return false;
      }
      picked.add(candidate);
      if (url.isNotEmpty) seen.add(url);
      perSource[candidate.source] = (perSource[candidate.source] ?? 0) + 1;
      perCategory[candidate.category] =
          (perCategory[candidate.category] ?? 0) + 1;
      perTopic[topic] = (perTopic[topic] ?? 0) + 1;
      return true;
    }

    for (final candidate in sorted) {
      if (picked.length >= limit) break;
      tryAdd(candidate, limited: true);
    }
    for (final candidate in sorted) {
      if (picked.length >= limit) break;
      tryAdd(candidate, limited: false);
    }
    return picked.map((c) => _localItem(c, profile)).toList();
  }

  String _localTopic(Candidate candidate) {
    final keywords = candidate.signal?.keywords ?? const <String>[];
    if (keywords.isNotEmpty) return keywords.first.toLowerCase();
    return candidate.category;
  }

  CuratedItem _localItem(
    Candidate c,
    ProfileStore profile, {
    bool explore = false,
  }) {
    final signal = c.signal;
    final terms = signal?.profileTerms.map((e) => e.term).take(2).toList() ??
        const <String>[];
    final reason = explore
        ? '换个方向，看看画像之外的${c.category}内容'
        : terms.isNotEmpty
            ? '你最近常看「${terms.join('、')}」'
            : signal != null && signal.keywords.isNotEmpty
                ? '标题里的「${signal.keywords.first}」值得看一眼'
                : '与你常看的方向相关';
    final base = signal?.score ?? 0.35;
    final match = signal?.profileScore ?? 0;
    return CuratedItem(
      candidate: c,
      title: c.title,
      summary: c.summary,
      reason: reason,
      keywords: _keywordsOf(c),
      weight: (0.50 + base * 0.36 + match * 0.10).clamp(0.0, 0.96),
      suggestedExplore: explore,
    );
  }

  double _preScore(Candidate c, ProfileStore profile) {
    final signal = c.signal;
    final base = signal?.score ?? 0.30;
    final match = signal?.profileScore ?? 0;
    final spec = signal?.specificity ?? 0.35;
    final clickbait = signal?.clickbait ?? 0;
    final age = c.publishedAt == null
        ? 36.0
        : DateTime.now().difference(c.publishedAt!).inHours.toDouble();
    final fresh = exp(-max(0.0, age) / 36.0);
    return base * 0.55 +
        match * 0.30 +
        fresh * 0.10 +
        spec * 0.05 -
        clickbait * 0.20 +
        (c.image.isNotEmpty ? 0.02 : 0);
  }

  List<RankCandidate> _toRankPool(List<CuratedItem> pool) {
    final result = <RankCandidate>[];
    for (final item in pool) {
      final c = item.candidate;
      final signal = c.signal;
      final id = Dedupe.normalizeUrl(c.url);
      result.add(RankCandidate(
        id: id.isEmpty ? c.title : id,
        title: item.title,
        source: c.source,
        category: c.category,
        match: signal?.profileScore ?? 0,
        relevance: item.weight,
        quality:
            (c.sourceQuality + (c.image.isNotEmpty ? 0.04 : 0)).clamp(0.0, 1.0),
        specificity: signal?.specificity ?? 0.35,
        clickbait: signal?.clickbait ?? 0,
        keywords: item.keywords,
        publishedAt: c.publishedAt,
        hasImage: c.image.isNotEmpty,
        exploreSuggested: item.suggestedExplore,
        payload: item,
      ));
    }
    return result;
  }

  List<String> _keywordsOf(Candidate c) {
    final fromTitle = (c.signal?.keywords ?? const []).take(3).toList();
    if (fromTitle.isNotEmpty) return fromTitle;
    final text = '${c.title} ${c.summary}';
    final hits = KeywordLibrary.instance
        .match(text, limit: 4)
        .map((e) => e.term)
        .toList();
    if (hits.isNotEmpty) return hits.take(3).toList();
    final seeds = _seedKeywords.where((k) => text.contains(k)).take(3).toList();
    return seeds.isEmpty ? ['新鲜事'] : seeds;
  }

  List<KeywordWeight> _keywordWeights(
      List<CuratedItem> recommend, List<CuratedItem> explore) {
    final weights = <String, double>{};
    for (final item in [...recommend, ...explore]) {
      for (final keyword in item.keywords) {
        weights[keyword] = max(weights[keyword] ?? 0, item.weight);
      }
    }
    final entries = weights.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries.take(14).map((e) => KeywordWeight(e.key, e.value)).toList();
  }

  List<DigestItem> _toItems(List<CuratedItem> curated) {
    final result = <DigestItem>[];
    for (final item in curated) {
      final c = item.candidate;
      final key = Dedupe.normalizeUrl(c.url);
      result.add(DigestItem(
        articleId:
            Dedupe.stableHash(key.isEmpty ? c.title : key).toRadixString(16),
        personalizedTitle: item.title,
        summary: item.summary,
        recommendationReason: item.reason,
        relevanceScore: item.weight,
        reliabilityLevel: 'medium',
        title: c.title,
        canonicalUrl: c.url,
        category: c.category,
        imageUrl: c.image,
        sourceName: c.source,
        keywords: item.keywords,
        layout: c.image.isEmpty ? 'compact' : 'full',
        publishedAt: c.publishedAt,
        body: [item.summary],
      ));
    }
    return result;
  }
}

class FeedDoc {
  const FeedDoc({
    required this.generatedAt,
    required this.recommend,
    required this.explore,
    required this.keywords,
    this.sourceCount = 0,
    this.fetchedSourceCount = 0,
    this.candidateCount = 0,
    this.dedupedCount = 0,
    this.analyzedCount = 0,
    this.rankedCount = 0,
  });

  final DateTime generatedAt;
  final List<DigestItem> recommend;
  final List<DigestItem> explore;
  final List<KeywordWeight> keywords;

  /// 本地源库总数、本轮抓取源数、原始候选数、去重后、标题分析条数、排序池大小。
  final int sourceCount;
  final int fetchedSourceCount;
  final int candidateCount;
  final int dedupedCount;
  final int analyzedCount;
  final int rankedCount;

  List<DigestItem> forMode(String mode) =>
      mode == 'explore' ? explore : recommend;

  Map<String, dynamic> toJson() => {
        'generated_at': generatedAt.toIso8601String(),
        'recommend': recommend.map(_itemToJson).toList(),
        'explore': explore.map(_itemToJson).toList(),
        'keywords':
            keywords.map((e) => {'term': e.term, 'weight': e.weight}).toList(),
        'source_count': sourceCount,
        'fetched_source_count': fetchedSourceCount,
        'candidate_count': candidateCount,
        'deduped_count': dedupedCount,
        'analyzed_count': analyzedCount,
        'ranked_count': rankedCount,
      };

  factory FeedDoc.fromJson(Map<String, dynamic> json) => FeedDoc(
        generatedAt:
            DateTime.tryParse(json['generated_at']?.toString() ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0),
        recommend: ((json['recommend'] as List?) ?? const [])
            .map((e) => DigestItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        explore: ((json['explore'] as List?) ?? const [])
            .map((e) => DigestItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        keywords: ((json['keywords'] as List?) ?? const [])
            .map((e) => KeywordWeight(
                  (e as Map)['term'].toString(),
                  ((e['weight'] as num?)?.toDouble()) ?? 0.5,
                ))
            .toList(),
        sourceCount: (json['source_count'] as num?)?.toInt() ?? 0,
        fetchedSourceCount:
            (json['fetched_source_count'] as num?)?.toInt() ?? 0,
        candidateCount: (json['candidate_count'] as num?)?.toInt() ?? 0,
        dedupedCount: (json['deduped_count'] as num?)?.toInt() ?? 0,
        analyzedCount: (json['analyzed_count'] as num?)?.toInt() ?? 0,
        rankedCount: (json['ranked_count'] as num?)?.toInt() ?? 0,
      );

  static Map<String, dynamic> _itemToJson(DigestItem item) => {
        'article_id': item.articleId,
        'personalized_title': item.personalizedTitle,
        'summary': item.summary,
        'recommendation_reason': item.recommendationReason,
        'relevance_score': item.relevanceScore,
        'reliability_level': item.reliabilityLevel,
        'title': item.title,
        'canonical_url': item.canonicalUrl,
        'category': item.category,
        'image_url': item.imageUrl,
        'source_name': item.sourceName,
        'keywords': item.keywords,
        'layout': item.layout,
        'published_at': item.publishedAt?.toIso8601String(),
        'body': item.body,
      };
}

class Candidate {
  const Candidate({
    required this.title,
    required this.summary,
    required this.url,
    required this.source,
    required this.image,
    this.category = '综合',
    this.lang = 'zh',
    this.sourceQuality = 0.6,
    this.publishedAt,
    this.signal,
  });

  final String title;
  final String summary;
  final String url;
  final String source;
  final String image;
  final String category;
  final String lang;
  final double sourceQuality;
  final DateTime? publishedAt;
  final TitleSignal? signal;

  Candidate copyWith({TitleSignal? signal, String? image}) => Candidate(
        title: title,
        summary: summary,
        url: url,
        source: source,
        image: image ?? this.image,
        category: category,
        lang: lang,
        sourceQuality: sourceQuality,
        publishedAt: publishedAt,
        signal: signal ?? this.signal,
      );
}

class CuratedItem {
  const CuratedItem({
    required this.candidate,
    required this.title,
    required this.summary,
    required this.reason,
    required this.keywords,
    required this.weight,
    this.suggestedExplore = false,
  });

  final Candidate candidate;
  final String title;
  final String summary;
  final String reason;
  final List<String> keywords;
  final double weight;
  final bool suggestedExplore;

  CuratedItem withImage(String image) => CuratedItem(
        candidate: candidate.copyWith(image: image),
        title: title,
        summary: summary,
        reason: reason,
        keywords: keywords,
        weight: weight,
        suggestedExplore: suggestedExplore,
      );
}

class _Curated {
  const _Curated({required this.recommend, required this.explore});

  final List<CuratedItem> recommend;
  final List<CuratedItem> explore;
}

class KeywordWeight {
  const KeywordWeight(this.term, this.weight);

  final String term;
  final double weight;
}
