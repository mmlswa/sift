import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// 离线反馈队列。
///
/// 地铁里点收藏、点不喜欢，网络不一定在。先落盘，下一次请求成功时补发。
/// 上限 60 条，超过丢最旧的——反馈不是账本，不追求绝对完整。
class FeedbackQueue {
  static final FeedbackQueue instance = FeedbackQueue._();

  FeedbackQueue._();

  static const int _max = 60;

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/feedback_queue.json');
  }

  Future<List<Map<String, dynamic>>> _read() async {
    try {
      final file = await _file();
      if (!await file.exists()) return [];
      final raw = await file.readAsString();
      if (raw.isEmpty) return [];
      final data = jsonDecode(raw);
      if (data is! List) return [];
      return data
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _write(List<Map<String, dynamic>> items) async {
    try {
      final file = await _file();
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(items), flush: true);
    } catch (_) {
      // 写不进去下次再试
    }
  }

  Future<void> add(Map<String, dynamic> item) async {
    final items = await _read()
      ..add(item);
    if (items.length > _max) items.removeRange(0, items.length - _max);
    await _write(items);
  }

  /// 取出待补发的反馈并清空；发失败时用 restore 放回去。
  Future<List<Map<String, dynamic>>> take() async {
    final items = await _read();
    if (items.isNotEmpty) await _write([]);
    return items;
  }

  Future<void> restore(List<Map<String, dynamic>> items) async {
    if (items.isEmpty) return;
    final pending = await _read();
    final merged = [...items, ...pending];
    if (merged.length > _max) merged.removeRange(0, merged.length - _max);
    await _write(merged);
  }

  Future<int> pendingCount() async => (await _read()).length;
}
