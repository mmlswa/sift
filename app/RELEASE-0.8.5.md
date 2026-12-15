# Sift 轻读 0.8.5（versionCode 25）

上架驳回后的整改版本。目标：把 6 条审核问题一次性闭环，并在不改变产品定位的前提下缩小审核面。

## 一、审核问题与处置

| # | 审核意见 | 处置 |
| --- | --- | --- |
| ① | 应用名称「Sift」属广义归纳类、普遍且不具识别性词汇 | 商店名改为**「Sift 轻读」**，鸿蒙 label、Android label、应用内首启页、应用介绍同步更新；包名不变（`com.sift.sift`） |
| ② | 部分功能需填 AI API Key 才能体验，未提供测试账号 | 本版本**关闭生成式 AI**：无模型配置、无 Key 输入、无「AI 摘要」标识。首启一页说明直接进入首页；审核备注写明「无需登录、无需密钥」 |
| ③ | 隐私政策网址打开提示无法访问（原 raw.githack 链接） | 改用华为开发者中心**协议服务云托管**：协议 ID `2105061217843299712`，公网 URL `https://agreement-drcn.hispace.dbankcloud.cn/index.html?lang=zh&agreementId=2105061217843299712`；后台「隐私声明」选**隐私托管** |
| ④ | 缺《安全评估报告》等 AI 文本生成资质 | AI 声明改为**不涉及**，资质项随之不适用 |
| ⑤ | 缺 AI 生成合成内容标识材料 | 同上：应用内不再有模型生成文本，因此无标识可审 |
| ⑥ | APP 备案校验未通过 | 应用无服务端：备案类型选「服务器不在中国大陆」，数据全部留在设备本地（见隐私政策第 8 章） |

## 二、代码改动

- `lib/app_info.dart`
  - 新增 `displayName = 'Sift 轻读'`、`brandName = 'Sift'`
  - 新增 `aiSummaryEnabled = false`（送审关闸，恢复时改回 `true` 即可，不做物理删除）
  - `privacyPolicyUrl` 指向托管地址；`userAgreementUrl` 置空（无账号、无付费，不再放一个打不开的用户协议入口）
- `lib/services/model_feed.dart`
  - 读 Key 前加 `AppInfo.aiSummaryEnabled` 判断：关闸时 `config = null`，不读 KeyStore、不调模型、不走源发现
  - `_toItems` 新增 `aiSummary` 标记：仅当模型真的改写过摘要时才为 true
- `lib/models/digest_item.dart`
  - 新增 `aiSummary` 字段并落盘/读盘；源站摘要默认 false
- `lib/widgets/article_card.dart`
  - 「AI 摘要」标识改为 `AppInfo.aiSummaryEnabled && item.aiSummary && showModelSummary`，避免源站摘要被误标为 AI
- `lib/screens/setup_screen.dart`
  - 重写首启页：关闸时只有「怎么开始」三步与「开始阅读」按钮，不出现任何 Key 输入
- `lib/screens/settings_screen.dart`
  - 模型卡片与 AI 摘要开关整段由 `aiSummaryEnabled` 包住；关于项改为「摘要 · 源站原文摘要 · 不使用生成式模型」；用户协议入口按 URL 是否为空显示
- `lib/screens/privacy_screen.dart`
  - 「AI 摘要」「配置模型后标题会发给服务商」两处说明改为「摘要来自源站」「联网只拉订阅源」
- `lib/main.dart` 标题改用 `AppInfo.displayName`
- 资源与版本：`ohos/entry/src/main/resources/base/element/string.json`（`Sift 轻读`）、`AndroidManifest.xml` label、`pubspec.yaml 0.8.5+25`、`ohos/AppScope/app.json5` versionCode 25 / versionName 0.8.5

## 三、验证

- `flutter analyze`：No issues found
- `flutter test`：84 项通过（`article_card_test` 改为「源站摘要不出现 AI 标识」+ `aiSummary` 默认 false）
- AGC 软件包解析：`Sift-0.8.5-ohos-arm64-release.app` 上传成功，包名 `com.sift.sift`，版本 0.8.5（25），合法性「已达标」
- 后台智能预检：应用名称、一句话简介、应用介绍三项**已通过**
- 版本状态：`0.8.5 预审中`

## 四、产物

| 文件 | 大小 | SHA256 |
| --- | --- | --- |
| `dist/Sift-0.8.5-ohos-arm64-release.app` | 12,884,260 | `C9321417A6FA92F053ABD7F03E46BBE46A731015D889143C7821689658C5C99F` |

签名链：`keys/harmony/sift-release.p12`（EC secp256r1，alias `sift`）→ `.csr` → AGC 发布证书 `sift-release.cer` → profile `sift-release.p7b`。
打包路径（手册化，避免 996）：`flutter build hap --release --target-platform ohos-arm64` → `hap-sign-tool sign-app` 签 HAP → 命名为 `entry-default.hap` → `app_packing_tool --mode app --hap-path … --pack-info-path pack.info` → `hap-sign-tool sign-app` 签 APP。
注意：`.app` 里的 HAP 必须是 `entry-default.hap` 这一固定文件名，且先签名再打包；直接用 `entry-default-unsigned.hap` 打包会被判 996 解析失败。

## 五、遗留

- 应用截图仍为 0.8.3 时录制，界面与 0.8.5 基本一致（仅设置页少了两块模型内容），本轮未更换。
- 版权信息「电子版权证书」为空：如审核要求软著，需先办理《电子版权认证证书》再补传。
- 公开测试轨道（测试版本列表）里的 0.8.3 仍为「审核不通过」，本轮只提交了正式版本；测试轨道可按需另行新建或在正式通过后关闭。
