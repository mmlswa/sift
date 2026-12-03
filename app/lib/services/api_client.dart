import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/digest_item.dart';
import '../models/model_config.dart';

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
  ApiClient({String? baseUrl})
      : baseUrl =
            baseUrl ?? const String.fromEnvironment('SIFT_API', defaultValue: 'http://10.0.2.2:8000');

  /// Android 模拟器用 10.0.2.2 指向宿主机；真机改成局域网 IP。
  final String baseUrl;

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$baseUrl$path').replace(queryParameters: query);

  Future<List<DigestItem>> fetchFeed({int limit = 10}) async {
    final resp = await http.get(_uri('/api/feed', {'limit': '$limit'})).timeout(const Duration(seconds: 15));
    return _parseItems(resp);
  }

  Future<List<DigestItem>> refreshFeed(ModelConfig config, {int limit = 10}) async {
    final resp = await http
        .post(
          _uri('/api/feed/refresh', {'limit': '$limit'}),
          headers: {...config.headers, 'Content-Type': 'application/json'},
        )
        .timeout(const Duration(seconds: 90));
    return _parseItems(resp);
  }

  List<DigestItem> _parseItems(http.Response resp) {
    if (resp.statusCode >= 400) {
      throw ApiException(_errorMessage(resp));
    }
    final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    final items = (data['items'] as List?) ?? const [];
    return items.map((e) => DigestItem.fromJson(e as Map<String, dynamic>)).toList();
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
