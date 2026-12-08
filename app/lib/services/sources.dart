import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'source_health.dart';

/// 一个内容源。category 用于推送时的领域配额，lang 用于中英文混排。
class SourceEntry {
  const SourceEntry({
    required this.name,
    required this.url,
    this.origin = 'default',
    this.category = '综合',
    this.lang = 'zh',
  });

  final String name;
  final String url;
  final String origin;
  final String category;
  final String lang;

  SourceEntry copyWith({String? name, String? category, String? lang}) =>
      SourceEntry(
        name: name ?? this.name,
        url: url,
        origin: origin,
        category: category ?? this.category,
        lang: lang ?? this.lang,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'url': url,
        'origin': origin,
        'category': category,
        'lang': lang,
      };

  factory SourceEntry.fromJson(Map<String, dynamic> json) => SourceEntry(
        name: (json['name'] ?? '').toString(),
        url: (json['url'] ?? '').toString(),
        origin: (json['origin'] ?? 'default').toString(),
        category: (json['category'] ?? '综合').toString(),
        lang: (json['lang'] ?? 'zh').toString(),
      );
}

class SourceDoc {
  const SourceDoc({
    required this.sources,
    required this.updatedAt,
    required this.discoveredAt,
    this.cursor = 0,
  });

  final List<SourceEntry> sources;
  final DateTime updatedAt;
  final DateTime discoveredAt;

  /// 下一批抓取从第几个源开始，保证 100+ 源都能轮到。
  final int cursor;

  Map<String, dynamic> toJson() => {
        'sources': sources.map((e) => e.toJson()).toList(),
        'updated_at': updatedAt.toIso8601String(),
        'discovered_at': discoveredAt.toIso8601String(),
        'cursor': cursor,
      };

  factory SourceDoc.fromJson(Map<String, dynamic> json) => SourceDoc(
        sources: ((json['sources'] as List?) ?? const [])
            .map((e) => SourceEntry.fromJson(e as Map<String, dynamic>))
            .where((e) => e.url.isNotEmpty)
            .toList(),
        updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        discoveredAt:
            DateTime.tryParse(json['discovered_at']?.toString() ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0),
        cursor: (json['cursor'] as num?)?.toInt() ?? 0,
      );
}

/// 内容源仓库。
///
/// 随包分发 150+ 个国内外的 RSS/Atom 源，首次启动写入 sources.json；
/// 模型补充的新源也会合并进来。每次刷新轮转抓取其中一批，既保证覆盖面，
/// 又不会把手机流量和等待时间拉满。
class SourceStore {
  static const minSources = 100;
  static const _maxSources = 220;
  static const _catalogAsset = 'assets/sources/source_catalog.json';

  static Future<List<SourceEntry>>? _catalogFuture;

  /// 资源文件读取失败时的兜底，保证老版本升级后仍能启动。
  static const fallback = <SourceEntry>[
    SourceEntry(
        name: 'IT之家', url: 'https://www.ithome.com/rss/', category: '科技'),
    SourceEntry(name: '少数派', url: 'https://sspai.com/feed', category: '科技'),
    SourceEntry(
        name: 'Solidot',
        url: 'https://www.solidot.org/index.rss',
        category: '科技'),
    SourceEntry(name: '爱范儿', url: 'https://www.ifanr.com/feed', category: '科技'),
    SourceEntry(
        name: '极客公园', url: 'https://www.geekpark.net/rss', category: '科技'),
    SourceEntry(
        name: '量子位', url: 'https://www.qbitai.com/feed', category: 'AI'),
    SourceEntry(
        name: 'InfoQ 中文', url: 'https://www.infoq.cn/feed', category: '开发'),
    SourceEntry(
        name: '开源中国', url: 'https://www.oschina.net/news/rss', category: '开发'),
    SourceEntry(
        name: '博客园',
        url: 'https://feed.cnblogs.com/blog/sitehome/rss',
        category: '开发'),
    SourceEntry(
        name: '阮一峰的网络日志',
        url: 'https://www.ruanyifeng.com/blog/atom.xml',
        category: '开发'),
    SourceEntry(
        name: '美团技术团队', url: 'https://tech.meituan.com/feed/', category: '开发'),
    SourceEntry(
        name: '新浪科技',
        url: 'https://rss.sina.com.cn/tech/rollnews.xml',
        category: '科技'),
    SourceEntry(
        name: '钛媒体', url: 'https://www.tmtpost.com/rss.xml', category: '商业'),
    SourceEntry(
        name: '雷峰网', url: 'https://www.leiphone.com/feed', category: '科技'),
    SourceEntry(
        name: '人民网科技',
        url: 'http://www.people.com.cn/rss/it.xml',
        category: '科技'),
    SourceEntry(
        name: 'TechNode', url: 'https://technode.com/feed/', category: '科技'),
    SourceEntry(
        name: 'MIT科技评论',
        url: 'https://www.technologyreview.com/feed/',
        category: '科技'),
    SourceEntry(
        name: 'IEEE Spectrum',
        url: 'https://spectrum.ieee.org/feeds/feed.rss',
        category: '科学'),
    SourceEntry(
        name: 'The Verge',
        url: 'https://www.theverge.com/rss/index.xml',
        category: '科技'),
    SourceEntry(
        name: 'Wired', url: 'https://www.wired.com/feed/rss', category: '科技'),
  ];

  Future<SourceDoc> load() async {
    SourceDoc? doc;
    try {
      final file = await _file();
      if (await file.exists()) {
        doc = SourceDoc.fromJson(
            jsonDecode(await file.readAsString()) as Map<String, dynamic>);
      }
    } catch (_) {
      doc = null;
    }

    final catalog = await _catalog();
    final existing = doc?.sources ?? const <SourceEntry>[];
    final byUrl = {for (final entry in catalog) entry.url: entry};
    final merged = <SourceEntry>[];
    final seen = <String>{};
    var changed = false;

    for (final entry in existing) {
      if (!seen.add(entry.url)) {
        changed = true;
        continue;
      }
      final known = byUrl[entry.url];
      if (known != null && (entry.category.isEmpty || entry.category == '综合')) {
        merged.add(entry.copyWith(category: known.category, lang: known.lang));
        changed = true;
      } else {
        merged.add(entry);
      }
    }
    for (final entry in catalog) {
      if (seen.add(entry.url)) {
        merged.add(entry);
        changed = true;
      }
    }
    // 兜底：资源文件被裁掉时，至少补回老版本自带的源。
    if (merged.length < minSources) {
      for (final entry in fallback) {
        if (seen.add(entry.url)) {
          merged.add(entry);
          changed = true;
        }
      }
    }
    if (merged.length > _maxSources) {
      merged.removeRange(_maxSources, merged.length);
      changed = true;
    }

    final result = SourceDoc(
      sources: merged,
      updatedAt: doc?.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
      discoveredAt: doc?.discoveredAt ?? DateTime.fromMillisecondsSinceEpoch(0),
      cursor: doc?.cursor ?? 0,
    );
    if (doc == null || changed) await save(result);
    return result;
  }

  /// 轮转取一批源。全量 150+ 个源，每轮抓 80 个左右，
  /// 既能在一次刷新里拿到数百条候选，又能控制请求量。
  Future<List<SourceEntry>> takeBatch(int size) async {
    final doc = await load();
    if (doc.sources.isEmpty) return const [];
    await SourceHealthStore.instance.load();

    // 目录按分类排序后直接截取，会让第一批全是科技/开发。这里先按分类
    // 交错排一遍，保证每轮 80 个源都能覆盖生活、美食、学术等小类。
    final buckets = <String, List<SourceEntry>>{};
    for (final source in doc.sources) {
      buckets.putIfAbsent(source.category, () => []).add(source);
    }
    final categories = buckets.keys.toList()..sort();
    final order = <SourceEntry>[];
    var round = 0;
    while (order.length < doc.sources.length) {
      var added = false;
      for (final category in categories) {
        final bucket = buckets[category]!;
        if (round < bucket.length) {
          order.add(bucket[round]);
          added = true;
        }
      }
      if (!added) break;
      round++;
    }

    // 连续失败的源先绕开；健康源不够时再退回全量，保证每轮仍有 80 个。
    final healthy = order
        .where((e) => !SourceHealthStore.instance.isCooling(e.url))
        .toList();
    final usable = healthy.length > min(size, order.length) ? healthy : order;

    final count = min(size, usable.length);
    final start = doc.cursor % usable.length;
    final batch = List<SourceEntry>.generate(
      count,
      (i) => usable[(start + i) % usable.length],
    );
    await save(SourceDoc(
      sources: doc.sources,
      updatedAt: doc.updatedAt,
      discoveredAt: doc.discoveredAt,
      cursor: (start + count) % usable.length,
    ));
    return batch;
  }

  Future<void> save(SourceDoc doc) async {
    try {
      final file = await _file();
      await file.parent.create(recursive: true);
      await file.writeAsString(
        jsonEncode(
            {...doc.toJson(), 'updated_at': DateTime.now().toIso8601String()}),
        flush: true,
      );
    } catch (_) {
      // 写不进去不影响本次阅读
    }
  }

  /// 校验并加入模型推荐的新源，返回实际加入数量。
  Future<int> addCandidates(List<SourceEntry> candidates) async {
    if (candidates.isEmpty) return 0;
    final doc = await load();
    if (doc.sources.length >= _maxSources) return 0;
    final existing = doc.sources.map((e) => e.url).toSet();
    final added = <SourceEntry>[];
    for (final candidate in candidates) {
      if (doc.sources.length + added.length >= _maxSources) break;
      if (!existing.add(candidate.url)) continue;
      if (await _reachable(candidate.url)) added.add(candidate);
    }
    if (added.isEmpty) return 0;
    await save(SourceDoc(
      sources: [...doc.sources, ...added],
      updatedAt: DateTime.now(),
      discoveredAt: DateTime.now(),
      cursor: doc.cursor,
    ));
    return added.length;
  }

  Future<void> markDiscovered() async {
    final doc = await load();
    await save(SourceDoc(
      sources: doc.sources,
      updatedAt: doc.updatedAt,
      discoveredAt: DateTime.now(),
      cursor: doc.cursor,
    ));
  }

  Future<bool> _reachable(String url) async {
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {'User-Agent': 'Sift/0.7.2 (feed validator)'},
      ).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return false;
      return response.body.contains('<item>') ||
          response.body.contains('<entry>');
    } catch (_) {
      return false;
    }
  }

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/sources.json');
  }

  Future<List<SourceEntry>> _catalog() {
    return _catalogFuture ??= _loadCatalog();
  }

  Future<List<SourceEntry>> _loadCatalog() async {
    try {
      final raw = await rootBundle.loadString(_catalogAsset);
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final list = <SourceEntry>[];
      for (final item in (map['sources'] as List?) ?? const []) {
        if (item is! Map) continue;
        final url = (item['url'] ?? '').toString().trim();
        if (!url.startsWith('http')) continue;
        list.add(SourceEntry(
          name: (item['name'] ?? Uri.tryParse(url)?.host ?? '新源').toString(),
          url: url,
          origin: 'default',
          category: (item['category'] ?? '综合').toString(),
          lang: (item['lang'] ?? 'zh').toString(),
        ));
      }
      if (list.isNotEmpty) return list;
    } catch (_) {
      // 资源缺失时退回内置的 20 个源
    }
    return fallback;
  }
}
