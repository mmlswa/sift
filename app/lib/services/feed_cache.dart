import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// 本地缓存：把最近一次成功的 `/api/feed` 原样存盘。
///
/// 目的只有一个——断网或后端不可达时，打开 App 仍有内容可读。
/// 缓存失败不影响主流程，所有异常静默吞掉。
class FeedCache {
  static const _fileName = 'feed_cache.json';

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
}
