import '../models/digest_item.dart';

/// 探索流：不读画像，只换顺序和组合。
///
/// 规则很土，但客户端能自己算：按来源分组，然后轮转取，
/// 尽量让相邻两条来自不同来源；同一来源内部保持原顺序，
/// 这样看起来像"换了一批"，而不是把推荐流倒着放。
FeedBatch exploreOf(FeedBatch batch) {
  if (batch.items.isEmpty) {
    return FeedBatch(items: const [], pages: const [], cached: batch.cached);
  }

  final bySource = <String, List<DigestItem>>{};
  for (final item in batch.items) {
    final key = item.sourceName.isEmpty ? '其他' : item.sourceName;
    bySource.putIfAbsent(key, () => <DigestItem>[]).add(item);
  }

  // 条数多的来源先出，轮转一圈后不会全堆在末尾
  final queues = bySource.values.toList()
    ..sort((a, b) => b.length.compareTo(a.length));

  final ordered = <DigestItem>[];
  var guard = 0;
  while (ordered.length < batch.items.length && guard < 5000) {
    guard++;
    var took = false;
    for (final queue in queues) {
      if (queue.isEmpty) continue;
      ordered.add(queue.removeAt(0));
      took = true;
    }
    if (!took) break;
  }

  // 从池子中段开始，保证和推荐首屏不是同一条——不然"探索"看着像没换。
  final shift = ordered.length <= 2 ? 0 : (ordered.length * 0.4).round();
  final rotated = <DigestItem>[
    ...ordered.sublist(shift),
    ...ordered.sublist(0, shift),
  ];

  return FeedBatch(
      items: rotated, pages: paginate(rotated), cached: batch.cached);
}

/// 分屏：整屏卡一条一屏；短的无图卡两条一屏，避免一页只有几行字。
///
/// “内容不足铺满一页”不应靠拉大字号解决。这里只对无图、标题和摘要
/// 视觉长度都比较短的条目合页；长文、带图和信息图仍然独占一屏，
/// 保证可读性。英文按半角宽度折算，避免同样字数下英文被误判成长文。
List<List<String>> paginate(List<DigestItem> items) {
  final pages = <List<String>>[];
  final pending = <String>[];

  double visualLength(String text) {
    var units = 0.0;
    for (final rune in text.runes) {
      units += rune <= 0x7F ? 0.55 : 1.0;
    }
    return units;
  }

  bool isShort(DigestItem item) {
    if (item.imageUrl.isNotEmpty) return false;
    final title =
        item.personalizedTitle.isEmpty ? item.title : item.personalizedTitle;
    return visualLength(title) + visualLength(item.summary) <= 200;
  }

  void flush() {
    if (pending.isEmpty) return;
    pages.add(List<String>.from(pending));
    pending.clear();
  }

  for (final item in items) {
    if (!isShort(item)) {
      flush();
      pages.add([item.articleId]);
      continue;
    }
    pending.add(item.articleId);
    if (pending.length == 2) flush();
  }
  flush();
  return pages;
}
