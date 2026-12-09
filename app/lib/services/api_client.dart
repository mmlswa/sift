import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/digest_item.dart';
import '../models/model_config.dart';
import 'feedback_queue.dart';
import 'feed_cache.dart';
import 'settings.dart';

class ApiException implements Exception {
  ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ModelTestResult {
  const ModelTestResult(
      {required this.ok, required this.message, this.latencyMs});

  final bool ok;
  final String message;
  final int? latencyMs;
}

/// `/api/meta` 的轻量视图：首次连接和设置页都用它判断服务是否可用。
class ServerMeta {
  const ServerMeta({
    required this.version,
    required this.articles,
    required this.sources,
    required this.keywords,
    required this.recommendCount,
    required this.exploreCount,
    required this.model,
    required this.modelReady,
  });

  final String version;
  final int articles;
  final int sources;
  final int keywords;
  final int recommendCount;
  final int exploreCount;
  final String model;
  final bool modelReady;

  factory ServerMeta.fromJson(Map<String, dynamic> json) {
    final digests = (json['digests'] as Map?) ?? const {};
    return ServerMeta(
      version: (json['version'] ?? '') as String,
      articles: (json['articles'] as num?)?.toInt() ?? 0,
      sources: (json['sources'] as num?)?.toInt() ?? 0,
      keywords: (json['keywords'] as num?)?.toInt() ?? 0,
      recommendCount: (digests['recommend'] as num?)?.toInt() ?? 0,
      exploreCount: (digests['explore'] as num?)?.toInt() ?? 0,
      model: (json['model'] ?? '') as String,
      modelReady: json['model_ready'] == true,
    );
  }
}

class ProfileKeyword {
  const ProfileKeyword({required this.term, required this.weight});

  final String term;
  final double weight;
}

class ApiClient {
  ApiClient({String? baseUrl, http.Client? client})
      : _override = baseUrl,
        _client = client ?? http.Client();

  final String? _override;
  final http.Client _client;

  String get baseUrl {
    final raw = _override ?? AppSettings.instance.serverUrl;
    return AppSettings.normalizeServer(raw);
  }

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$baseUrl$path').replace(queryParameters: query);

  /// 缓存优先：先拿后端已生成内容；连不上时退回本地磁盘缓存。
  Future<FeedBatch> fetchFeed(
      {String mode = 'recommend', int limit = 12}) async {
    final cache = FeedCache(mode: mode);
    try {
      final resp = await _client
          .get(_uri('/api/feed', {'mode': mode, 'limit': '$limit'}))
          .timeout(const Duration(seconds: 12));
      if (resp.statusCode >= 400) throw ApiException(_errorMessage(resp));
      final body = utf8.decode(resp.bodyBytes);
      await cache.write(body);
      return FeedBatch.fromJson(jsonDecode(body) as Map<String, dynamic>,
          cached: false);
    } on ApiException {
      final offline = await _readCache(cache);
      if (offline != null) return offline;
      rethrow;
    } catch (_) {
      final offline = await _readCache(cache);
      if (offline != null) return offline;
      throw ApiException('连不上内容服务，检查服务地址或网络');
    }
  }

  /// 主动刷新：让后端调一次模型，生成一批新内容。
  Future<FeedBatch> refreshFeed({
    String mode = 'recommend',
    int limit = 12,
    ModelConfig? model,
  }) async {
    final resp = await _client.post(
      _uri('/api/feed/refresh', {'mode': mode, 'limit': '$limit'}),
      headers: {
        'Content-Type': 'application/json',
        if (model != null && model.isReady) ...model.headers,
      },
    ).timeout(const Duration(seconds: 120));
    if (resp.statusCode >= 400) throw ApiException(_errorMessage(resp));
    final body = utf8.decode(resp.bodyBytes);
    await FeedCache(mode: mode).write(body);
    final batch = FeedBatch.fromJson(jsonDecode(body) as Map<String, dynamic>,
        cached: false);
    return batch;
  }

  Future<ServerMeta> fetchMeta() async {
    final resp = await _client
        .get(_uri('/api/meta'))
        .timeout(const Duration(seconds: 8));
    if (resp.statusCode >= 400) throw ApiException(_errorMessage(resp));
    return ServerMeta.fromJson(
        jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>);
  }

  Future<List<ProfileKeyword>> fetchProfileKeywords({int limit = 16}) async {
    final resp = await _client
        .get(_uri('/api/keywords/profile', {'limit': '$limit'}))
        .timeout(const Duration(seconds: 10));
    if (resp.statusCode >= 400) throw ApiException(_errorMessage(resp));
    final data =
        jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    return ((data['keywords'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => ProfileKeyword(
              term: (e['term'] ?? '') as String,
              weight: (e['weight'] as num?)?.toDouble() ?? 0,
            ))
        .where((e) => e.term.isNotEmpty)
        .toList();
  }

  Future<FeedBatch?> _readCache(FeedCache cache) async {
    final body = await cache.read();
    if (body == null) return null;
    try {
      return FeedBatch.fromJson(jsonDecode(body) as Map<String, dynamic>,
          cached: true);
    } catch (_) {
      return null;
    }
  }

  String _errorMessage(http.Response resp) {
    try {
      final body = jsonDecode(utf8.decode(resp.bodyBytes));
      final detail = body is Map ? body['detail'] : null;
      if (detail is Map && detail['message'] != null) {
        return detail['message'].toString();
      }
      if (detail is String) return detail;
    } catch (_) {
      // 落到下面的兜底文案
    }
    if (resp.statusCode == 401) return '模型 API Key 不可用，请在服务端或设置里重新配置';
    if (resp.statusCode == 502) return '模型服务暂时不可用，已保留缓存内容';
    if (resp.statusCode == 404) return '服务地址不对，找不到这个接口';
    return '请求失败（${resp.statusCode}），请稍后重试';
  }

  /// 反馈先直接发；断网就进本地队列，下次请求成功时补发。
  Future<void> sendFeedback(
    String articleId,
    String action, {
    String reason = '',
    int dwellMs = 0,
  }) async {
    if (articleId.isEmpty) return;
    final payload = {
      'article_id': articleId,
      'action': action,
      'reason': reason,
      'dwell_ms': dwellMs,
    };
    try {
      final resp = await _client
          .post(
            _uri('/api/feedback'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode >= 400) throw ApiException('feedback failed');
    } catch (_) {
      await FeedbackQueue.instance.add(payload);
    }
  }

  /// 把离线攒下的反馈补发出去；失败就原样放回队列。
  Future<void> flushFeedback() async {
    final pending = await FeedbackQueue.instance.take();
    if (pending.isEmpty) return;
    final failed = <Map<String, dynamic>>[];
    for (final item in pending) {
      try {
        final resp = await _client
            .post(
              _uri('/api/feedback'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(item),
            )
            .timeout(const Duration(seconds: 8));
        if (resp.statusCode >= 400) failed.add(item);
      } catch (_) {
        failed.add(item);
      }
    }
    await FeedbackQueue.instance.restore(failed);
  }

  Future<ModelTestResult> testModel(ModelConfig config) async {
    try {
      final resp = await _client
          .post(
            _uri('/api/models/test'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'base_url': config.baseUrl,
              'api_key': config.apiKey,
              'model': config.model,
            }),
          )
          .timeout(const Duration(seconds: 60));
      if (resp.statusCode >= 400) {
        return ModelTestResult(ok: false, message: _errorMessage(resp));
      }
      final data =
          jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      return ModelTestResult(
        ok: data['ok'] == true,
        message: (data['message'] ?? '') as String,
        latencyMs: data['latency_ms'] as int?,
      );
    } catch (e) {
      return ModelTestResult(ok: false, message: '无法连接后端服务：$e');
    }
  }
}
