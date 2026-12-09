import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import '../models/model_config.dart';

/// iOS 走 Keychain，Android 走 Keystore 加解密的安全存储。
/// 任何情况下都不写 SharedPreferences、不写日志。
///
/// OHOS 走应用侧 MethodChannel，由 ArkTS 调用 Asset Store Kit 加密保存；
/// 旧版本留下的沙箱 JSON 会在首次读取时迁移并删除。
class KeyStore {
  KeyStore._();

  static final KeyStore instance = KeyStore._();

  static const _kApiKey = 'sift.api_key';
  static const _kBaseUrl = 'sift.base_url';
  static const _kModel = 'sift.model';
  static const _ohosFileName = 'key_store.json';
  static const _ohosChannel = MethodChannel('com.sift.sift/secure_store');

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
        // 公开包不内置 Key；没有用户配置时返回 null，由首次启动页处理。
        return null;
      }
      return ModelConfig(
        apiKey: apiKey,
        baseUrl:
            await _storage.read(key: _kBaseUrl) ?? ModelConfig.defaultBaseUrl,
        model: await _storage.read(key: _kModel) ?? ModelConfig.defaultModel,
      );
    } catch (_) {
      // 平台实现缺失时不让启动失败；界面会提示用户重新配置。
      return null;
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
    if (apiKey.isEmpty) return null;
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

  Map<String, String> _decodeValues(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      return decoded.map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      );
    } catch (_) {
      return const {};
    }
  }

  Future<Map<String, String>> _ohosRead() async {
    try {
      final raw = await _ohosChannel.invokeMethod<String>('read');
      final values = _decodeValues(raw);
      if (values.isNotEmpty) return values;
    } on MissingPluginException {
      // 开发环境或旧包没有通道时，走旧文件兼容。
    } catch (_) {
      // 读取失败不应阻塞启动；继续尝试旧文件。
    }

    final legacy = await _readLegacyFile();
    if (legacy.isNotEmpty) {
      // 首次升级：把旧明文迁移到 Asset Store，再删掉旧文件。
      try {
        await _ohosChannel.invokeMethod<bool>('write', {
          'value': jsonEncode(legacy),
        });
        await _deleteLegacyFile();
      } catch (_) {
        // 迁移失败时保留旧文件，用户下一次保存会重试。
      }
    }
    return legacy;
  }

  Future<void> _ohosWrite(Map<String, String> values) async {
    final raw = jsonEncode(values);
    try {
      await _ohosChannel.invokeMethod<bool>('write', {'value': raw});
      await _deleteLegacyFile();
    } on MissingPluginException {
      // 仅开发环境回退到沙箱文件；正式 OHOS 包必须走 Asset Store。
      await _writeLegacyFile(raw);
    }
  }

  Future<void> _ohosClear() async {
    try {
      await _ohosChannel.invokeMethod<bool>('clear');
    } on MissingPluginException {
      // 没有通道时只清旧文件。
    } catch (_) {
      // 通道清理失败也继续删旧文件。
    }
    await _deleteLegacyFile();
  }

  Future<Map<String, String>> _readLegacyFile() async {
    try {
      final file = await _ohosFile();
      if (!await file.exists()) return const {};
      return _decodeValues(await file.readAsString());
    } catch (_) {
      return const {};
    }
  }

  Future<void> _writeLegacyFile(String raw) async {
    final file = await _ohosFile();
    await file.parent.create(recursive: true);
    await file.writeAsString(raw, flush: true);
  }

  Future<void> _deleteLegacyFile() async {
    try {
      final file = await _ohosFile();
      if (await file.exists()) await file.delete();
    } catch (_) {
      // 清不掉不阻塞界面，下一次写入会覆盖。
    }
  }
}
