import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/digest_item.dart';
import '../models/model_config.dart';
import 'feed_cache.dart';

class ApiException implements Exception {
  ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ModelTestResult {
  const ModelTestResult({required this.ok, required this.message, this.latencyMs});

  final bool ok;
  final String message;
  final int? latencyMs;
}

class ApiClient {
  ApiClient({String? baseUrl, FeedCache? cache})
      : baseUrl = baseUrl ?? const String.fromEnvironment('SIFT_API', defaultValue: 'http://10.0.2.2:8000'),
        _cache = cache ?? FeedCache();

  /// Android 模拟器用 10.0.2.2 指向宿主机；真机改成局域网 IP。
  final String baseUrl;
  final FeedCache _cache;

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$baseUrl$path').replace(queryParameters: query);

  /// 缓存优先：先拿后端缓存信息流；连不上时退回本地磁盘缓存。
  Future<FeedBatch> fetchFeed({int limit = 10}) async {
    try {
      final resp = await http.get(_uri('/api/feed', {'limit': '$limit'})).timeout(const Duration(seconds: 15));
      return await _handle(resp, cached: false);
    } on ApiException {
      rethrow;
    } catch (_) {
      final offline = await _readCache();
      if (offline != null) return offline;
      rethrow;
    }
  }

  /// 主动刷新：调模型抽取一批新内容。失败不写缓存，避免把脏数据存下来。
  Future<FeedBatch> refreshFeed(ModelConfig config, {int limit = 10}) async {
    final resp = await http
        .post(
          _uri('/api/feed/refresh', {'limit': '$limit'}),
          headers: {...config.headers, 'Content-Type': 'application/json'},
        )
        .timeout(const Duration(seconds: 90));
    return _handle(resp, cached: false);
  }

  Future<FeedBatch> _handle(http.Response resp, {required bool cached}) async {
    if (resp.statusCode >= 400) {
      throw ApiException(_errorMessage(resp));
    }
    final body = utf8.decode(resp.bodyBytes);
    await _cache.write(body);
    return FeedBatch.fromJson(jsonDecode(body) as Map<String, dynamic>, cached: cached);
  }

  Future<FeedBatch?> _readCache() async {
    final body = await _cache.read();
    if (body == null) return null;
    try {
      return FeedBatch.fromJson(jsonDecode(body) as Map<String, dynamic>, cached: true);
    } catch (_) {
      return null;
    }
  }

  String _errorMessage(http.Response resp) {
    try {
      final body = jsonDecode(utf8.decode(resp.bodyBytes));
      final detail = body is Map ? body['detail'] : null;
      if (detail is Map && detail['message'] != null) return detail['message'].toString();
      if (detail is String) return detail;
    } catch (_) {
      // 落到下面的兜底文案
    }
    if (resp.statusCode == 401) return '模型 API Key 不可用，请重新配置';
    if (resp.statusCode == 502) return '模型服务暂时不可用，已保留缓存内容';
    return '请求失败（${resp.statusCode}），请稍后重试';
  }

  Future<void> sendFeedback(
    String articleId,
    String action, {
    String reason = '',
    int dwellMs = 0,
  }) async {
    await http
        .post(
          _uri('/api/feedback'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'article_id': articleId,
            'action': action,
            'reason': reason,
            'dwell_ms': dwellMs,
          }),
        )
        .timeout(const Duration(seconds: 15));
  }

  Future<ModelTestResult> testModel(ModelConfig config) async {
    try {
      final resp = await http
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
      final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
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
