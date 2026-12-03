import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/digest_item.dart';
import '../theme.dart';

/// 一条内容卡片。
///
/// `compact = false`：一整屏，图片在上、信息在下。
/// `compact = true`：半屏，缩略图在左、文字在右，和后端 `layout` 对应。
class ArticleCard extends StatelessWidget {
  const ArticleCard({super.key, required this.item, this.onTap, this.compact = false});

  final DigestItem item;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: compact ? _buildCompact(context) : _buildFull(context),
    );
  }

  Widget _buildFull(BuildContext context) {
    final theme = Theme.of(context);
    final hasImage = item.imageUrl.isNotEmpty;

    return Padding(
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
              if (item.category.isNotEmpty)
                Text(item.category.toUpperCase(), style: theme.textTheme.labelSmall),
              if (item.category.isNotEmpty) const SizedBox(width: 10),
              Text(item.publishedLabel, style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 0.2, color: const Color(0xFF9A9A9A))),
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
              maxLines: hasImage ? 5 : 9,
              overflow: TextOverflow.ellipsis,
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
    );
  }

  /// 紧凑版：一屏两条时使用，同屏信息密度翻倍但仍然保留来源与时间。
  Widget _buildCompact(BuildContext context) {
    final theme = Theme.of(context);
    final hasImage = item.imageUrl.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (item.category.isNotEmpty)
                Text(item.category.toUpperCase(), style: theme.textTheme.labelSmall),
              if (item.category.isNotEmpty) const SizedBox(width: 10),
              Text(item.publishedLabel, style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 0.2, color: const Color(0xFF9A9A9A))),
              const Spacer(),
              _ReliabilityBadge(item: item),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      Text(
                        item.personalizedTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(fontSize: 19, height: 1.3),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.summary,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(fontSize: 13.5, height: 1.55),
                      ),
                      if (item.keywords.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        _KeywordRow(keywords: item.keywords),
                      ],
                      if (item.recommendationReason.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          '为什么值得读 · ${item.recommendationReason}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF8A8A8A)),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              item.sourceName,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(fontSize: 11.5),
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text('·', style: TextStyle(color: Color(0xFFBFBFBF))),
                          const SizedBox(width: 6),
                          Text('阅读原文', style: theme.textTheme.bodyMedium?.copyWith(fontSize: 11.5)),
                        ],
                      ),
                    ],
                  ),
                ),
                if (hasImage) ...[
                  const SizedBox(width: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: CachedNetworkImage(
                      imageUrl: item.imageUrl,
                      width: 92,
                      height: 92,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(width: 92, height: 92, color: const Color(0xFFEFEFEC)),
                      errorWidget: (_, __, ___) => Container(width: 92, height: 92, color: const Color(0xFFEFEFEC)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KeywordRow extends StatelessWidget {
  const _KeywordRow({required this.keywords});

  final List<String> keywords;

  @override
  Widget build(BuildContext context) {
    final shown = keywords.take(3).toList();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final word in shown)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F1EE),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(word, style: const TextStyle(fontSize: 11, color: Color(0xFF5A5A5A))),
          ),
      ],
    );
  }
}

class _ReliabilityBadge extends StatelessWidget {
  const _ReliabilityBadge({required this.item});

  final DigestItem item;

  @override
  Widget build(BuildContext context) {
    final color = item.reliabilityLevel.reliabilityColor;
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
