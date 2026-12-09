import 'dart:io';

/// 设备系统语言。内容源目录目前只有中文和英文标签，未知语言回退到中文，
/// 因为 Sift 的界面和编辑提示都以中文为主。
class SystemLanguage {
  SystemLanguage._();

  static String normalize(String? raw) {
    final value = (raw ?? '').trim().toLowerCase().replaceAll('_', '-');
    if (value.isEmpty) return 'zh';
    final primary = value.split('-').first;
    return primary.isEmpty ? 'zh' : primary;
  }

  /// 读取设备 locale，例如 `zh_CN`、`en-US`、`zh-Hans-CN`。
  ///
  /// 这里不直接依赖 Flutter 的 Localizations，因为抓取和排序发生在
  /// Widget 树之外；`Platform.localeName` 在 Android/iOS 上可用，测试
  /// 环境拿不到时回退中文。
  static String preferred() {
    try {
      final lang = normalize(Platform.localeName);
      if (lang == 'zh' || lang == 'en') return lang;
    } catch (_) {
      // 测试或平台不支持 locale 时走回退。
    }
    return 'zh';
  }

  static String label(String lang) {
    switch (normalize(lang)) {
      case 'zh':
        return '中文';
      case 'en':
        return '英文';
      default:
        return normalize(lang);
    }
  }
}
