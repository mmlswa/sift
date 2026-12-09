import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/digest_item.dart';
import 'explore.dart';

/// 内置演示内容：不连后端、不调模型，直接读 assets/demo/feed.json。
///
/// 分屏规则和信息流一致：带图或长文独占一屏，短的无图条目两条合屏。
class LocalFeed {
  static const assetPath = 'assets/demo/feed.json';

  Future<FeedBatch> load() async {
    final raw = await rootBundle.loadString(assetPath);
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final list = (map['items'] as List).cast<Map<String, dynamic>>();

    final items = <DigestItem>[];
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
      items.add(DigestItem.demo(json, layout: hasImage ? 'full' : 'compact'));
    }

    return FeedBatch(items: items, pages: paginate(items), cached: true);
  }
}
