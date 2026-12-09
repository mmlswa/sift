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

/// 分屏：整屏卡一条一屏；约 30% 的页面放两条，减少短内容页的空白。
///
/// 不强行把不相关或读不完的内容塞在一起：
/// - 两条都带图时只在标题/摘要都短的情况下合页；
/// - 长文、极端长图或低清小图不参与合页；
/// - 先按视觉长度做预算，英文按半角宽度折算；
/// - 目标双条页比例约 30%，不是每页都两卡。
const double kTwoCardPageRatio = 0.30;

List<List<String>> paginate(List<DigestItem> items) {
  final pages = <List<String>>[];
  if (items.isEmpty) return pages;

  var pairsLeft = _targetPairs(items.length);

  double visualLength(String text) {
    var units = 0.0;
    for (final rune in text.runes) {
      units += rune <= 0x7F ? 0.55 : 1.0;
    }
    return units;
  }

  double itemLength(DigestItem item) {
    final title =
        item.personalizedTitle.isEmpty ? item.title : item.personalizedTitle;
    return visualLength(title) + visualLength(item.summary);
  }

  bool isTextShort(DigestItem item) {
    final title =
        item.personalizedTitle.isEmpty ? item.title : item.personalizedTitle;
    return item.imageUrl.isEmpty &&
        visualLength(title) <= 48 &&
        itemLength(item) <= 240;
  }

  bool isCompactFit(DigestItem item) {
    if (item.isTinyImage || item.isLongImage) return false;
    if (item.imageUrl.isEmpty) {
      final title =
          item.personalizedTitle.isEmpty ? item.title : item.personalizedTitle;
      return visualLength(title) <= 60 && itemLength(item) <= 260;
    }
    // 宽高比未知的图保守地按可用图处理；极端宽图在双卡侧图里读不清。
    final aspect = item.imageAspect;
    return aspect == null || (aspect >= 0.45 && aspect <= 2.8);
  }

  bool canPair(DigestItem a, DigestItem b) {
    if (!isCompactFit(a) || !isCompactFit(b)) return false;
    final aHasImage = a.imageUrl.isNotEmpty;
    final bHasImage = b.imageUrl.isNotEmpty;
    if (aHasImage && bHasImage) {
      // 两张图也可以合页，但必须都是短标题/短摘要，闭眼堆两张长卡会读不完。
      return itemLength(a) + itemLength(b) <= 340;
    }
    final aShort = isTextShort(a);
    final bShort = isTextShort(b);
    if (aShort && bShort) {
      return itemLength(a) + itemLength(b) <= 440;
    }
    // 一条短文 + 一条带图时，总文字量也要留得住；否则两张卡都会挤。
    return (aShort || bShort) && itemLength(a) + itemLength(b) <= 380;
  }

  // 先补最空的页面：两条短无图 > 一条短无图 + 一条图 > 两张图。
  // 否则按顺序贪心会把预算花在开头的图上，后面只剩一条短无图独占整页。
  int pairPriority(DigestItem a, DigestItem b) {
    final aHasImage = a.imageUrl.isNotEmpty;
    final bHasImage = b.imageUrl.isNotEmpty;
    if (!aHasImage && !bHasImage) {
      return isTextShort(a) && isTextShort(b) ? 0 : 1;
    }
    if (aHasImage && bHasImage) return 3;
    return 2;
  }

  final candidates = <({int index, int priority})>[];
  for (var i = 0; i + 1 < items.length; i++) {
    if (canPair(items[i], items[i + 1])) {
      candidates
          .add((index: i, priority: pairPriority(items[i], items[i + 1])));
    }
  }
  candidates.sort((a, b) {
    final byPriority = a.priority.compareTo(b.priority);
    return byPriority != 0 ? byPriority : a.index.compareTo(b.index);
  });

  final paired = <int>{};
  for (final candidate in candidates) {
    if (pairsLeft == 0) break;
    if (paired.contains(candidate.index) ||
        paired.contains(candidate.index + 1)) {
      continue;
    }
    paired
      ..add(candidate.index)
      ..add(candidate.index + 1);
    pairsLeft--;
  }

  var i = 0;
  while (i < items.length) {
    if (paired.contains(i) && i + 1 < items.length) {
      pages.add([items[i].articleId, items[i + 1].articleId]);
      i += 2;
    } else {
      pages.add([items[i].articleId]);
      i++;
    }
  }
  return pages;
}

/// 解 pairs / (n - pairs) = 0.30，四舍五入后作为双条页预算。
/// 3 条内容也给一次合页机会；2 条以下不强行凑两卡。
int _targetPairs(int itemCount) {
  if (itemCount < 3) return 0;
  final pairs =
      (itemCount * kTwoCardPageRatio / (1 + kTwoCardPageRatio)).round();
  return pairs.clamp(1, itemCount ~/ 2);
}
