import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../embedded_config.dart';
import '../models/model_config.dart';

/// iOS 走 Keychain，Android 走 Keystore 加解密的安全存储。
/// 任何情况下都不写 SharedPreferences、不写日志。
class KeyStore {
  KeyStore._();

  static final KeyStore instance = KeyStore._();

  static const _kApiKey = 'sift.api_key';
  static const _kBaseUrl = 'sift.base_url';
  static const _kModel = 'sift.model';

  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  Future<ModelConfig?> load() async {
    final apiKey = await _storage.read(key: _kApiKey);
    if (apiKey == null || apiKey.isEmpty) {
      // 分发包内置 Key；用户手动保存过配置时优先用用户自己的。
      return EmbeddedConfig.config;
    }
    return ModelConfig(
      apiKey: apiKey,
      baseUrl:
          await _storage.read(key: _kBaseUrl) ?? ModelConfig.defaultBaseUrl,
      model: await _storage.read(key: _kModel) ?? ModelConfig.defaultModel,
    );
  }

  Future<void> save(ModelConfig config) async {
    await _storage.write(key: _kApiKey, value: config.apiKey);
    await _storage.write(key: _kBaseUrl, value: config.baseUrl);
    await _storage.write(key: _kModel, value: config.model);
  }

  Future<void> clear() async {
    await _storage.delete(key: _kApiKey);
    await _storage.delete(key: _kBaseUrl);
    await _storage.delete(key: _kModel);
  }
}
