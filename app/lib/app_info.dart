/// 应用级常量。版本号与 pubspec.yaml、ohos/AppScope/app.json5 保持一致。
class AppInfo {
  AppInfo._();

  static const String version = '0.8.3';
  static const int buildNumber = 23;

  /// 隐私政策版本。变更后首启闸门会再次征得同意。
  static const String privacyVersion = '2026-12-09';

  /// 上架前替换为已备案、可公网访问的正式地址。
  static const String privacyPolicyUrl =
      'https://github.com/mmlswa/sift/blob/ohos/flutter-3.44/docs/privacy-policy.md';
  static const String userAgreementUrl =
      'https://github.com/mmlswa/sift/blob/ohos/flutter-3.44/docs/user-agreement.md';
  static const String issuesUrl = 'https://github.com/mmlswa/sift/issues';
}
