import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// 本地设置：服务地址、字号档位、默认栏目。
///
/// 只存一个 JSON 文件，不做迁移；读失败就用默认值，不让设置拖垮启动。
/// 模型 Key 不放这里，仍然走 KeyStore（系统安全存储）。
class AppSettings extends ChangeNotifier {
  AppSettings._();

  static final AppSettings instance = AppSettings._();

  /// 云端内容服务地址，固定在编译期，界面不提供修改。
  /// 本地联调可用 --dart-define=SIFT_API 覆盖，但不会写到界面上。
  static const String defaultServerUrl =
      String.fromEnvironment('SIFT_API', defaultValue: 'https://api.sift.app');

  /// 三档字号，分别对应正文基准的 0.9 / 1.0 / 1.15 倍。
  static const List<double> scaleOptions = [0.9, 1.0, 1.15];
  static const List<String> scaleLabels = ['小', '标准', '大'];

  double _textScale = 1.0;
  int _startTab = 0;
  String _serverUrl = defaultServerUrl;
  bool _serverConfigured = false;
  bool _showModelSummary = true;

  double get textScale => _textScale;

  /// 首页卡片是否优先展示模型改写后的摘要。
  bool get showModelSummary => _showModelSummary;

  /// 0 = 推荐，1 = 探索。
  int get startTab => _startTab;

  String get serverUrl => _serverUrl;

  /// 用户是否已经完成过一次连接配置。没有就进首次启动页。
  bool get serverConfigured => _serverConfigured;

  bool get ready => _serverConfigured && _serverUrl.isNotEmpty;

  Future<void> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return;
      final map = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final scale = (map['text_scale'] as num?)?.toDouble();
      if (scale != null && scaleOptions.any((s) => (s - scale).abs() < 0.001)) {
        _textScale = scale;
      }
      final tab = (map['start_tab'] as num?)?.toInt();
      if (tab != null && tab >= 0 && tab <= 1) _startTab = tab;
      _showModelSummary = map['show_model_summary'] != false;
      // 旧版本可能存过局域网地址，这里不再采用，统一走云端常量。
      _serverUrl = defaultServerUrl;
      _serverConfigured = map['server_configured'] == true;
      notifyListeners();
    } catch (_) {
      // 设置读不出来就按默认走
    }
  }

  Future<void> setTextScale(double value) async {
    if ((_textScale - value).abs() < 0.001) return;
    _textScale = value;
    notifyListeners();
    await _persist();
  }

  /// 测试里不碰 path_provider，只改内存里的当前档位。
  @visibleForTesting
  void debugSetTextScale(double value) {
    _textScale = value;
    notifyListeners();
  }

  Future<void> setStartTab(int value) async {
    if (_startTab == value) return;
    _startTab = value;
    notifyListeners();
    await _persist();
  }

  Future<void> setShowModelSummary(bool value) async {
    if (_showModelSummary == value) return;
    _showModelSummary = value;
    notifyListeners();
    await _persist();
  }

  /// 测试里不碰 path_provider，只改内存里的当前偏好。
  @visibleForTesting
  void debugSetShowModelSummary(bool value) {
    _showModelSummary = value;
    notifyListeners();
  }

  /// 保存服务地址。地址变化后内容缓存要重来，调用方负责清缓存。
  Future<void> setServer(String url, {bool configured = true}) async {
    final normalized = normalizeServer(url);
    _serverUrl = normalized;
    _serverConfigured = configured && normalized.isNotEmpty;
    notifyListeners();
    await _persist();
  }

  static String normalizeServer(String raw) {
    var value = raw.trim();
    while (value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    return value;
  }

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/settings.json');
  }

  Future<void> _persist() async {
    try {
      final file = await _file();
      await file.parent.create(recursive: true);
      await file.writeAsString(
        jsonEncode({
          'text_scale': _textScale,
          'start_tab': _startTab,
          'server_url': _serverUrl,
          'server_configured': _serverConfigured,
          'show_model_summary': _showModelSummary,
        }),
        flush: true,
      );
    } catch (_) {
      // 写不进去也不影响本次会话
    }
  }
}
