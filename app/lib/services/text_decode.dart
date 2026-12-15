import 'dart:convert';
import 'dart:typed_data';

import 'package:fast_gbk/fast_gbk.dart';

/// 抓回来的文本按什么编码读。
///
/// 国内不少 RSS 和新闻页还是 GB2312/GBK，`http` 包在没有 charset 时按
/// latin1 兜底，中文会变成一串「ä¤§æ¨¡å」。这里按 Content-Type →
/// XML 声明 → 试 UTF-8 → 试 GBK 的顺序判断，两条链路（订阅源、正文）
/// 共用一套逻辑，避免各修各的。
class TextDecode {
  TextDecode._();

  static String fromBytes(Uint8List bytes, {String? contentType}) {
    if (bytes.isEmpty) return '';
    final charset = _fromContentType(contentType) ?? _fromXmlDecl(bytes);
    return _decode(bytes, charset);
  }

  static String? _fromContentType(String? contentType) {
    if (contentType == null || contentType.isEmpty) return null;
    final match = RegExp(
      r'''charset\s*=\s*["']?([\w-]+)''',
      caseSensitive: false,
    ).firstMatch(contentType);
    return match?.group(1)?.toLowerCase();
  }

  /// XML/HTML 头部通常写着 `encoding="gbk"`，比 HTTP 头更可靠。
  static String? _fromXmlDecl(Uint8List bytes) {
    final head = latin1.decode(
      bytes.take(1024).toList(),
      allowInvalid: true,
    );
    final match = RegExp(
      r'''(?:encoding|charset)\s*=\s*["']?([\w-]+)''',
      caseSensitive: false,
    ).firstMatch(head);
    return match?.group(1)?.toLowerCase();
  }

  static bool _isGbk(String charset) =>
      charset == 'gbk' ||
      charset == 'gb2312' ||
      charset == 'gb18030' ||
      charset == 'x-gbk' ||
      charset == 'cp936';

  static String _decode(Uint8List bytes, String? charset) {
    if (charset != null) {
      if (_isGbk(charset)) return _gbk(bytes);
      if (charset == 'utf-8' || charset == 'utf8') {
        return utf8.decode(bytes, allowMalformed: true);
      }
    }
    // 没写编码：先按严格 UTF-8 试，失败说明是别的编码，再按 GBK 解。
    try {
      return utf8.decode(bytes);
    } on FormatException {
      return _gbk(bytes);
    }
  }

  static String _gbk(Uint8List bytes) {
    try {
      return gbk.decode(bytes);
    } catch (_) {
      return utf8.decode(bytes, allowMalformed: true);
    }
  }
}
