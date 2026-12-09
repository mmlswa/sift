import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../app_info.dart';

/// 本地设置：首次启动、隐私同意、字号档位、默认栏目。
///
/// 只存一个 JSON 文件，不做迁移；读失败就用默认值，不让设置拖垮启动。
/// 模型 Key 不放这里，仍然走 KeyStore（系统安全存储）。
class AppSettings extends ChangeNotifier {
  AppSettings._();

  static final AppSettings instance = AppSettings._();

  /// 三档字号，分别对应正文基准的 0.9 / 1.0 / 1.15 倍。
  static const List<double> scaleOptions = [0.9, 1.0, 1.15];
  static const List<String> scaleLabels = ['小', '标准', '大'];

  /// 首次启动完成标记。Sift 是本地优先应用，不再依赖云端服务地址。
  double _textScale = 1.0;
  int _startTab = 0;
  bool _onboardingCompleted = false;
  bool _privacyAccepted = false;
  String? _privacyVersion;
  bool _showModelSummary = true;

  double get textScale => _textScale;

  /// 首页卡片是否优先展示模型改写后的摘要。
  bool get showModelSummary => _showModelSummary;

  /// 0 = 推荐，1 = 探索。
  int get startTab => _startTab;

  /// 用户是否已经同意当前版本的隐私政策。同意前不初始化内容库和网络。
  bool get privacyAccepted =>
      _privacyAccepted && _privacyVersion == AppInfo.privacyVersion;

  /// 用户是否已经完成过一次首次启动配置（填 Key 或选择本地模式）。
  bool get onboardingCompleted => _onboardingCompleted;

  bool get ready => _onboardingCompleted;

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
      _privacyAccepted = map['privacy_accepted'] == true;
      _privacyVersion = map['privacy_version'] as String?;
      // 兼容 0.8.0 及以前的 server_configured 字段。
      _onboardingCompleted = map['onboarding_completed'] == true ||
          map['server_configured'] == true;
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

  /// 用户同意隐私政策后调用；只写本地设置，不发起网络请求。
  Future<void> acceptPrivacy() async {
    if (privacyAccepted) return;
    _privacyAccepted = true;
    _privacyVersion = AppInfo.privacyVersion;
    notifyListeners();
    await _persist();
  }

  /// 填完模型 Key 或选择“先不配置”后标记首次启动完成。
  Future<void> completeOnboarding() async {
    if (_onboardingCompleted) return;
    _onboardingCompleted = true;
    notifyListeners();
    await _persist();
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
          'onboarding_completed': _onboardingCompleted,
          'privacy_accepted': _privacyAccepted,
          'privacy_version': _privacyVersion,
          'show_model_summary': _showModelSummary,
        }),
        flush: true,
      );
    } catch (_) {
      // 写不进去也不影响本次会话
    }
  }
}
