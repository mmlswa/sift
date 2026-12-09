import 'dart:math';

/// URL 与标题层面的去重。
///
/// 同一事件经常被十几家源同时转载，标题只差几个字。只按 URL 去重会把
/// 整屏变成同一件事，所以这里再加一层标题相似度：中文按字符二元组，
/// 英文按词集合，取较高值。纯本地计算，不调模型。
class Dedupe {
  Dedupe._();

  static const _tracking = <String>{
    'utm_source',
    'utm_medium',
    'utm_campaign',
    'utm_term',
    'utm_content',
    'utm_id',
    'fbclid',
    'gclid',
    'spm',
    'ref',
    'ref_src',
    'share_token',
    'from',
    'source',
  };

  /// 去掉追踪参数、www、锚点和尾斜杠，保留可能影响内容的 query。
  static String normalizeUrl(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return '';
    final parsed = Uri.tryParse(text);
    if (parsed == null || parsed.host.isEmpty) return text;

    // 有些聚合源把真实地址放在 ?url= 里。
    final nested = parsed.queryParameters['url'];
    if (nested != null && nested.startsWith('http')) {
      return normalizeUrl(nested);
    }

    var host = parsed.host.toLowerCase();
    if (host.startsWith('www.')) host = host.substring(4);

    final query = <String, String>{};
    parsed.queryParameters.forEach((key, value) {
      if (!_tracking.contains(key.toLowerCase())) query[key] = value;
    });
    final keys = query.keys.toList()..sort();
    final normalizedQuery =
        keys.map((k) => '$k=${Uri.encodeQueryComponent(query[k]!)}').join('&');

    var path = parsed.path;
    while (path.length > 1 && path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    return Uri(
      scheme: 'https',
      host: host,
      port: parsed.hasPort ? parsed.port : null,
      path: path.isEmpty ? '/' : path,
      query: normalizedQuery.isEmpty ? null : normalizedQuery,
    ).toString();
  }

  static String normalizeTitle(String raw) {
    var text = raw.toLowerCase().trim();
    // 去掉「【快讯】」「[独家]」这类前缀，它们不参与语义。
    text = text.replaceFirst(RegExp(r'^[\[【][^\]】]{1,16}[\]】]\s*'), '');
    text = text.replaceAll(RegExp(r'[^\u4e00-\u9fa5a-z0-9]+'), '');
    return text;
  }

  /// 去掉标题尾部的站点名、栏目名或短标签。只在分隔符前的正文足够长、
  /// 尾部足够短时生效，避免把「OpenAI - The inside story」这种副标题误删。
  static String baseTitle(String raw) {
    var text = raw.toLowerCase().trim();
    final separators = [
      RegExp(r'\s+[|｜]\s+'),
      RegExp(r'\s+[-–—]\s+'),
      RegExp(r'\s+[·•]\s+'),
      RegExp(r'\s+[_]\s+'),
    ];
    for (final separator in separators) {
      final match = separator.firstMatch(text);
      if (match == null) continue;
      final head = text.substring(0, match.start).trim();
      final tail = text.substring(match.end).trim();
      if (head.length >= 12 && tail.isNotEmpty && tail.length <= 20) {
        text = head;
        break;
      }
    }
    return normalizeTitle(text);
  }

  static String titleFingerprint(String raw) {
    return normalizeTitle(raw);
  }

  static double titleSimilarity(String left, String right) {
    final a = normalizeTitle(left);
    final b = normalizeTitle(right);
    if (a.isEmpty || b.isEmpty) return 0;
    if (a == b) return 1;

    final full = _similarityCore(a, b);
    final base = _similarityCore(baseTitle(left), baseTitle(right));
    return max(full, base);
  }

  static double _similarityCore(String a, String b) {
    if (a.isEmpty || b.isEmpty) return 0;
    if (a == b) return 1;

    final bigram = _jaccard(_bigrams(a), _bigrams(b));
    final wordsA = _words(a);
    final wordsB = _words(b);
    final word = _jaccard(wordsA, wordsB);

    // 一方完全包含另一方时，只有长度接近才给高相似度；额外内容很短
    //（站点名、期号、作者）交给 baseTitle 处理，避免「苹果发布」吃掉
    // 更长的、真正不同的标题。
    final shorter = a.length <= b.length ? a : b;
    final longer = a.length <= b.length ? b : a;
    final ratio = shorter.length / longer.length;
    final containment =
        longer.contains(shorter) && shorter.length >= 8 && ratio >= 0.88
            ? 0.92
            : 0.0;
    return max(max(bigram, word), containment);
  }

  /// 通用去重：同 URL、标题相似度达到阈值的只保留分数最高的那条。
  static List<T> byTitle<T>(
    List<T> items, {
    required String Function(T) titleOf,
    required String Function(T) urlOf,
    required double Function(T) scoreOf,
    double threshold = 0.80,
  }) {
    final sorted = [...items]..sort((a, b) => scoreOf(b).compareTo(scoreOf(a)));
    final kept = <T>[];
    final urls = <String>{};

    for (final item in sorted) {
      final url = normalizeUrl(urlOf(item));
      if (url.isNotEmpty && !urls.add(url)) continue;
      final title = titleOf(item);
      var duplicate = false;
      for (final other in kept) {
        if (titleSimilarity(title, titleOf(other)) >= threshold) {
          duplicate = true;
          break;
        }
      }
      if (!duplicate) kept.add(item);
    }
    return kept;
  }

  static int stableHash(String text) {
    // FNV-1a 32 位，足够给本地条目做稳定 id，不依赖 Dart 的运行时 hash。
    var hash = 0x811c9dc5;
    for (final code in text.codeUnits) {
      hash ^= code;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash;
  }

  static Set<String> _bigrams(String text) {
    final out = <String>{};
    if (text.length <= 2) {
      out.add(text);
      return out;
    }
    for (var i = 0; i + 1 < text.length; i++) {
      out.add(text.substring(i, i + 2));
    }
    return out;
  }

  static Set<String> _words(String text) {
    // 中文已经被压成连续串，英文仍保留空格边界。
    return text.split(RegExp(r'[^a-z0-9]+')).where((e) => e.length > 1).toSet();
  }

  static double _jaccard(Set<String> a, Set<String> b) {
    if (a.isEmpty || b.isEmpty) return 0;
    var intersection = 0;
    for (final item in a) {
      if (b.contains(item)) intersection++;
    }
    final union = a.length + b.length - intersection;
    return union == 0 ? 0 : intersection / union;
  }
}
