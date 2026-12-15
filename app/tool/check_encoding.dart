// 命令行排查脚本，输出就是要给人看的。
// ignore_for_file: avoid_print
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sift/services/text_decode.dart';

/// 临时校验脚本：对比「按 http 默认读法」与 TextDecode 解出来的中文。
Future<void> main(List<String> args) async {
  final url = args.isNotEmpty ? args.first : 'https://rss.zol.com.cn/news.xml';
  final response = await http.get(Uri.parse(url));
  final contentType = response.headers['content-type'];
  final fixed = TextDecode.fromBytes(
    response.bodyBytes,
    contentType: contentType,
  );
  final naive = latin1.decode(response.bodyBytes, allowInvalid: true);
  print('URL: $url');
  print('content-type: $contentType');
  print('bytes: ${response.bodyBytes.length}');
  print('raw(latin1) title: ${_title(naive)}');
  print('TextDecode title : ${_title(fixed)}');
}

String _title(String xml) {
  final match = RegExp(r'<title>(.*?)</title>', dotAll: true).firstMatch(xml);
  return match?.group(1)?.trim() ?? '(no title)';
}
