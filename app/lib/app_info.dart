/// 应用级常量。版本号与 pubspec.yaml、ohos/AppScope/app.json5 保持一致。
class AppInfo {
  AppInfo._();

  static const String version = '0.8.7';
  static const int buildNumber = 27;

  /// 应用市场显示名。华为审核要求名称具备识别性，
  /// 纯英文单词「Sift」被判为通用词，因此在品牌后加限定词。
  static const String displayName = 'Sift 轻读';

  /// 应用内短标（顶栏、版权行），与商店名区分。
  static const String brandName = 'Sift';

  /// 隐私政策版本。变更后首启闸门会再次征得同意。
  static const String privacyVersion = '2026-12-14';

  /// AI 摘要总开关。0.8.5 送审版本关闭：
  /// 不配置模型、不调用大模型接口、不出现「AI 摘要」标识，
  /// 摘要一律为源站原文摘要。审批通过后如需恢复，改回 true 即可。
  static const bool aiSummaryEnabled = false;

  /// 上架前替换为已备案、可公网访问的正式地址。
  /// 当前指向华为「协议服务」云托管生成的隐私政策：
  /// 协议 ID 2105061217843299712，状态「完成」，公网可直接访问。
  static const String privacyPolicyUrl =
      'https://agreement-drcn.hispace.dbankcloud.cn/index.html?lang=zh&agreementId=2105061217843299712';

  /// 0.8.5 起不再单独提供用户协议页；没有账号、没有付费，避免多一个打不开的链接。
  static const String userAgreementUrl = '';

  static const String issuesUrl = 'https://github.com/mmlswa/sift/issues';
}
