import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../models/feed_image.dart';

/// 图片提取器。
///
/// RSS/Atom 里的图片字段非常不统一：media:content、media:thumbnail、
/// enclosure、正文里的 <img>、Open Graph、Twitter Card 都可能出现。
/// 这里先从条目本身找，找不到再按需抓一次原文页的 og:image，避免为了
/// 一条没有图的文章把整页正文都下载回来。
class ImageExtractor {
  ImageExtractor._();

  static final ImageExtractor instance = ImageExtractor._();

  static const _userAgent = 'Sift/0.7.2 (image extractor)';
  static const _maxPageBytes = 300000;

  final _coverCache = <String, FeedImage>{};

  /// 抓原文页的封面图；失败、超时或没有合适图片时返回空字符串。
  Future<String> fetchCover(String articleUrl) async =>
      (await fetchCoverImage(articleUrl))?.url ?? '';

  /// 抓原文页封面并保留尺寸。尺寸来自 og:image:width / height；
  /// 没有声明时 width/height 为 0，卡片会按未知尺寸处理。
  Future<FeedImage?> fetchCoverImage(String articleUrl) async {
    final cacheKey = articleUrl.trim();
    final cached = _coverCache[cacheKey];
    if (cached != null) return cached;
    final uri = Uri.tryParse(cacheKey);
    if (uri == null || !uri.hasScheme) return null;
    final client = http.Client();
    try {
      final request = http.Request('GET', uri)
        ..headers.addAll({
          'User-Agent': _userAgent,
          'Accept': 'text/html,application/xhtml+xml',
          'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.8',
        });
      final response =
          await client.send(request).timeout(const Duration(seconds: 5));
      if (response.statusCode < 200 || response.statusCode >= 300) return null;

      final bytes = <int>[];
      await for (final chunk
          in response.stream.timeout(const Duration(seconds: 3))) {
        final remain = _maxPageBytes - bytes.length;
        if (remain <= 0) break;
        bytes.addAll(chunk.take(remain));
        if (bytes.length >= _maxPageBytes) break;
      }
      final html = utf8.decode(bytes, allowMalformed: true);
      final cover = pickFromHtml(html, cacheKey);
      if (cover != null) _coverCache[cacheKey] = cover;
      return cover;
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  /// 从 RSS/Atom 的单个 item/entry 块里找图。
  static String fromFeedBlock(String block, String articleUrl) =>
      pickFromFeedBlock(block, articleUrl)?.url ?? '';

  /// 和 [fromFeedBlock] 一样，但把图片声明的宽高一起带出来。
  static FeedImage? pickFromFeedBlock(String block, String articleUrl) {
    final candidates = <_ImageCandidate>[];

    for (final match in RegExp(
      r'<(?:media:content|media:thumbnail)\b[^>]*>',
      caseSensitive: false,
    ).allMatches(block)) {
      final attrs = _attributes(match.group(0)!);
      _add(
        candidates,
        attrs['url'] ?? attrs['href'] ?? '',
        articleUrl,
        width: _int(attrs['width']),
        height: _int(attrs['height']),
        type: attrs['type'],
        priority: 4,
      );
    }

    for (final match in RegExp(
      r'<enclosure\b[^>]*>',
      caseSensitive: false,
    ).allMatches(block)) {
      final attrs = _attributes(match.group(0)!);
      _add(
        candidates,
        attrs['url'] ?? attrs['href'] ?? '',
        articleUrl,
        width: _int(attrs['width']),
        height: _int(attrs['height']),
        type: attrs['type'],
        priority: 3,
      );
    }

    // Atom 常用 <link rel="enclosure" type="image/jpeg" href="..."/>。
    for (final match in RegExp(
      r'<link\b[^>]*>',
      caseSensitive: false,
    ).allMatches(block)) {
      final attrs = _attributes(match.group(0)!);
      if ((attrs['rel'] ?? '').toLowerCase() != 'enclosure') continue;
      _add(
        candidates,
        attrs['href'] ?? attrs['url'] ?? '',
        articleUrl,
        type: attrs['type'],
        priority: 3,
      );
    }

    final news = RegExp(
      r'<News:Image\b[^>]*>(.*?)</News:Image>',
      dotAll: true,
      caseSensitive: false,
    ).firstMatch(block);
    if (news != null) {
      final attrs = _attributes(
          RegExp(r'<News:Image\b[^>]*>', caseSensitive: false)
                  .firstMatch(block)
                  ?.group(0) ??
              '');
      final raw = _stripTags(news.group(1) ?? '');
      _add(
        candidates,
        raw.isNotEmpty ? raw : (attrs['url'] ?? ''),
        articleUrl,
        priority: 4,
      );
    }

    final imageTag = RegExp(
      r'<image\b[^>]*>\s*<url>(.*?)</url>',
      dotAll: true,
      caseSensitive: false,
    ).firstMatch(block);
    if (imageTag != null) {
      _add(
        candidates,
        _stripTags(imageTag.group(1) ?? ''),
        articleUrl,
        priority: 2,
      );
    }

    // 正文 HTML 经常被转义后塞进 description/content:encoded。
    final decoded = _decodeEntities(block);
    for (final match in RegExp(
      r'<img\b[^>]*>',
      caseSensitive: false,
    ).allMatches(decoded)) {
      final attrs = _attributes(match.group(0)!);
      _add(
        candidates,
        attrs['src'] ??
            attrs['data-src'] ??
            attrs['data-original'] ??
            attrs['data-lazy-src'] ??
            '',
        articleUrl,
        width: _int(attrs['width']),
        height: _int(attrs['height']),
        priority: 1,
      );
      final srcset = attrs['srcset'] ?? attrs['data-srcset'];
      if (srcset != null && srcset.isNotEmpty) {
        _add(
          candidates,
          _bestSrcset(srcset),
          articleUrl,
          priority: 2,
        );
      }
    }

    for (final match in RegExp(
      r'<picture\b[^>]*>(.*?)</picture>',
      dotAll: true,
      caseSensitive: false,
    ).allMatches(decoded)) {
      final picture = match.group(1) ?? '';
      for (final source in RegExp(
        r'<source\b[^>]*>',
        caseSensitive: false,
      ).allMatches(picture)) {
        final attrs = _attributes(source.group(0)!);
        final srcset = attrs['srcset'] ?? attrs['data-srcset'];
        if (srcset != null && srcset.isNotEmpty) {
          _add(
            candidates,
            _bestSrcset(srcset),
            articleUrl,
            priority: 2,
          );
        }
      }
    }

    return _best(candidates)?.toFeedImage();
  }

  /// 从原文 HTML 里找封面图，Open Graph 优先，其次是正文大图。
  static String fromHtml(String html, String baseUrl) =>
      pickFromHtml(html, baseUrl)?.url ?? '';

  /// 和 [fromHtml] 一样，但保留 Open Graph 声明的图片尺寸。
  static FeedImage? pickFromHtml(String html, String baseUrl) {
    final text = _decodeEntities(html);
    final candidates = <_ImageCandidate>[];
    var ogImage = '';
    var ogWidth = 0;
    var ogHeight = 0;

    for (final match in RegExp(
      r'<meta\b[^>]*>',
      caseSensitive: false,
    ).allMatches(text)) {
      final attrs = _attributes(match.group(0)!);
      final key =
          (attrs['property'] ?? attrs['name'] ?? attrs['itemprop'] ?? '')
              .toLowerCase();
      if (key == 'og:image:width' || key == 'twitter:image:width') {
        ogWidth = _int(attrs['content'] ?? attrs['value']) ?? ogWidth;
        continue;
      }
      if (key == 'og:image:height' || key == 'twitter:image:height') {
        ogHeight = _int(attrs['content'] ?? attrs['value']) ?? ogHeight;
        continue;
      }
      if (key != 'og:image' &&
          key != 'og:image:url' &&
          key != 'og:image:secure_url' &&
          key != 'twitter:image' &&
          key != 'twitter:image:src' &&
          key != 'image') {
        continue;
      }
      final content = attrs['content'] ?? '';
      if (key.startsWith('og:') && ogImage.isEmpty) ogImage = content;
      final priority =
          key.startsWith('og:') || key.startsWith('twitter:') ? 6 : 3;
      _add(
        candidates,
        content,
        baseUrl,
        width: _int(attrs['width']),
        height: _int(attrs['height']),
        priority: priority,
      );
    }

    // og:image 和 og:image:width / height 常被拆成多个 meta 标签。
    // 补一条带尺寸的候选，让卡片能按真实比例排版。
    if (ogImage.isNotEmpty && (ogWidth > 0 || ogHeight > 0)) {
      _add(
        candidates,
        ogImage,
        baseUrl,
        width: ogWidth > 0 ? ogWidth : null,
        height: ogHeight > 0 ? ogHeight : null,
        priority: 7,
      );
    }

    for (final match in RegExp(
      r'<link\b[^>]*>',
      caseSensitive: false,
    ).allMatches(text)) {
      final attrs = _attributes(match.group(0)!);
      if ((attrs['rel'] ?? '').toLowerCase().contains('image_src')) {
        _add(
          candidates,
          attrs['href'] ?? '',
          baseUrl,
          priority: 5,
        );
      }
    }

    for (final match in RegExp(
      r'"image"\s*:\s*"([^"]+)"',
      caseSensitive: false,
    ).allMatches(text)) {
      _add(
        candidates,
        match.group(1) ?? '',
        baseUrl,
        priority: 2,
      );
    }

    for (final match in RegExp(
      r'<img\b[^>]*>',
      caseSensitive: false,
    ).allMatches(text)) {
      final attrs = _attributes(match.group(0)!);
      _add(
        candidates,
        attrs['src'] ??
            attrs['data-src'] ??
            attrs['data-original'] ??
            attrs['data-lazy-src'] ??
            '',
        baseUrl,
        width: _int(attrs['width']),
        height: _int(attrs['height']),
        priority: 1,
      );
      final srcset = attrs['srcset'] ?? attrs['data-srcset'];
      if (srcset != null && srcset.isNotEmpty) {
        _add(
          candidates,
          _bestSrcset(srcset),
          baseUrl,
          priority: 2,
        );
      }
    }

    for (final match in RegExp(
      r'<picture\b[^>]*>(.*?)</picture>',
      dotAll: true,
      caseSensitive: false,
    ).allMatches(text)) {
      final picture = match.group(1) ?? '';
      for (final source in RegExp(
        r'<source\b[^>]*>',
        caseSensitive: false,
      ).allMatches(picture)) {
        final attrs = _attributes(source.group(0)!);
        final srcset = attrs['srcset'] ?? attrs['data-srcset'];
        if (srcset != null && srcset.isNotEmpty) {
          _add(
            candidates,
            _bestSrcset(srcset),
            baseUrl,
            priority: 4,
          );
        }
      }
    }

    return _best(candidates)?.toFeedImage();
  }

  /// 解析相对地址、协议相对地址和 HTML 实体。
  static String resolveUrl(String baseUrl, String raw) {
    var value = _decodeEntities(raw.trim());
    if (value.isEmpty) return '';
    if (value.startsWith('data:')) return '';
    // 本地演示素材直接交给 Image.asset，不要拼成 http 地址。
    if (value.startsWith('assets/')) return value;
    if (value.startsWith('//')) {
      final baseScheme = Uri.tryParse(baseUrl.trim())?.scheme;
      value = '${baseScheme == 'http' ? 'http' : 'https'}:$value';
    }
    var parsed = Uri.tryParse(value);
    if (parsed == null) return '';

    if (!parsed.hasScheme) {
      final base = Uri.tryParse(baseUrl.trim());
      if (base == null) return '';
      parsed = base.resolveUri(parsed);
    }
    if (!parsed.hasScheme || parsed.host.isEmpty) return '';
    // 保留原文的 http 图片地址：不少中文站点图床还没上 https，
    // 强行替换会让原本可用的封面直接加载失败。
    return parsed.toString();
  }

  static void _add(
    List<_ImageCandidate> out,
    String raw,
    String baseUrl, {
    int? width,
    int? height,
    String? type,
    required int priority,
  }) {
    final url = resolveUrl(baseUrl, raw);
    if (url.isEmpty) return;
    if (priority < 5 && !_looksLikeImage(url, type)) return;
    final w = width ?? 0;
    final h = height ?? 0;
    if (w > 0 && w < 80) return;
    if (h > 0 && h < 60) return;
    out.add(_ImageCandidate(
      url: url,
      width: w,
      height: h,
      priority: priority,
      type: type ?? '',
    ));
  }

  static _ImageCandidate? _best(List<_ImageCandidate> candidates) {
    if (candidates.isEmpty) return null;
    final valid = candidates.where((e) {
      final lower = e.url.toLowerCase();
      if (lower.contains('spacer') ||
          lower.contains('pixel') ||
          lower.contains('1x1') ||
          lower.endsWith('.svg')) {
        return false;
      }
      if (_isDecorative(e.url)) return false;
      return true;
    }).toList();
    if (valid.isEmpty) return null;
    valid.sort((a, b) => b.score.compareTo(a.score));
    return valid.first;
  }

  static bool _isDecorative(String url) {
    final lower = url.toLowerCase();
    return lower.contains('logo') ||
        lower.contains('/icon') ||
        lower.contains('icon.') ||
        lower.contains('avatar') ||
        lower.contains('sprite') ||
        lower.contains('tkrss') ||
        lower.contains('qrcode') ||
        lower.contains('/qr') ||
        lower.contains('qr_') ||
        lower.contains('blank.gif') ||
        lower.contains('transparent.');
  }

  static bool _looksLikeImage(String url, String? type) {
    if (type != null && type.trim().isNotEmpty) {
      return type.toLowerCase().startsWith('image/');
    }
    final lower = url.toLowerCase();
    if (lower.endsWith('.svg') || lower.startsWith('data:')) return false;
    if (lower.endsWith('.mp3') ||
        lower.endsWith('.m4a') ||
        lower.endsWith('.mp4') ||
        lower.endsWith('.webm') ||
        lower.endsWith('.pdf')) {
      return false;
    }
    if (lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.avif') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.bmp')) {
      return true;
    }
    // 很多 CDN 地址没有扩展名，但会带 image/photo/cover 之类的路径。
    // 其余未知地址按图片处理，最终由尺寸和优先级排序兜底。
    return true;
  }

  static int? _int(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return int.tryParse(raw.replaceAll(RegExp(r'[^0-9]'), ''));
  }

  static String _bestSrcset(String srcset) {
    var bestUrl = '';
    var bestWidth = -1;
    for (final part in srcset.split(',')) {
      final bits = part.trim().split(RegExp(r'\s+'));
      if (bits.isEmpty || bits.first.isEmpty) continue;
      final widthMatch = RegExp(r'(\d+)w').firstMatch(part);
      final width = widthMatch == null
          ? (bits.length > 1 ? _int(bits[1]) ?? 0 : 0)
          : _int(widthMatch.group(1)) ?? 0;
      if (width > bestWidth) {
        bestWidth = width;
        bestUrl = bits.first;
      }
    }
    return bestUrl;
  }

  static Map<String, String> _attributes(String tag) {
    final out = <String, String>{};
    final re = RegExp(
      r'''([A-Za-z_:][\w:.-]*)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))''',
    );
    for (final match in re.allMatches(tag)) {
      final key = match.group(1)!.toLowerCase();
      final value = match.group(2) ?? match.group(3) ?? match.group(4) ?? '';
      out[key] = value;
    }
    return out;
  }

  static String _stripTags(String text) =>
      text.replaceAll(RegExp(r'<[^>]+>'), ' ').trim();

  static String _decodeEntities(String text) {
    return text
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&nbsp;', ' ');
  }
}

class _ImageCandidate {
  const _ImageCandidate({
    required this.url,
    required this.width,
    required this.height,
    required this.priority,
    required this.type,
  });

  final String url;
  final int width;
  final int height;
  final int priority;
  final String type;

  FeedImage toFeedImage() => FeedImage(url: url, width: width, height: height);

  double get score {
    final area =
        min(width <= 0 ? 1 : width, 4000) * min(height <= 0 ? 1 : height, 4000);
    return priority * 1000000 + area.toDouble();
  }
}
