# Sift 国内上架 TODO

> 基线：`0.8.0+21`，2026-12-09。Android 0.8.0 功能已完成，`flutter analyze` 无问题，78 项测试通过；HarmonyOS 在 `ohos/flutter-3.44` 分支，x64 模拟器 unsigned HAP 已验证。
>
> 目标：国内 Android 主流商店 + 华为 AppGallery。下面按“能过审”的标准列，不替代法律意见。

## 0. 当前进度

| 项目 | 状态 | 说明 |
| --- | --- | --- |
| Android 功能 / 测试 | ✅ | 0.8.0 已完成，analyze 干净，78 项测试通过 |
| Android 可运行包 | 🟡 | `tools/build_release.ps1` 能出 APK，但 `release` 仍用 debug 签名 |
| Android 商店包 | ❌ | 未做 release keystore、未去明文流量、未做隐私首启 |
| HarmonyOS 功能 | 🟡 | 首页、阅读、设置、外链已在 x64 模拟器验证 |
| HarmonyOS 商店包 | ❌ | `signingConfigs` 为空；只有 unsigned HAP；未打 arm64 `.app` |
| 模型 Key | ⚠️ | 当前通过 `--dart-define` 注入 APK，公开上架等于泄露 |
| HarmonyOS 安全存储 | ⚠️ | API Key 存在沙箱 JSON，未加密 |
| 合规材料 | ❌ | 隐私政策、APP 备案、软著、新闻/AI 资质均未准备 |
| 商店账号 / 素材 | ❌ | 开发者账号、图标、截图、介绍、分类未准备 |
| GitHub / Release | ✅ | `ohos/flutter-3.44` 分支和 `ohos-0.8.0` prerelease 已存在 |

**结论：现在还不是“打包提交”阶段。先补 4 个 P0：Android release 签名、移除内置 Key、隐私/备案、HarmonyOS 签名 + arm64。**

## 1. 先拍板（1–2 天）

- [ ] **D1 主体**：个人开发者、个体工商户还是公司？个人账号可上架免费应用，但新闻、支付、推送等能力受限；公司主体更适合长期运营。
- [ ] **D2 产品定位**：工具型 RSS 阅读器，还是资讯产品？这决定要不要新闻许可证。
  - **工具型**：默认空源或只留少量示例，用户自行导入 RSS；AI 摘要默认关闭或强标识；不提供编辑推荐。合规成本最低。
  - **资讯型**：保留 152 个预置源 + 推荐流 + AI 摘要。按现行规定，向公众提供新闻信息转载/传播服务可能需要《互联网新闻信息服务许可证》，个人/小团队很难办。
  - 建议先找当地网信办或律师确认，再决定是否保留预置新闻源。
- [ ] **D3 模型 Key 方案**：三选一。
  - **BYOK**：用户自填 OpenAI 兼容 Key；增加“跳过，先用本地排序”；公开包不内置 Key，成本最低。
  - **自建代理**：App 走自己的域名/云函数，服务端持 Key，做限流和费用上限；需要域名、备案、服务器。
  - **内置 Key**：只适合内部测试，不能公开上架。
  - 建议 v1 用 BYOK + 本地模式；有用户量后再上代理。
- [ ] **D4 版本号**：建议首个商店版用 `1.0.0+100` 或 `0.9.0+22`，不要用 `0.8.0+21` 的 beta 观感；versionCode 必须大于 21。
- [ ] **D5 名称/包名**：确认 `Sift` 在各商店可注册、不侵权；包名 `com.sift.sift` 上架后不能改，先定死。

## 2. P0 阻断项（不完成不要提审）

- [ ] **P0-1 Android release 签名**：当前 `android/app/build.gradle.kts` 的 release 仍 `signingConfig = signingConfigs.getByName("debug")`。生成 upload keystore，配置 `signingConfigs.release`，删除 debug 签名。
- [ ] **P0-2 移除内置 Key**：`tools/build_release.ps1` 把 `SIFT_API_KEY` 写进 APK；公开包改为 BYOK 或代理，构建脚本不再接收明文 Key。
- [ ] **P0-3 HTTPS-only**：`AndroidManifest.xml` 当前 `usesCleartextTraffic="true"`；源目录有 2 个 `http://` 源（BAIR Blog、人民网科技）。改为 HTTPS 或移除，配置 network security config。
- [ ] **P0-4 隐私首启**：当前没有隐私弹窗，启动即初始化内容库/网络。首次启动先展示隐私政策，用户同意后才请求网络、读取本地画像。
- [ ] **P0-5 HarmonyOS 发布签名**：`ohos/build-profile.json5` 的 `signingConfigs` 为空，只能出 unsigned HAP；按 AGC 申请 `.p12/.cer/.p7b`，配置 release 签名。
- [ ] **P0-6 HarmonyOS arm64 `.app`**：当前只验证 x64 模拟器。构建 `ohos-arm64`，用 DevEco `Build > Build Hap(s)/APP(s) > Build APP(s)` 出签名 `.app`；AppGallery 不收 debug HAP。
- [ ] **P0-7 HarmonyOS KeyStore**：`lib/services/key_store.dart` 在 OHOS 用未加密 JSON。接 HUKS，或换一个兼容 Dart 3.12 的 secure storage 实现；公开版不能把 API Key 明文放沙箱。
- [ ] **P0-8 合规三件套**：APP 备案、隐私政策可访问 URL、软著/电子版权证明。没有这三样，国内商店基本无法提交。

## 3. 合规与账号（第一周启动，长周期并行）

### 3.1 开发者账号

- [ ] **A1 华为开发者联盟**：实名认证，开通 AppGallery Connect；Android 应用和 HarmonyOS 应用是两个应用记录，可共用账号。
- [ ] **A2 其他 Android 商店**：小米、OPPO、vivo、荣耀、应用宝（腾讯开放平台）逐个注册/实名。
- [ ] **A3 主体一致性**：开发者实名名称、软著著作权人、APP 备案主体、商店收款/发票主体保持一致；不一致会要求授权书。

### 3.2 资质

- [ ] **A4 软著/电子版权**：中国版权保护中心申请软著（常见 30–60 个工作日），或先办电子版权认证；证书名称/简称要与上架名称一致。
- [ ] **A5 APP 备案**：通过华为云/阿里云/腾讯云等接入商提交；准备包名、公钥、证书 MD5、域名、隐私政策页；常见 1–20 个工作日。**先做 Android keystore，才能提供签名信息。**
- [ ] **A6 新闻资质确认**：拿 D2 的定位去问属地网信办/律师；若被认定为互联网新闻信息服务，先办许可证或改产品形态。
- [ ] **A7 AI 合规**：AI 摘要属于生成式 AI 功能。准备 AI 标识、AI 功能声明、第三方模型数据处理说明；按属地要求确认是否要做安全评估/算法备案。
- [ ] **A8 商标/名称检索**：至少查“Sift”在应用商店、商标网、域名是否冲突；应用名不要用“AI助手”这类泛称。
- [ ] **A9 公安备案**：APP 上线后 30 日内完成全国互联网安全管理服务平台备案（按属地要求）。

### 3.3 隐私与内容

- [ ] **A10 隐私政策**：写清收集的数据（API Key、阅读画像、收藏/稍后再看、设备语言）、用途、存储位置、第三方模型/服务商、删除方式、联系方式；准备可公网访问的 URL。
- [ ] **A11 用户协议**：明确内容来源、版权归属、AI 摘要标识、免责声明、禁止利用应用抓取侵权内容。
- [ ] **A12 SDK/权限清单**：列出 `http`、`path_provider`、`cached_network_image_ce`、`flutter_secure_storage`、`url_launcher` 等；当前只有 INTERNET 权限，保持最小化。
- [ ] **A13 首启隐私弹窗**：同意前不初始化网络、不读取设备标识、不写画像；拒绝后仍可看隐私政策，不循环弹窗。
- [ ] **A14 备案编号展示**：设置/关于页显著位置展示 APP 备案号，并链接工信部备案查询系统。
- [ ] **A15 AI 摘要标识**：所有模型改写摘要加“AI 摘要”标识；设置里可切回源站摘要；不能把 AI 改写伪装成原文。
- [ ] **A16 内容治理**：源清单版权/可用性审计；加“屏蔽此源/举报”入口；准备下架源和删除内容的流程；保留来源、原文链接和作者信息。
- [ ] **A17 客服/投诉渠道**：准备可用的邮箱/表单；商店审核会实际点开。

## 4. Android 技术收口

- [ ] **B1 Keystore**：`keytool` 生成 upload keystore，放仓库外；`key.properties` 加入 `.gitignore`；备份密钥和密码。
- [ ] **B2 签名配置**：`android/app/build.gradle.kts` 增加 `signingConfigs.release`，release 指向它；确认 `flutter build apk --release` 输出的是 release 证书。
- [ ] **B3 网络加固**：移除 `usesCleartextTraffic="true"`；加 `network_security_config`；把 2 个 HTTP 源换 HTTPS 或删除；检查所有请求是否都走 HTTPS。
- [ ] **B4 Manifest 加固**：`allowBackup="false"`（避免 API Key 被系统备份）、`fullBackupContent="false"`、`dataExtractionRules`；保留启动 Activity 的 exported；补浏览器 `queries`。
- [ ] **B5 品牌资源**：当前 Android 图标仅 0.4–1.4 KB、OHOS 图标约 1 KB，明显偏小；按商店规格重做自适应图标、启动图、512×512 图标。
- [ ] **B6 目标 API / 64 位**：按各商店 2026 年要求核对 targetSdk（通常至少 35，以后台为准）；打 universal APK，确认包含 arm64-v8a；不要只出 x86_64。
- [ ] **B7 首次启动**：加“跳过模型配置，先用本地排序”；不要强制填 Key；审核员无 Key 也能看到首页、阅读、收藏、设置。
- [ ] **B8 清理遗留**：`AppSettings.defaultServerUrl` 仍指向 `https://api.sift.app`，`ApiClient` 基本未使用；确认不留死域名/旧后端依赖，避免隐私政策和实际请求不一致。
- [ ] **B9 回归测试**：Android 7/10/13/15/16，华为/小米/OPPO/vivo/荣耀各一台；覆盖首启、拒绝隐私、跳过 Key、刷新、阅读、外链、收藏、离线、弱网、Key 失效。
- [ ] **B10 构建验收**：`flutter analyze`、`flutter test`、`flutter build apk --release`；`apksigner verify --print-certs` 必须是 release 证书；`aapt dump badging` 核对包名/版本/targetSdk。
- [ ] **B11 商店素材**：图标 512、截图（真实界面、无三方水印）、应用介绍、短描述、分类、隐私政策 URL、软著/备案、客服邮箱。
- [ ] **B12 试点提审**：先选华为或小米一家，跑通审核和隐私检测；被拒后先修，不要同时铺六家。
- [ ] **B13 全量提审**：小米、OPPO、vivo、荣耀、应用宝；每次提审记录版本号、包 SHA256、审核意见。

## 5. HarmonyOS 技术收口

- [ ] **C1 发布签名**：DevEco 生成 `.p12` + `.csr`，AGC 申请 `.cer` + `.p7b`；在 `Project Structure > Signing Configs` 配置 release，取消自动签名。
- [ ] **C2 arm64 构建**：`flutter build hap --release --target-platform ohos-arm64` 验证；再用 DevEco `Build APP(s)` 生成签名 `.app`，不要上传 HAP。
- [ ] **C3 HUKS**：把 `KeyStore` 的 OHOS 分支换成 HUKS 加密；至少做到 Key 不以明文落盘，设置页能保存/清除。
- [ ] **C4 生产配置**：移除 `SIFT_LOCAL=true`；生产包用真实源和真实模型配置；不要内置 Key。
- [ ] **C5 首启/隐私**：HarmonyOS 首启隐私弹窗、备案号展示、AI 摘要标识与 Android 对齐。
- [ ] **C6 真机测试**：Mate/Pura 等 HarmonyOS 6/7 真机，arm64 安装、启动、阅读、外链、设置、深色模式、字体缩放、返回手势。
- [ ] **C7 视觉验收**：图标、启动图、截图、深色模式对比度（正文至少 4.5:1）、无默认 Flutter 图标。
- [ ] **C8 AGC 应用记录**：创建 HarmonyOS 应用，包名 `com.sift.sift`，分类、年龄分级、发布地区（中国大陆）。
- [ ] **C9 材料**：隐私政策 URL、隐私权限说明、软著/电子版权、APP 备案、AI 功能声明、版权证明、客服邮箱。
- [ ] **C10 上架自检**：上传 `.app` 后跑 AGC 云测试/上架自检，目标“已达标”；再提交审核。
- [ ] **C11 审核修复**：按驳回项逐条改；保留每次提交的包和审核记录。

## 6. 商店提交矩阵

| 商店 | 包 | 账号 | 关键材料 | 状态 |
| --- | --- | --- | --- | --- |
| 华为应用市场（Android） | APK | 华为开发者联盟 | 备案、版权、隐私、AI 声明 | ☐ |
| 小米应用商店 | APK | 小米开放平台 | 备案、版权、隐私 | ☐ |
| OPPO 软件商店 | APK | OPPO 开放平台 | 备案、版权、隐私 | ☐ |
| vivo 应用商店 | APK | vivo 开放平台 | 备案、版权、隐私 | ☐ |
| 荣耀应用市场 | APK | 荣耀开发者平台 | 备案、版权、隐私 | ☐ |
| 应用宝 | APK | 腾讯开放平台 | 备案、版权、隐私 | ☐ |
| 华为 AppGallery（HarmonyOS） | `.app` | 华为开发者联盟 | 备案、版权、隐私、AI 声明、`.app` 签名 | ☐ |

> 华为 Android 和 HarmonyOS 可共用开发者账号，但应用记录、包名、签名和审核是分开的。

## 7. 验收标准

### Android

- [ ] `apksigner verify --print-certs` 显示 release 证书，不是 debug。
- [ ] `aapt dump badging` 的 package=`com.sift.sift`、versionName/versionCode 正确、targetSdk 达标。
- [ ] 全新安装：先隐私弹窗；拒绝后不请求网络；同意后可跳过 Key 进入本地信息流。
- [ ] 首页、阅读页、外链、收藏、稍后再看、设置、离线缓存全部可用。
- [ ] 无 `usesCleartextTraffic=true`，无多余权限，无 API Key 明文日志。
- [ ] `flutter analyze` 无问题，78 项测试通过。

### HarmonyOS

- [ ] 签名 `.app` 可上传 AGC，自检“已达标”。
- [ ] arm64 真机安装/启动/阅读/外链/设置正常。
- [ ] HUKS 生效，`key_store.json` 不再出现明文 Key。
- [ ] 无 `SIFT_LOCAL`，生产配置可用。
- [ ] 深色模式、字体缩放、返回手势、隐私弹窗正常。

### 合规

- [ ] 隐私政策 URL 公网可打开，内容与实际 SDK/权限/数据流一致。
- [ ] APP 备案号在应用内展示并可查询。
- [ ] 软著/电子版权名称与上架名称一致。
- [ ] AI 摘要均有标识，华为后台 AI 功能声明已填写。
- [ ] 内容举报/源屏蔽/下架流程可用。

## 8. 建议顺序

1. **本周**：D1–D5 拍板；A1–A8 开始跑账号、软著、备案、新闻/AI 咨询；B1–B4 做 Android 签名和网络加固。
2. **第 2 周**：B5–B10 完成 Android 商店包；C1–C4 完成 HarmonyOS 签名、arm64、HUKS。
3. **第 3 周**：B11–B12 试点提审一家 Android 商店；C5–C10 准备 AppGallery 并自检。
4. **第 4 周起**：按驳回意见修复，逐步铺其他 Android 商店；软著/备案未下来前不要正式提交。

**关键路径不是写代码，是软著、APP 备案和新闻/AI 资质。** 这三项第一周就要启动，否则技术做完也会卡在提审。

## 9. 官方依据 / 材料入口

- 工信部《关于开展移动互联网应用程序备案工作的通知》：https://wap.miit.gov.cn/jgsj/xgj/wjfb/art/2023/art_dd783a581c9644a4aee10afa582811db.html
- 华为 HarmonyOS 应用发布（`.app`、签名、上架）：https://developer.huawei.com/consumer/cn/doc/harmonyos-guides-V14/ide-publish-app-V14
- 华为 AppGallery 发布应用（隐私、版权、AI 声明）：https://developer.huawei.com/consumer/en/doc/distribution/app/agc-help-releaseapkrpk-0000001106463276
- 华为应用市场审核指南：https://developer.huawei.com/consumer/cn/doc/App/50104-11
- 《互联网新闻信息服务管理规定》：https://www.cac.gov.cn/2017-05/02/c_1120902760.htm
- 《移动互联网应用程序信息服务管理规定》：https://www.cac.gov.cn/2022-06/14/c_1656821626455324.htm
- 腾讯云 APP 备案常见问题（域名/备案号）：https://cloud.tencent.com/document/product/243/97691
