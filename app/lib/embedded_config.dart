import 'models/model_config.dart';

/// 面向分发安装包的预置模型配置。
///
/// Key 不写进仓库，构建时通过 `--dart-define=SIFT_API_KEY=...` 注入；
/// 正常源码构建没有 Key 时仍然回到首次配置页，避免把开发环境和分发包
/// 混在一起，也避免密钥出现在 Git 历史里。
class EmbeddedConfig {
  EmbeddedConfig._();

  static const apiKey = String.fromEnvironment('SIFT_API_KEY');
  static const baseUrl = String.fromEnvironment(
    'SIFT_BASE_URL',
    defaultValue: 'https://api.deepseek.com',
  );
  static const model = String.fromEnvironment(
    'SIFT_MODEL',
    defaultValue: 'deepseek-flash',
  );

  static bool get hasKey => apiKey.trim().isNotEmpty;

  static ModelConfig? get config {
    if (!hasKey) return null;
    return ModelConfig(
      apiKey: apiKey.trim(),
      baseUrl:
          baseUrl.trim().isEmpty ? 'https://api.deepseek.com' : baseUrl.trim(),
      model: model.trim().isEmpty ? 'deepseek-flash' : model.trim(),
    );
  }
}
