import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import '../embedded_config.dart';
import '../models/model_config.dart';

/// iOS 走 Keychain，Android 走 Keystore 加解密的安全存储。
/// 任何情况下都不写 SharedPreferences、不写日志。
///
/// OHOS 目前没有兼容 Dart 3.12 的 flutter_secure_storage 实现，
/// 这里降级到应用沙箱内的 JSON 文件；文件不进入公共存储，也不打日志。
/// 后续接入 HUKS 时可只替换 [_ohosRead]/[_ohosWrite]/[_ohosClear]。
class KeyStore {
  KeyStore._();

  static final KeyStore instance = KeyStore._();

  static const _kApiKey = 'sift.api_key';
  static const _kBaseUrl = 'sift.base_url';
  static const _kModel = 'sift.model';
  static const _ohosFileName = 'key_store.json';

  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  bool get _useOhosFileStore => Platform.operatingSystem == 'ohos';

  Future<ModelConfig?> load() async {
    if (_useOhosFileStore) {
      final values = await _ohosRead();
      return _fromValues(values);
    }
    try {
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
    } catch (_) {
      // 平台实现缺失时不让启动失败，回退到内置配置。
      return EmbeddedConfig.config;
    }
  }

  Future<void> save(ModelConfig config) async {
    if (_useOhosFileStore) {
      await _ohosWrite({
        _kApiKey: config.apiKey,
        _kBaseUrl: config.baseUrl,
        _kModel: config.model,
      });
      return;
    }
    await _storage.write(key: _kApiKey, value: config.apiKey);
    await _storage.write(key: _kBaseUrl, value: config.baseUrl);
    await _storage.write(key: _kModel, value: config.model);
  }

  Future<void> clear() async {
    if (_useOhosFileStore) {
      await _ohosClear();
      return;
    }
    await _storage.delete(key: _kApiKey);
    await _storage.delete(key: _kBaseUrl);
    await _storage.delete(key: _kModel);
  }

  ModelConfig? _fromValues(Map<String, String> values) {
    final apiKey = values[_kApiKey] ?? '';
    if (apiKey.isEmpty) return EmbeddedConfig.config;
    return ModelConfig(
      apiKey: apiKey,
      baseUrl: values[_kBaseUrl] ?? ModelConfig.defaultBaseUrl,
      model: values[_kModel] ?? ModelConfig.defaultModel,
    );
  }

  Future<File> _ohosFile() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/$_ohosFileName');
  }

  Future<Map<String, String>> _ohosRead() async {
    try {
      final file = await _ohosFile();
      if (!await file.exists()) return const {};
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return const {};
      return decoded.map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      );
    } catch (_) {
      return const {};
    }
  }

  Future<void> _ohosWrite(Map<String, String> values) async {
    final file = await _ohosFile();
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(values), flush: true);
  }

  Future<void> _ohosClear() async {
    try {
      final file = await _ohosFile();
      if (await file.exists()) await file.delete();
    } catch (_) {
      // 清不掉不阻塞界面，下一次写入会覆盖。
    }
  }
}
