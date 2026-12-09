import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/digest_item.dart';

/// 收藏与稍后再看的本地仓库。
///
/// 只存条目快照，不依赖服务端；同一篇内容按 articleId 去重，最多各留 100 条。
class LibraryStore {
  LibraryStore._();

  static final LibraryStore instance = LibraryStore._();

  static const _max = 100;

  final List<DigestItem> _saved = [];
  final List<DigestItem> _later = [];
  bool _loaded = false;
  Future<void>? _loading;

  List<DigestItem> get savedItems => List.unmodifiable(_saved);

  List<DigestItem> get laterItems => List.unmodifiable(_later);

  int get savedCount => _saved.length;

  int get laterCount => _later.length;

  Future<void> load() {
    if (_loaded) return Future.value();
    return _loading ??= _load();
  }

  Future<void> _load() async {
    try {
      final file = await _file();
      if (await file.exists()) {
        final map =
            jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        _fill(_saved, map['saved']);
        _fill(_later, map['later']);
      }
    } catch (_) {
      // 文件坏了就当空库，不影响阅读。
    }
    _loaded = true;
  }

  void _fill(List<DigestItem> target, dynamic raw) {
    target.clear();
    for (final item in (raw as List?) ?? const []) {
      if (item is! Map) continue;
      try {
        target.add(DigestItem.fromJson(Map<String, dynamic>.from(item)));
      } catch (_) {
        // 跳过损坏条目。
      }
    }
  }

  bool isSaved(String id) => _saved.any((e) => e.articleId == id);

  bool isLater(String id) => _later.any((e) => e.articleId == id);

  /// 返回 true 表示新加入，false 表示已经在里面。
  Future<bool> save(DigestItem item) async {
    await load();
    if (isSaved(item.articleId)) return false;
    _saved.insert(0, item);
    if (_saved.length > _max) _saved.removeRange(_max, _saved.length);
    await _persist();
    return true;
  }

  Future<bool> later(DigestItem item) async {
    await load();
    if (isLater(item.articleId)) return false;
    _later.insert(0, item);
    if (_later.length > _max) _later.removeRange(_max, _later.length);
    await _persist();
    return true;
  }

  Future<void> removeSaved(String id) async {
    await load();
    _saved.removeWhere((e) => e.articleId == id);
    await _persist();
  }

  Future<void> removeLater(String id) async {
    await load();
    _later.removeWhere((e) => e.articleId == id);
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final file = await _file();
      await file.parent.create(recursive: true);
      await file.writeAsString(
        jsonEncode({
          'saved': _saved.map((e) => e.toJson()).toList(),
          'later': _later.map((e) => e.toJson()).toList(),
        }),
        flush: true,
      );
    } catch (_) {
      // 内存里仍然可用。
    }
  }

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/library.json');
  }
}
