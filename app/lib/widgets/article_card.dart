import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/digest_item.dart';

/// 一条内容卡片，走杂志式排版：
/// 只有分类 / 来源 / 标题 / 摘要 / 关键词，不放时间、可信度、推荐理由和按钮，
/// 层级全靠字号、字重、字距和两条细分隔线建立。
///
/// `compact = false`：一整屏；`compact = true`：半屏（同屏两条时）。
class ArticleCard extends StatelessWidget {
  const ArticleCard({
    super.key,
    required this.item,
    this.onTap,
    this.compact = false,
    this.ordinal = 0,
  });

  final DigestItem item;
  final VoidCallback? onTap;
  final bool compact;
  final int ordinal;

  static const _ink = Color(0xFF101010);
  static const _body = Color(0xFF4A4A4A);
  static const _meta = Color(0xFF8E8E8E);
  static const _hair = Color(0xFFE7E4DE);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: compact ? _buildCompact() : _buildFull(),
    );
  }

  Widget _buildFull() {
    final hasImage = item.imageUrl.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 14, 28, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _MetaLine(item: item, trailing: ordinal > 0 ? _no : null),
          const SizedBox(height: 14),
          Container(height: 1, color: _hair),
          SizedBox(height: hasImage ? 18 : 26),
          if (hasImage)
            Expanded(
              flex: 6,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: CachedNetworkImage(
                  imageUrl: item.imageUrl,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  placeholder: (_, __) => Container(color: const Color(0xFFEFEDE8)),
                  errorWidget: (_, __, ___) => Container(color: const Color(0xFFEFEDE8)),
                ),
              ),
            )
          else
            const Spacer(flex: 2),
          SizedBox(height: hasImage ? 26 : 10),
          Text(
            item.personalizedTitle,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 31,
              height: 1.18,
              letterSpacing: -0.9,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(height: 16),
          Container(width: 26, height: 2, color: _ink),
          const SizedBox(height: 14),
          Flexible(
            flex: hasImage ? 3 : 6,
            child: Text(
              item.summary,
              maxLines: hasImage ? 5 : 9,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, height: 1.95, color: _body),
            ),
          ),
          if (item.keywords.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              item.keywords.take(3).join(' / '),
              style: const TextStyle(fontSize: 11, letterSpacing: 1.2, color: _meta),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCompact() {
    final hasImage = item.imageUrl.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 18, 28, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _MetaLine(item: item, trailing: ordinal > 0 ? _no : null),
          const SizedBox(height: 12),
          Container(height: 1, color: _hair),
          const SizedBox(height: 14),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.personalizedTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 22,
                          height: 1.34,
                          letterSpacing: -0.4,
                          fontWeight: FontWeight.w700,
                          color: _ink,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        item.summary,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, height: 1.85, color: _body),
                      ),
                      const Spacer(),
                      if (item.keywords.isNotEmpty)
                        Text(
                          item.keywords.take(3).join(' / '),
                          style: const TextStyle(fontSize: 10.5, letterSpacing: 1.1, color: _meta),
                        ),
                    ],
                  ),
                ),
                if (hasImage) ...[
                  const SizedBox(width: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: CachedNetworkImage(
                      imageUrl: item.imageUrl,
                      width: 84,
                      height: 84,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(width: 84, height: 84, color: const Color(0xFFEFEDE8)),
                      errorWidget: (_, __, ___) => Container(width: 84, height: 84, color: const Color(0xFFEFEDE8)),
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

  String get _no => 'No.${ordinal.toString().padLeft(2, '0')}';
}

/// 卡片顶部一行：左边分类，右边序号。
class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.item, this.trailing});

  final DigestItem item;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          item.category.isEmpty ? 'SIFT' : item.category.toUpperCase(),
          style: const TextStyle(
            fontSize: 10.5,
            height: 1.2,
            letterSpacing: 2.6,
            fontWeight: FontWeight.w700,
            color: ArticleCard._ink,
          ),
        ),
        if (item.sourceName.isNotEmpty) ...[
          const SizedBox(width: 8),
          Text(
            '·',
            style: const TextStyle(fontSize: 10.5, color: Color(0xFFC2C2C2)),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              item.sourceName,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5, letterSpacing: 0.4, color: ArticleCard._meta),
            ),
          ),
        ],
        const Spacer(),
        if (trailing != null)
          Text(
            trailing!,
            style: const TextStyle(fontSize: 10.5, letterSpacing: 1.6, color: ArticleCard._meta),
          ),
      ],
    );
  }
}
