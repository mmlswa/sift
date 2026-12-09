import '../models/digest_item.dart';
import 'article_layout.dart';

/// 首页卡片的三种版式。只决定“怎么排”，不改变内容顺序。
enum FeedCardVariant { lead, standard, brief }

/// 连续流里的一行：一张 Lead / Standard / Brief。
///
/// 这里保留 items 列表，是为了以后在平板宽度上扩展同排双卡；手机端
/// 0.8 固定单列，避免一屏塞进太多内容。
class FeedSlot {
  const FeedSlot({required this.items, required this.variant});

  final List<DigestItem> items;
  final FeedCardVariant variant;

  DigestItem get primary => items.first;
  bool get isPair => items.length > 1;
}

/// 把扁平的推荐列表切成连续的版式行。
///
/// 规则刻意保持简单、可测试：
/// - 第一个适合大图的条目做 Lead，之后每 6–8 个条目再给一次机会；
/// - 没有图/图太小 -> Brief；其余有图条目 -> Standard；
/// - 不为了凑封面或凑对子改变原顺序，也不把长文硬塞进 Brief。
class FeedLayout {
  FeedLayout._();

  static const int leadMinGap = 6;

  static List<FeedSlot> slots(List<DigestItem> items) {
    if (items.isEmpty) return const [];

    final slots = <FeedSlot>[];
    var sinceLead = 0;
    var index = 0;

    while (index < items.length) {
      final item = items[index];
      final canLead = _canLead(item) &&
          (slots.isEmpty || sinceLead >= leadMinGap);

      if (canLead) {
        slots.add(FeedSlot(items: [item], variant: FeedCardVariant.lead));
        sinceLead = 0;
        index++;
        continue;
      }

      if (_isBrief(item)) {
        slots.add(FeedSlot(items: [item], variant: FeedCardVariant.brief));
      } else {
        slots.add(FeedSlot(items: [item], variant: FeedCardVariant.standard));
      }
      sinceLead++;
      index++;
    }

    return slots;
  }

  static bool _isBrief(DigestItem item) {
    if (item.imageUrl.isEmpty) return true;
    final mode = ArticleImageLayout.modeFor(
      item,
      compact: false,
      width: item.imageWidth,
      height: item.imageHeight,
    );
    return mode == ArticleImageMode.none;
  }

  static bool _canLead(DigestItem item) {
    if (item.imageUrl.isEmpty) return false;
    final mode = ArticleImageLayout.modeFor(
      item,
      compact: false,
      width: item.imageWidth,
      height: item.imageHeight,
    );
    if (mode != ArticleImageMode.top) return false;

    // 竖图、极端宽图和未知尺寸的图不抢 Lead；让 Standard 的侧图处理。
    final aspect = item.imageAspect;
    if (aspect == null) return true;
    return aspect >= 1.1 && aspect <= 2.8;
  }
}
