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

/// 分屏：一条一屏。有图整屏铺图，没图用关键词封面撑满，不留空白。
List<List<String>> paginate(List<DigestItem> items) {
  return items.map((item) => <String>[item.articleId]).toList();
}
