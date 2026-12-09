import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// 本地缓存：把最近一次成功的 `/api/feed` 原样存盘。
///
/// 推荐、探索各存一份，互不覆盖；断网或后端不可达时打开仍有内容可读。
/// 缓存失败不影响主流程，所有异常静默吞掉。
class FeedCache {
  FeedCache({this.mode = 'recommend'});

  final String mode;

  String get _fileName => 'feed_cache_$mode.json';

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/$_fileName');
  }

  Future<void> write(String body) async {
    try {
      final file = await _file();
      await file.parent.create(recursive: true);
      await file.writeAsString(body, flush: true);
    } catch (_) {
      // 缓存写不进去就算了，不能影响阅读
    }
  }

  Future<String?> read() async {
    try {
      final file = await _file();
      if (!await file.exists()) return null;
      final body = await file.readAsString();
      return body.isEmpty ? null : body;
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearAll() async {
    try {
      final dir = await getApplicationSupportDirectory();
      for (final mode in ['recommend', 'explore']) {
        final file = File('${dir.path}/feed_cache_$mode.json');
        if (await file.exists()) await file.delete();
      }
    } catch (_) {
      // 清不掉也不算错误
    }
  }
}
