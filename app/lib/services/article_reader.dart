import 'dart:convert';

import 'package:http/http.dart' as http;

/// 站内阅读的轻量正文抽取。
///
/// 模型只给摘要时，阅读页会尝试抓一次原文，把 `<p>` 段落拼成正文。
/// 不追求 Readability 那么完整，但足够让大多数新闻页在站内读完；
/// 抓不到就安静回退到摘要，不阻塞阅读。
class ArticleReader {
  ArticleReader._();

  static final ArticleReader instance = ArticleReader._();

  final Map<String, List<String>> _cache = {};

  Future<List<String>> fetch(String url) async {
    if (url.isEmpty) return const [];
    final cached = _cache[url];
    if (cached != null) return cached;

    try {
      final response = await http.get(
        Uri.parse(url),
        headers: const {
          'User-Agent':
              'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0 Mobile Safari/537.36',
          'Accept': 'text/html,application/xhtml+xml',
          'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.6',
        },
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return const [];
      }
      final paragraphs = _extract(_decode(response));
      if (paragraphs.isNotEmpty) _cache[url] = paragraphs;
      return paragraphs;
    } catch (_) {
      return const [];
    }
  }

  String _decode(http.Response response) {
    final bytes = response.bodyBytes;
    final head = latin1
        .decode(bytes.take(2048).toList(), allowInvalid: true)
        .toLowerCase();
    final charset =
        RegExp(r'''charset\s*=\s*["']?([\w-]+)''').firstMatch(head)?.group(1);
    // GBK 页面没有内置解码器，按 UTF-8 容错处理；乱码时直接回退摘要。
    if (charset != null &&
        (charset.contains('gbk') || charset.contains('gb2312'))) {
      return utf8.decode(bytes, allowMalformed: true);
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  List<String> _extract(String html) {
    var source = html.replaceAll(RegExp(r'<!--[\s\S]*?-->'), '').replaceAll(
          RegExp(
              r'<(script|style|noscript|svg|iframe|form|nav|footer)\b[^>]*>[\s\S]*?</\1>',
              caseSensitive: false),
          '',
        );

    final article =
        RegExp(r'<article\b[^>]*>([\s\S]*?)</article>', caseSensitive: false)
            .firstMatch(source)
            ?.group(1);
    if (article != null && article.length > 500) source = article;

    final paragraphs = <String>[];
    final seen = <String>{};
    for (final match
        in RegExp(r'<p\b[^>]*>([\s\S]*?)</p>', caseSensitive: false)
            .allMatches(source)) {
      final text = _text(match.group(1) ?? '');
      if (text.length < 20) continue;
      if (_skip(text)) continue;
      if (!seen.add(text)) continue;
      paragraphs.add(text);
      if (paragraphs.length >= 40) break;
    }

    final total = paragraphs.fold<int>(0, (sum, p) => sum + p.length);
    return total >= 40 ? paragraphs : const [];
  }

  String _text(String raw) {
    var text = raw
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&ldquo;', '“')
        .replaceAll('&rdquo;', '”')
        .replaceAll('&hellip;', '…')
        .replaceAll('&mdash;', '—');
    text = text.replaceAllMapped(
      RegExp(r'&#(x?[0-9a-fA-F]+);'),
      (m) {
        final value = m.group(1)!;
        final code = value.startsWith('x') || value.startsWith('X')
            ? int.tryParse(value.substring(1), radix: 16)
            : int.tryParse(value);
        return code == null ? '' : String.fromCharCode(code);
      },
    );
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  bool _skip(String text) {
    const markers = [
      '责任编辑',
      '原标题',
      '点击查看',
      '扫码',
      '关注我们',
      '版权声明',
      '免责声明',
      '登录后',
      '注册后',
      '下载客户端',
      '更多精彩',
      '广告',
      '相关阅读',
      '上一篇',
      '下一篇',
    ];
    return markers.any(text.contains);
  }
}
