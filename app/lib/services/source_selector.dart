import 'dart:math';

import 'language.dart';
import 'sources.dart';

class SourceBatchPlan {
  const SourceBatchPlan({required this.sources, required this.cursor});

  final List<SourceEntry> sources;

  /// 下一次抓取的轮次。每次只前进一轮，避免某一批把语言偏好耗尽。
  final int cursor;
}

/// 源选择：系统语言优先，但不把其他语言完全排除。
///
/// 旧逻辑把全量源按分类交错后直接切一片，中文源只有 24 个，很容易
/// 在一批 32 个源里只出现几个。这里把源分成「系统语言」和「其他语言」
/// 两组，先按分类交错，再分别轮转取源：
/// - 系统语言占每批约 68%，其余名额留给其他语言；
/// - 两组的起始位置各自轮转，连续补充时不会一直抓同一批源；
/// - 系统语言源不足时用其他语言补满，不为了配额缩水。
class SourceSelector {
  SourceSelector._();

  static const double _preferredShare = 0.68;

  static SourceBatchPlan take(
    List<SourceEntry> sources, {
    required int size,
    int cursor = 0,
    String preferredLang = '',
  }) {
    if (sources.isEmpty || size <= 0) {
      return SourceBatchPlan(sources: const [], cursor: cursor);
    }

    final preferredKey = SystemLanguage.normalize(preferredLang);
    final preferred = <SourceEntry>[];
    final others = <SourceEntry>[];
    for (final source in sources) {
      if (SystemLanguage.normalize(source.lang) == preferredKey) {
        preferred.add(source);
      } else {
        others.add(source);
      }
    }

    final preferredOrder = _interleaveByCategory(preferred);
    final otherOrder = _interleaveByCategory(others);
    final preferredQuota = preferredOrder.isEmpty
        ? 0
        : min(preferredOrder.length, max(1, (size * _preferredShare).round()));
    final otherQuota = max(0, size - preferredQuota);

    final picked = <SourceEntry>[];
    final seen = <String>{};
    _takeCircular(
      picked,
      preferredOrder,
      _startFor(preferredOrder.length, cursor, preferredQuota),
      preferredQuota,
      seen,
    );
    _takeCircular(
      picked,
      otherOrder,
      _startFor(otherOrder.length, cursor, otherQuota),
      otherQuota,
      seen,
    );

    // 源总数够但某一组健康源不足时，用全量列表补齐，避免一批少于 32。
    if (picked.length < min(size, sources.length)) {
      final allOrder = _interleaveByCategory(sources);
      _takeCircular(picked, allOrder, cursor % allOrder.length,
          min(size - picked.length, allOrder.length), seen);
    }

    return SourceBatchPlan(sources: picked, cursor: cursor + 1);
  }

  static int _startFor(int length, int cursor, int quota) {
    if (length == 0) return 0;
    final step = max(1, quota);
    return (cursor * step) % length;
  }

  static void _takeCircular(
    List<SourceEntry> out,
    List<SourceEntry> ordered,
    int start,
    int count,
    Set<String> seen,
  ) {
    if (ordered.isEmpty || count <= 0) return;
    final limit = min(count, ordered.length);
    for (var i = 0; i < limit; i++) {
      final source = ordered[(start + i) % ordered.length];
      if (seen.add(source.url)) out.add(source);
    }
  }

  /// 按分类交错，避免同一批全是科技/开发。分类内部保持目录原顺序。
  static List<SourceEntry> _interleaveByCategory(List<SourceEntry> list) {
    if (list.length <= 1) return [...list];
    final buckets = <String, List<SourceEntry>>{};
    for (final source in list) {
      buckets.putIfAbsent(source.category, () => []).add(source);
    }
    final categories = buckets.keys.toList()..sort();
    final result = <SourceEntry>[];
    var round = 0;
    while (result.length < list.length) {
      var added = false;
      for (final category in categories) {
        final bucket = buckets[category]!;
        if (round < bucket.length) {
          result.add(bucket[round]);
          added = true;
        }
      }
      if (!added) break;
      round++;
    }
    return result;
  }
}
