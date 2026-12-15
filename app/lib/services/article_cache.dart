import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/digest_item.dart';
import 'article_reader.dart';

/// 一篇离线正文。
class _Entry {
  _Entry(this.paragraphs, this.savedAt, {int? bytes})
      : bytes = bytes ?? _byteLength(paragraphs);

  final List<String> paragraphs;
  final DateTime savedAt;

  /// 落盘后的实际字节数（UTF-8）。中文一个字三字节，按字符数算会把
  /// 3 MB 的上限定成 9 MB，设置页显示的体积也只有真实值的三分之一。
  final int bytes;

  int get chars =>
      paragraphs.fold(0, (sum, paragraph) => sum + paragraph.length);

  static int _byteLength(List<String> paragraphs) {
    var total = 0;
    for (final paragraph in paragraphs) {
      total += utf8.encode(paragraph).length;
    }
    return total;
  }

  _Entry touch() => _Entry(paragraphs, DateTime.now(), bytes: bytes);

  Map<String, dynamic> toJson() => {
        'saved_at': savedAt.toIso8601String(),
        'p': paragraphs,
      };
}

/// 离线全文缓存。
///
/// 只存文字，不存图片：图片由 `cached_network_image` 自己管，这里再存一份
/// 会把存储翻几倍。上限 120 篇 / 3 MB，按最近使用淘汰，保证「收藏了几篇，
/// 地铁上还能读」这个最主要的场景，又不至于无限长胖。
class ArticleCache {
  ArticleCache._();

  static final ArticleCache instance = ArticleCache._();

  static const int maxEntries = 120;
  static const int maxBytes = 3 * 1024 * 1024;

  /// 少于这个字数的正文不值得落盘，读了跟只有摘要差不多。
  static const int _minChars = 160;

  /// 测试里不碰磁盘。
  @visibleForTesting
  static bool debugMemoryOnly = false;

  final Map<String, _Entry> _entries = {};
  bool _loaded = false;
  Future<void>? _loading;

  int get count => _entries.length;

  int get bytes {
    var total = 0;
    for (final entry in _entries.values) {
      total += entry.bytes;
    }
    return total;
  }

  /// 设置页展示用，例如 `1.2 MB`。
  String get sizeLabel {
    final kb = bytes / 1024;
    if (kb < 10) return '${kb.toStringAsFixed(1)} KB';
    if (kb < 1024) return '${kb.round()} KB';
    return '${(kb / 1024).toStringAsFixed(1)} MB';
  }

  bool has(String articleId) => _entries.containsKey(articleId);

  Future<void> load() {
    if (_loaded) return Future.value();
    return _loading ??= _load();
  }

  Future<void> _load() async {
    if (debugMemoryOnly) {
      _loaded = true;
      return;
    }
    try {
      final file = await _file();
      if (await file.exists()) {
        final map =
            jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        final items = map['items'];
        if (items is Map) {
          for (final entry in items.entries) {
            final value = entry.value;
            if (value is! Map) continue;
            final raw = value['p'];
            if (raw is! List) continue;
            final paragraphs = <String>[];
            for (final item in raw) {
              final text = item?.toString().trim() ?? '';
              if (text.isNotEmpty) paragraphs.add(text);
            }
            if (paragraphs.isEmpty) continue;
            _entries[entry.key.toString()] = _Entry(
              paragraphs,
              DateTime.tryParse(value['saved_at']?.toString() ?? '') ??
                  DateTime.now(),
            );
          }
        }
        _prune();
      }
    } catch (_) {
      // 缓存坏了就当没有，正文还能重新抓。
      _entries.clear();
    }
    _loaded = true;
  }

  /// 命中时返回正文，同时把它标成「最近使用」，淘汰时排在后面。
  Future<List<String>?> read(String articleId) async {
    if (articleId.isEmpty) return null;
    await load();
    final entry = _entries[articleId];
    if (entry == null) return null;
    _entries[articleId] = entry.touch();
    return entry.paragraphs;
  }

  Future<void> write(String articleId, List<String> paragraphs) async {
    if (articleId.isEmpty) return;
    await load();
    final clean = _clean(paragraphs);
    if (_chars(clean) < _minChars) return;
    _entries[articleId] = _Entry(clean, DateTime.now());
    _prune();
    await _save();
  }

  /// 收藏 / 稍后再看时在后台补抓一次正文，抓到才落盘。
  ///
  /// 已经缓存过、没有原文地址、或者抓回来只有一句话，都安静跳过；
  /// 阅读页打开时还会再试一次，这里失败不影响收藏。
  Future<void> prime(DigestItem item) async {
    if (item.articleId.isEmpty) return;
    await load();
    if (_entries.containsKey(item.articleId)) return;

    final builtIn = _clean(item.body);
    if (_chars(builtIn) >= 600) {
      await write(item.articleId, builtIn);
      return;
    }
    if (!item.canonicalUrl.startsWith('http')) {
      if (builtIn.isNotEmpty) await write(item.articleId, builtIn);
      return;
    }
    final fetched = await ArticleReader.instance.fetch(item.canonicalUrl);
    // 抓回来的段落里常有一段就是源站摘要，已经作为开头存了，去掉免得读两遍。
    final lead = builtIn.join(' ');
    final merged = _clean([
      ...builtIn,
      ...fetched.where((paragraph) {
        final head =
            paragraph.length > 24 ? paragraph.substring(0, 24) : paragraph;
        return !lead.contains(head);
      }),
    ]);
    if (_chars(merged) >= _minChars) {
      await write(item.articleId, merged);
    }
  }

  Future<void> remove(String articleId) async {
    if (_entries.remove(articleId) == null) return;
    await _save();
  }

  Future<void> clear() async {
    _entries.clear();
    await _save();
  }

  List<String> _clean(List<String> paragraphs) {
    final seen = <String>{};
    final clean = <String>[];
    for (final paragraph in paragraphs) {
      final text = paragraph.trim();
      if (text.length < 8) continue;
      if (!seen.add(text)) continue;
      clean.add(text);
    }
    return clean;
  }

  int _chars(List<String> paragraphs) =>
      paragraphs.fold<int>(0, (sum, paragraph) => sum + paragraph.length);

  void _prune() {
    while (_entries.length > maxEntries) {
      _evictOldest();
    }
    while (bytes > maxBytes && _entries.length > 1) {
      _evictOldest();
    }
  }

  void _evictOldest() {
    String? oldestKey;
    DateTime? oldestAt;
    for (final entry in _entries.entries) {
      final time = entry.value.savedAt;
      if (oldestAt == null || time.isBefore(oldestAt)) {
        oldestAt = time;
        oldestKey = entry.key;
      }
    }
    if (oldestKey != null) _entries.remove(oldestKey);
  }

  Future<void> _save() async {
    if (debugMemoryOnly) return;
    try {
      final file = await _file();
      await file.parent.create(recursive: true);
      await file.writeAsString(
        jsonEncode({
          'version': 1,
          'items': {
            for (final entry in _entries.entries)
              entry.key: entry.value.toJson(),
          },
        }),
        flush: true,
      );
    } catch (_) {
      // 写失败只是没有离线副本，不影响在线阅读。
    }
  }

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/article_cache.json');
  }
}
