import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/digest_item.dart';

/// 内置演示内容：不连后端、不调模型，直接读 assets/demo/feed.json。
///
/// 分屏规则和后端保持一致：有配图走整屏，无配图的短条目两条合并一屏，
/// 这样既能看到整屏卡，也能看到双条版面。
class LocalFeed {
  static const assetPath = 'assets/demo/feed.json';

  Future<FeedBatch> load() async {
    final raw = await rootBundle.loadString(assetPath);
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final list = (map['items'] as List).cast<Map<String, dynamic>>();

    final items = <DigestItem>[];
    final pages = <List<String>>[];
    final pending = <String>[];

    for (final json in list) {
      // 卡片上要能看出这条在讲什么，摘要取正文前两段，控制在一屏内。
      final body = ((json['body'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList();
      if (body.length >= 2) {
        final merged = '${body[0]} ${body[1]}';
        json['summary'] =
            merged.length > 180 ? '${merged.substring(0, 180)}…' : merged;
      }
      final hasImage = ((json['image'] ?? '') as String).isNotEmpty;
      final item = DigestItem.demo(json, layout: hasImage ? 'full' : 'compact');
      items.add(item);

      if (hasImage) {
        if (pending.isNotEmpty) {
          pages.add(List<String>.from(pending));
          pending.clear();
        }
        pages.add([item.articleId]);
      } else {
        pending.add(item.articleId);
        if (pending.length == 2) {
          pages.add(List<String>.from(pending));
          pending.clear();
        }
      }
    }
    if (pending.isNotEmpty) pages.add(List<String>.from(pending));

    return FeedBatch(items: items, pages: pages, cached: true);
  }
}
