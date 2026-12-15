import 'dart:convert';
import 'dart:typed_data';

import 'package:fast_gbk/fast_gbk.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sift/services/text_decode.dart';

void main() {
  test('按 Content-Type 里的 charset 解 GBK', () {
    final bytes = Uint8List.fromList(gbk.encode('中关村在线：芯片新闻'));
    expect(
      TextDecode.fromBytes(bytes, contentType: 'text/xml; charset=gbk'),
      '中关村在线：芯片新闻',
    );
  });

  test('没写 charset 的 GBK 字节先试 UTF-8，失败后回落 GBK', () {
    final bytes = Uint8List.fromList(gbk.encode('美团技术团队'));
    expect(TextDecode.fromBytes(bytes), '美团技术团队');
  });

  test('UTF-8 源保持原样', () {
    final bytes = Uint8List.fromList(utf8.encode('Sift 轻读 · 安静的信息流'));
    expect(
      TextDecode.fromBytes(
        bytes,
        contentType: 'application/rss+xml; charset=utf-8',
      ),
      'Sift 轻读 · 安静的信息流',
    );
  });

  test('XML 声明里的 encoding 也能识别', () {
    final bytes = Uint8List.fromList([
      ...latin1.encode('<?xml version="1.0" encoding="GBK"?><rss>'),
      ...gbk.encode('中文'),
      ...latin1.encode('</rss>'),
    ]);
    expect(TextDecode.fromBytes(bytes), endsWith('中文</rss>'));
  });
}
