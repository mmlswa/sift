import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';

/// 单个源的抓取健康度。
class SourceHealthState {
  SourceHealthState({
    this.attempts = 0,
    this.successes = 0,
    this.consecutiveFailures = 0,
    this.yieldEwma = 0,
    this.lastFailure,
  });

  int attempts;
  int successes;
  int consecutiveFailures;
  double yieldEwma;
  DateTime? lastFailure;

  double get successRate =>
      attempts == 0 ? 0.55 : (successes / attempts).clamp(0.0, 1.0);

  /// 成功率 + 产出量，失败连续三次降权。
  double get score =>
      (successRate * 0.70 + min(yieldEwma / 6.0, 1.0) * 0.30) -
      consecutiveFailures * 0.08;

  bool get cooling {
    final last = lastFailure;
    if (last == null || consecutiveFailures < 3) return false;
    return DateTime.now().difference(last).inHours < 6;
  }

  Map<String, dynamic> toJson() => {
        'a': attempts,
        's': successes,
        'f': consecutiveFailures,
        'y': double.parse(yieldEwma.toStringAsFixed(3)),
        'lf': lastFailure?.toIso8601String(),
      };

  factory SourceHealthState.fromJson(Map<String, dynamic> json) =>
      SourceHealthState(
        attempts: (json['a'] as num?)?.toInt() ?? 0,
        successes: (json['s'] as num?)?.toInt() ?? 0,
        consecutiveFailures: (json['f'] as num?)?.toInt() ?? 0,
        yieldEwma: (json['y'] as num?)?.toDouble() ?? 0,
        lastFailure: DateTime.tryParse(json['lf']?.toString() ?? ''),
      );
}

/// 源健康度存储。
///
/// 152 个源里有几个会偶发 403 / 超时。连续失败三次的源在 6 小时内降权，
/// 但不永久删除；等它恢复后一次成功就重新参与轮转。
class SourceHealthStore {
  SourceHealthStore._();

  static final SourceHealthStore instance = SourceHealthStore._();

  final Map<String, SourceHealthState> _states = {};
  bool _loaded = false;
  Future<void>? _loading;
  Future<void> _writeQueue = Future.value();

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
        final items = (map['sources'] as Map?) ?? const {};
        for (final entry in items.entries) {
          if (entry.value is Map) {
            _states[entry.key.toString()] = SourceHealthState.fromJson(
                Map<String, dynamic>.from(entry.value as Map));
          }
        }
      }
    } catch (_) {
      // 健康度文件坏了就重新积累，不影响抓取。
    }
    _loaded = true;
  }

  bool isCooling(String url) {
    return _states[url]?.cooling ?? false;
  }

  double scoreOf(String url) => _states[url]?.score ?? 0.55;

  Future<void> record(
    String url, {
    required bool ok,
    int itemCount = 0,
    int latencyMs = 0,
  }) async {
    await load();
    final state = _states.putIfAbsent(url, SourceHealthState.new);
    state.attempts++;
    if (ok) {
      state.successes++;
      state.consecutiveFailures = 0;
      state.yieldEwma = state.yieldEwma * 0.7 + itemCount * 0.3;
    } else {
      state.consecutiveFailures++;
      state.lastFailure = DateTime.now();
    }
    // latencyMs 目前只保留在调用侧，不参与排序；后续可做慢源降权。
    _writeQueue = _writeQueue.then((_) => _persist()).catchError((_) {});
  }

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/source_health.json');
  }

  Future<void> _persist() async {
    try {
      final file = await _file();
      await file.parent.create(recursive: true);
      await file.writeAsString(
        jsonEncode({
          'sources': _states.map((key, value) => MapEntry(key, value.toJson())),
        }),
        flush: true,
      );
    } catch (_) {
      // 写失败不影响本次抓取。
    }
  }
}
