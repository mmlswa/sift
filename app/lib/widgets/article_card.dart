import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/digest_item.dart';
import '../theme.dart';

/// 一条内容 = 一整屏。图片在上，信息在下，字级克制。
class ArticleCard extends StatelessWidget {
  const ArticleCard({super.key, required this.item, this.onTap});

  final DigestItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasImage = item.imageUrl.isNotEmpty;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasImage)
              Expanded(
                flex: 5,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: CachedNetworkImage(
                    imageUrl: item.imageUrl,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    placeholder: (_, __) => Container(color: const Color(0xFFEFEFEC)),
                    errorWidget: (_, __, ___) => Container(color: const Color(0xFFEFEFEC)),
                  ),
                ),
              )
            else
              const Spacer(flex: 2),
            SizedBox(height: hasImage ? 20 : 8),
            Row(
              children: [
                if (item.category.isNotEmpty) ...[
                  Text(item.category.toUpperCase(), style: theme.textTheme.labelSmall),
                  const SizedBox(width: 10),
                ],
                Text(
                  item.publishedLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    letterSpacing: 0.2,
                    color: const Color(0xFF9A9A9A),
                  ),
                ),
                const Spacer(),
                _ReliabilityBadge(item: item),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              item.personalizedTitle,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.displaySmall?.copyWith(fontSize: 27),
            ),
            const SizedBox(height: 12),
            Flexible(
              flex: hasImage ? 3 : 6,
              child: Text(
                item.summary,
                overflow: TextOverflow.fade,
                style: theme.textTheme.bodyLarge,
              ),
            ),
            if (item.recommendationReason.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F1EE),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '为什么值得读 · ${item.recommendationReason}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12.5),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Flexible(
                  child: Text(
                    item.sourceName,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12),
                  ),
                ),
                const SizedBox(width: 8),
                const Text('·', style: TextStyle(color: Color(0xFFBFBFBF))),
                const SizedBox(width: 8),
                Text('阅读原文', style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReliabilityBadge extends StatelessWidget {
  const _ReliabilityBadge({required this.item});

  final DigestItem item;

  @override
  Widget build(BuildContext context) {
    final color = reliabilityColor(item.reliabilityLevel);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          item.reliabilityLabel,
          style: TextStyle(fontSize: 11, color: color, letterSpacing: 0.3),
        ),
      ],
    );
  }
}
