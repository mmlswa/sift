import 'dart:convert';

import 'package:flutter/services.dart';

/// 一条词库命中。
class KeywordHit {
  const KeywordHit(this.term, this.category, this.weight);

  final String term;
  final String category;
  final double weight;
}

/// 端侧关键词词库。
///
/// 词条随安装包一起分发，不联网、不上传。匹配只做包含判断，按词长和
/// 基础权重排序；对中文新闻标题足够快，也不会把「中国」「公司」这类
/// 泛词顶到前面。
class KeywordLibrary {
  KeywordLibrary._();

  static final KeywordLibrary instance = KeywordLibrary._();

  static const _assetPath = 'assets/keywords/tech_keywords.json';

  List<_Entry> _entries = const [];
  Future<void>? _loading;

  int get size => _entries.length;

  bool get isLoaded => _entries.isNotEmpty;

  Future<void> load() {
    if (_entries.isNotEmpty) return Future.value();
    return _loading ??= _load();
  }

  Future<void> _load() async {
    try {
      final raw = await rootBundle.loadString(_assetPath);
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final terms = (map['terms'] as List?) ?? const [];
      final entries = <_Entry>[];
      for (final item in terms) {
        if (item is! Map) continue;
        final term = (item['t'] ?? '').toString().trim();
        if (term.length < 2) continue;
        final ascii = RegExp(r'^[A-Za-z0-9 .+#-]+$').hasMatch(term);
        entries.add(_Entry(
          term: term,
          lower: term.toLowerCase(),
          category: (item['c'] ?? '科技').toString(),
          weight: (item['w'] as num?)?.toDouble() ?? 0.6,
          asciiPattern: ascii
              ? RegExp(
                  '(?<![a-z0-9])${RegExp.escape(term.toLowerCase())}(?![a-z0-9])',
                )
              : null,
        ));
      }
      // 长词优先，避免「智能」抢先命中「智能驾驶」。
      entries.sort((a, b) => b.term.length.compareTo(a.term.length));
      _entries = entries;
    } catch (_) {
      _entries = const [];
    }
  }

  /// 返回文本里命中的词，已按相关度排序并去掉被长词包含的短词。
  List<KeywordHit> match(String text, {int limit = 8}) {
    if (_entries.isEmpty || text.trim().isEmpty) return const [];
    final haystack = text.toLowerCase();
    final hits = <KeywordHit>[];
    final covered = <String>[];

    for (final entry in _entries) {
      final pattern = entry.asciiPattern;
      if (pattern != null) {
        if (!pattern.hasMatch(haystack)) continue;
      } else if (!haystack.contains(entry.lower)) {
        continue;
      }
      // 长词已经覆盖过的区域，不再重复算短词。
      var overlaps = false;
      for (final long in covered) {
        if (long.contains(entry.term)) {
          overlaps = true;
          break;
        }
      }
      if (overlaps) continue;
      covered.add(entry.term);
      final lengthBoost = 1 + (entry.term.length.clamp(2, 8) - 2) * 0.06;
      hits.add(
          KeywordHit(entry.term, entry.category, entry.weight * lengthBoost));
    }

    hits.sort((a, b) => b.weight.compareTo(a.weight));
    return hits.take(limit).toList();
  }
}

class _Entry {
  const _Entry({
    required this.term,
    required this.lower,
    required this.category,
    required this.weight,
    this.asciiPattern,
  });

  final String term;
  final String lower;
  final String category;
  final double weight;
  final RegExp? asciiPattern;
}
