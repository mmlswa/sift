/// 用户自己的模型配置。API Key 只保存在 Keychain / Keystore。
class ModelConfig {
  const ModelConfig({
    required this.baseUrl,
    required this.apiKey,
    required this.model,
  });

  final String baseUrl;
  final String apiKey;
  final String model;

  static const defaultBaseUrl = 'https://api.deepseek.com';
  static const defaultModel = 'deepseek-flash';

  bool get isReady =>
      apiKey.isNotEmpty && baseUrl.isNotEmpty && model.isNotEmpty;

  ModelConfig copyWith({String? baseUrl, String? apiKey, String? model}) =>
      ModelConfig(
        baseUrl: baseUrl ?? this.baseUrl,
        apiKey: apiKey ?? this.apiKey,
        model: model ?? this.model,
      );

  /// 透传给后端，服务端只在单次请求内存里用，不落库。
  Map<String, String> get headers => {
        'X-Sift-Base-Url': baseUrl,
        'X-Sift-Model-Key': apiKey,
        'X-Sift-Model': model,
      };

  /// 日志、埋点、错误提示里都不允许出现 Key。
  @override
  String toString() => 'ModelConfig(baseUrl: $baseUrl, model: $model)';
}
