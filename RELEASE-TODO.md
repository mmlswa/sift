# Sift 国内上架 TODO

> 基线：`0.8.6+26`（Android / HarmonyOS），2026-12-14。
> 目标：国内 Android 主流商店 + 华为 AppGallery。
> 使用方式：完成一项就把 `[ ]` 改成 `[x]`，并在行尾补 commit / 产物路径。不要回退 versionCode。

## 0. 当前进度

| 项目 | 状态 | 说明 |
| --- | --- | --- |
| Android 功能 / 测试 | ✅ | 0.8.6，`flutter analyze` 无问题，88 项测试通过 |
| Android 商店包 | 🟡 | upload key 已配置，APK 已签名；还缺商店账号、备案、软著 |
| Android 网络 / 隐私 | ✅ | HTTPS-only、network security config、首启隐私弹窗、无需 Key |
| Android 品牌资源 | ✅ | 自适应图标、512 图标、启动图沿用纸色；label 改「Sift 轻读」 |
| HarmonyOS 功能 | ✅ | 首页、阅读、设置、外链已在 x64 模拟器验证 |
| HarmonyOS 安全存储 | ✅ | Asset Store Kit 已在 x64 模拟器跑通保存 / 重启读取 / 清除；无明文 key_store.json |
| HarmonyOS 视觉 / 宽屏 | ✅ | 0.8.6：宽屏宽度上限、系统字号兜底、深色不反色、墨色主按钮、启动窗口纸色、西文弯引号拉直 |
| HarmonyOS 商店包 | ✅ | 0.8.6 arm64 `.app` 已签名并上传 AGC，合法性「已达标」 |
| 合规材料 | 🟡 | 隐私政策改为华为协议服务云托管（协议 ID `2105061217843299712`）；AI 声明不涉及；软著未办 |
| 商店账号 / 素材 | ✅ | 三张 0.8.3 时期截图已作废，改为 0.8.6 现场 4 张（首页/探索/阅读/设置），1080×1920 |
| GitHub / Release | ✅ | 0.8.7 已推到 `ohos/flutter-3.44`，并发布 [ohos-0.8.7](https://github.com/mmlswa/sift/releases/tag/ohos-0.8.7)：源码包 + SHA256SUMS |
| 0.8.7 离线 / 无障碍 | ✅ | 收藏后缓存全文（120 篇 / 3 MB）、阅读页优先读缓存、语义标签补齐；analyze 无问题，95 项测试通过 |
| 0.8.8 模拟器实测修复 | ✅ | Android 14 x64 AVD 跑通 0.8.8：GBK 源乱码、离线体积按字节、阅读时长、封面占位、占位摘要、进度语义全部修掉；analyze 无问题，104 项测试通过 |
| 0.8.8 出包 | ⬜ | 待出 Android arm64 APK + HarmonyOS arm64 `.app`，替换 AGC 上预审中的 0.8.6 |

**结论：6 条审核问题已全部整改；0.8.5 预审前撤审，改用 0.8.6 重出包并重新提交（版本状态「0.8.6 预审中」）。剩余外部依赖：软著（如需）、APP 备案、GitHub 推送。**

## 1. 0.8.3 已完成（代码侧）

### Android

- [x] **P0-1 release 签名**：`android/app/build.gradle.kts` 增加 `signingConfigs.release`，读取仓库外 `..\keys\key.properties`；没有 key 时不再回退 debug。
- [x] **P0-2 移除内置 Key**：`tools/build_release.ps1` 删除 `SIFT_API_KEY` / `SIFT_BASE_URL` / `SIFT_MODEL` 注入；公开包改 BYOK。
- [x] **P0-3 HTTPS-only**：删除 `usesCleartextTraffic="true"`；新增 `res/xml/network_security_config.xml`；BAIR Blog、人民网科技改为 HTTPS。
- [x] **P0-4 隐私首启**：新增 `lib/screens/privacy_screen.dart`；同意前不初始化信息流/网络；拒绝可退出。
- [x] **B1 Keystore**：`D:\dev\sift-demo\keys\sift-upload.jks` 已生成；`key.properties`、`credentials.txt` 在仓库外；`.gitignore` 已排除。
- [x] **B2 签名配置**：release 指向 upload key；`apksigner` 已确认不是 debug 证书。
- [x] **B3 网络加固**：明文流量关闭；2 个 HTTP 源清零；所有请求走 HTTPS。
- [x] **B4 Manifest 加固**：`allowBackup=false`、`fullBackupContent=false`、浏览器 `queries`。
- [x] **B5 品牌资源**：自适应图标 + 各密度 legacy 图标 + `dist/Sift-icon-512.png`。
- [x] **B7 首次启动**：新增“先不配置，用本地排序进入”；空 Key 也能进入首页。
- [x] **B8 清理遗留**：删除 `api_client.dart`、`embedded_config.dart`；移除 `api.sift.app` 默认地址。
- [x] **A13 首启隐私弹窗**：代码已落地；x64 模拟器已走查，Android 真机待回归。
- [x] **A15 AI 摘要标识**：卡片显示“AI 摘要”，设置可切回源站摘要。
- [x] **D3 Key 方案**：确定 BYOK + 本地模式。
- [x] **D4 版本号**：`0.8.3+23`，Android/OHOS 统一。

### HarmonyOS

- [x] **C3 安全存储**：新增 `SiftSecureStore.ets`，走 Asset Store Kit；旧 `key_store.json` 自动迁移并删除。
- [x] **C2 arm64 构建（HAP）**：`tool/ohos-build.ps1 -Release -Arm64` 已支持。
- [x] **C4 生产配置**：release 构建不再注入 `SIFT_LOCAL`；debug 演示包才带。
- [x] **C5 首启/隐私对齐**：隐私页、AI 标识、可跳过 Key 与 Android 共用 Dart 代码。
- [x] **版本升级**：`AppScope/app.json5` 到 `0.8.3` / versionCode `23`。
- [x] **图标**：`app_icon.png`、`icon.png` 已替换。

## 1.1 0.8.4 已完成（鸿蒙观感迭代）

- [x] **宽屏**：`PageFrame` 给首页 760 / 表单 720 / 阅读 680 的宽度上限，平板与折叠屏展开态不再把单列拉满。
- [x] **字号**：系统字号夹到 0.9–1.2，与应用内三档叠加后最大约 1.38 倍；新增 `test/layout_resilience_test.dart` 覆盖 1024dp + 1.38 倍。
- [x] **深色**：固定纸白 `ThemeMode.light`；ArkTS 主窗口与 `SystemChrome` 两处固定状态栏前景色。
- [x] **组件默认色**：`ColorScheme` primary 收成墨色、secondary 收成强调蓝；主按钮黑底白字 14 圆角，开关、进度条不再出现 M3 默认紫。
- [x] **启动窗口**：`start_window_background` 改 `#FBFBFD`，消除白闪。
- [x] **手势区**：浮动提示按 `MediaQuery.padding.bottom` 上抬，不压底部手势条。
- [x] **文案一致性**：隐私页生效日期改读 `AppInfo.privacyVersion`。

## 1.2 0.8.6 已完成（提交前最后一轮打磨）

- [x] **西文弯引号**：`lib/services/typography.dart` 新增 `fixApostrophes`，把拉丁文里的 U+2018/U+2019 拉直成 `'`（NotoSansSC 只有全角字形，`Xbox’s` 会显示成 `Xbox’ s`），中文 `“ ”` 不动；入口在 `DigestItem.fromJson` / `DigestItem.demo`，正文段落一并处理。
- [x] **隐私门禁页标题**：写死的 `'Sift'` 改 `AppInfo.displayName`（现显示「Sift 轻读」），删掉「清除模型 Key」文案。
- [x] **版本号**：`0.8.6+26`（`app_info.dart` / `pubspec.yaml` / `app.json5` 三处一致）。
- [x] **回归**：`flutter analyze` 无问题；`flutter test` 88 项通过（新增 `typography_test`、`setup_screen_test`）。
- [x] **AGC 动作**：撤销 0.8.5 审核 → 上传 0.8.6 `.app`（合法性已达标）→ 版本页选包切到 0.8.6 → 删除三张 0.8.3 时期截图、上传四张 1080×1920 新截图 → 保存草稿 → 智能预检通过 → 提交审核（状态「0.8.6 预审中」）。
- [x] **商店截图**：`dist/shots/{01-home,02-explore,03-read,04-settings}.png`，由模拟器 1256×2760 原图顶部对齐裁 9:16 后缩放。AGC 要求 9:16 且 ≥1080×1920，直接传 1256×2760 会报「图片尺寸不符合要求」。
- [x] **鸿蒙 0.8.6 提交**：版本状态「0.8.6 预审中」。
- [ ] **遗留**：软件包管理里仍有一条 996 解析失败记录（0.8.5 早期试包）；GitHub push 未做。

## 1.3 0.8.7 已完成（离线与无障碍）

- [x] **离线全文**：新增 `lib/services/article_cache.dart`；收藏 / 稍后再看后后台补抓正文，阅读页打开先查缓存，抓到的正文顺手落盘。
- [x] **缓存上限**：120 篇 / 3 MB，按最近使用淘汰，只存文字；设置页显示「离线全文 · N 篇 · X MB」，可单独清理。
- [x] **阅读页标识**：元信息增加「已缓存全文」，离线打开不再停在「正在补齐全文…」。
- [x] **无障碍**：返回、收藏、稍后再看、原文、封面、阅读进度补 `Semantics` 中文标签与选中状态；卡片标题标记题层级；顶部栏目切页补 button + selected。
- [x] **版本**：`0.8.7+27`（`app_info.dart` / `pubspec.yaml` / `app.json5` 三处一致）。
- [x] **回归**：`flutter analyze` 无问题；`flutter test` 95 项通过（新增 `article_cache_test` 6 项、`reading_screen_test` 1 项）。
- [ ] **0.8.7 出包**：Android APK 与 HarmonyOS arm64 `.app` 尚未重出，需按 0.8.6 流程重签后再传 AGC。

## 2. P0 剩余阻断项（外部依赖）

- [x] **P0-5 HarmonyOS 发布签名**：已用 EC（secp256r1）生成 `.p12/.csr`，AGC 个人账号申请发布证书 `sift-release` 和发布 Profile；材料在 `D:\dev\sift-demo\keys\harmony`。AGC APP ID `6917624065513343658`。
- [x] **P0-6 HarmonyOS 签名 `.app`**：`Sift-0.8.3-ohos-arm64-release.app` 已用 `hap-sign-tool` 签名并通过 `verify-app`；SHA256 `563c97cb3f0bd7f3a2f1c6d9fb9c5090921e8d17209701ebc085ba3e81971e73`。
- [ ] **P0-8 合规三件套**：APP 备案、隐私政策公网 URL、软著/电子版权证明。
- [ ] **A5 APP 备案**：通过华为云/阿里云/腾讯云接入商提交；准备包名、公钥、证书 MD5、域名、隐私政策页。**Android keystore 已就绪，可提供签名信息。**
- [ ] **A4 软著/电子版权**：中国版权保护中心或电子版权认证；名称/简称与上架名称一致。
- [ ] **A10 隐私政策正式版**：把 `docs/privacy-policy.md` 的运营主体、邮箱、备案号补全，并部署到可公网访问的 HTTPS URL。
- [ ] **A11 用户协议正式版**：同上，补主体和联系方式。
- [ ] **A14 备案号展示**：设置/关于页展示 APP 备案号，并链接工信部备案查询系统。
- [ ] **A17 客服/投诉渠道**：准备可用邮箱/表单；商店审核会实际点开。

## 3. 先拍板（1–2 天）

- [ ] **D1 主体**：个人开发者、个体工商户还是公司？个人账号可上架免费应用，但新闻、支付、推送等能力受限；公司主体更适合长期运营。
- [ ] **D2 产品定位**：工具型 RSS 阅读器，还是资讯产品？这决定要不要新闻许可证。
  - **工具型**：默认空源或只留少量示例，用户自行导入 RSS；AI 摘要默认关闭或强标识；不提供编辑推荐。合规成本最低。
  - **资讯型**：保留 152 个预置源 + 推荐流 + AI 摘要。按现行规定，向公众提供新闻信息转载/传播服务可能需要《互联网新闻信息服务许可证》。
  - 建议先找属地网信办或律师确认，再决定是否保留预置新闻源。
- [ ] **D5 名称/包名**：确认 `Sift` 在各商店可注册、不侵权；包名 `com.sift.sift` 上架后不能改。
- [ ] **D6 新闻/AI 定性**：拿 D2 的定位去问属地网信办/律师；确认是否需要新闻许可证、AI 安全评估/算法备案。

## 4. 账号与资质（第一周启动，长周期并行）

### 4.1 开发者账号

- [ ] **A1 华为开发者联盟**：实名认证，开通 AppGallery Connect；Android 应用和 HarmonyOS 应用是两个应用记录，可共用账号。
- [ ] **A2 其他 Android 商店**：小米、OPPO、vivo、荣耀、应用宝（腾讯开放平台）逐个注册/实名。
- [ ] **A3 主体一致性**：开发者实名名称、软著著作权人、APP 备案主体、商店收款/发票主体保持一致；不一致会要求授权书。

### 4.2 资质

- [ ] **A6 新闻资质确认**：按 D2 结论办理许可证或改产品形态。
- [ ] **A7 AI 合规**：准备 AI 标识、AI 功能声明、第三方模型数据处理说明；按属地要求确认是否要做安全评估/算法备案。
- [ ] **A8 商标/名称检索**：查“Sift”在应用商店、商标网、域名是否冲突。
- [ ] **A9 公安备案**：APP 上线后 30 日内完成全国互联网安全管理服务平台备案（按属地要求）。

### 4.3 隐私与内容

- [ ] **A12 SDK/权限清单**：列出 `http`、`path_provider`、`cached_network_image_ce`、`flutter_secure_storage`、`url_launcher` 等；当前只有 INTERNET 权限。
- [ ] **A16 内容治理**：源清单版权/可用性审计；加“屏蔽此源/举报”入口；准备下架源和删除内容流程；保留来源、原文链接和作者信息。

## 5. Android 收口与验收

- [ ] **B6 目标 API / 64 位**：当前 targetSdk `36`、universal APK 含 `arm64-v8a` / `armeabi-v7a` / `x86_64`；按各商店 2026 年要求复核。
- [ ] **B9 回归测试**：Android 7/10/13/15/16，华为/小米/OPPO/vivo/荣耀各一台；覆盖首启、拒绝隐私、跳过 Key、刷新、阅读、外链、收藏、离线、弱网、Key 失效。
- [x] **B10 构建验收**：`flutter analyze`、`flutter test`、`flutter build apk --release`；`apksigner verify --print-certs` 必须是 upload key；`aapt dump badging` 核对包名/版本/targetSdk。已完成，见 `app/RELEASE-0.8.3.md`。
- [ ] **B11 商店素材**：图标 512、截图（真实界面、无三方水印）、应用介绍、短描述、分类、隐私政策 URL、软著/备案、客服邮箱。
- [ ] **B12 试点提审**：先选华为或小米一家，跑通审核和隐私检测；被拒后先修，不要同时铺六家。
- [ ] **B13 全量提审**：小米、OPPO、vivo、荣耀、应用宝；每次提审记录版本号、包 SHA256、审核意见。

## 6. HarmonyOS 收口与验收

- [~] **C1 DevEco 签名配置**：发布证书、Profile、`.p12` 已齐，CLI 已签名验证；`ohos/build-profile.json5` 的 `signingConfigs` 仍为空，DevEco 内手动签名可后续补。
- [x] **C2 签名 `.app`**：arm64 release `.app` 已生成并签名，`verify-app` 通过；路径 `dist\Sift-0.8.3-ohos-arm64-release.app`。
- [~] **C6 真机测试**：x64 模拟器已完成 0.8.4 走查（首页/阅读/设置/大字号/深色/返回）；Mate/Pura 等 HarmonyOS 6/7 真机的 arm64 安装与回归仍待做。
- [x] **C7 视觉验收（模拟器）**：图标、启动图纸色、深色不反色、正文墨色对纸白对比度充足、无默认 Flutter 图标；宽屏/折叠屏真机截图待补。
- [~] **C8 AGC 应用记录**：APP ID `6917624065513343658` 已创建；应用发布记录、分类、年龄分级、发布地区待建。
- [ ] **C9 材料**：隐私政策 URL、隐私权限说明、软著/电子版权、APP 备案、AI 功能声明、版权证明、客服邮箱。
- [ ] **C10 上架自检**：上传 `.app` 后跑 AGC 云测试/上架自检，目标“已达标”；再提交审核。
- [ ] **C11 审核修复**：按驳回项逐条改；保留每次提交的包和审核记录。

## 7. 商店提交矩阵

| 商店 | 包 | 账号 | 关键材料 | 状态 |
| --- | --- | --- | --- | --- |
| 华为应用市场（Android） | APK | 华为开发者联盟 | 备案、版权、隐私、AI 声明 | ☐ |
| 小米应用商店 | APK | 小米开放平台 | 备案、版权、隐私 | ☐ |
| OPPO 软件商店 | APK | OPPO 开放平台 | 备案、版权、隐私 | ☐ |
| vivo 应用商店 | APK | vivo 开放平台 | 备案、版权、隐私 | ☐ |
| 荣耀应用市场 | APK | 荣耀开发者平台 | 备案、版权、隐私 | ☐ |
| 应用宝 | APK | 腾讯开放平台 | 备案、版权、隐私 | ☐ |
| 华为 AppGallery（HarmonyOS） | `.app` | 华为开发者联盟 | 备案、版权、隐私、AI 声明、`.app` 签名 | 🟡 签名材料与 `.app` 已就绪，待备案/软著/隐私 URL/提审 |

> 华为 Android 和 HarmonyOS 可共用开发者账号，但应用记录、包名、签名和审核是分开的。

## 8. 验收标准

### Android

- [ ] `apksigner verify --print-certs` 显示 upload key 证书，不是 debug。
- [ ] `aapt dump badging` 的 package=`com.sift.sift`、versionName=`0.8.4`、versionCode=`24`、targetSdk=`36`。
- [ ] 全新安装：先隐私弹窗；拒绝后不请求网络；同意后可跳过 Key 进入本地信息流。
- [ ] 首页、阅读页、外链、收藏、稍后再看、设置、离线缓存全部可用。
- [ ] 无 `usesCleartextTraffic=true`，无多余权限，无 API Key 明文日志。
- [ ] `flutter analyze` 无问题，83 项测试通过。

### HarmonyOS

- [ ] 签名 `.app` 可上传 AGC，自检“已达标”。
- [ ] arm64 真机安装/启动/阅读/外链/设置正常。
- [x] Asset Store 生效，`key_store.json` 不再出现明文 Key（x64 模拟器已验证保存/重启读取/清除）。
- [x] 无 `SIFT_LOCAL`，生产配置可用（release 构建不含演示开关）。
- [x] 深色模式、字体缩放、返回手势、隐私弹窗正常（x64 模拟器 0.8.4 走查）。

### 合规

- [ ] 隐私政策 URL 公网可打开，内容与实际 SDK/权限/数据流一致。
- [ ] APP 备案号在应用内展示并可查询。
- [ ] 软著/电子版权名称与上架名称一致。
- [ ] AI 摘要均有标识，华为后台 AI 功能声明已填写。
- [ ] 内容举报/源屏蔽/下架流程可用。

## 9. 建议顺序

1. **本周**：D1–D6 拍板；A1–A8 开始跑账号、软著、备案、新闻/AI 咨询。
2. **第 2 周**：B9–B10 完成 Android 真机回归；C1–C2 完成鸿蒙签名 `.app`；C6 真机验证。
3. **第 3 周**：B11–B12 试点提审一家 Android 商店；C8–C10 准备 AppGallery 并自检。
4. **第 4 周起**：按驳回意见修复，逐步铺其他 Android 商店；软著/备案未下来前不要正式提交。

**关键路径不是写代码，是软著、APP 备案和新闻/AI 资质。** 这三项第一周就要启动，否则技术做完也会卡在提审。

## 10. 0.8.4 交付物索引

| 产物 | 路径 | 字节 | SHA256 |
| --- | --- | --- | --- |
| HarmonyOS x64 debug | `dist/Sift-0.8.4-ohos-x64-debug.hap` | 126,832,046 | `8482117E68DB719543FC548C426BBD7621A02EE28DD2C98A9C8AFBDE459B0E1C` |
| HarmonyOS x64 release | `dist/Sift-0.8.4-ohos-x64-release.hap` | 29,140,354 | `D50090FEF4A4108090E1B205910D2DC3C3F7782DE85D6F0BCCFB1C8018A5C3BF` |
| HarmonyOS arm64 release | `dist/Sift-0.8.4-ohos-arm64-release.hap` | 26,578,449 | `3B015089550172866E29A03A2BB1EA791AE9F6C5FD352BFC028E9716E18BDD08` |

- 发布说明：`app/RELEASE-0.8.4.md`、`app/RELEASE-0.8.4-ohos.md`
- 运行验证：`app/docs/ohos-runtime-verification.md`
- 签名 `.app`：0.8.3 的 `.app` 不能复用，需在 DevEco 用同一发布证书对 0.8.4 重新 `Build APP(s)`。
- Android：本轮未重出 APK；重出时版本自动为 `0.8.4+24`。

## 10. 0.8.6 交付物索引

| 产物 | 路径 | 字节 | SHA256 |
| --- | --- | --- | --- |
| HarmonyOS arm64 release `.app`（已传 AGC） | `dist/Sift-0.8.6-ohos-arm64-release.app` | 12,884,851 | `189569F5DE59FEDA21F4C5041CE330183C8CAD556864C97AC24083F488E058B2` |
| HarmonyOS arm64 release HAP（签名前） | `dist/Sift-0.8.6-ohos-arm64-release-unsigned.hap` | 25,644,166 | 见文件 |
| HarmonyOS x64 debug（演示数据） | `dist/Sift-0.8.6-ohos-x64-debug.hap` | 126,842,143 | `6D16ABB2E2C124C4937F1547E8A0E6F8ECF27BCA1F5AFE87F46A7A2E895382EB` |
| 商店截图（1080×1920） | `dist/shots/01-home.png` … `04-settings.png` | 0.35–1.0 MB | 见目录 |

- 发布说明：`app/RELEASE-0.8.6.md`
- `.app` 结构：内层 HAP 必须命名 `entry-default.hap`，与 `pack.info`、`pac.json` 一起 `app_packing_tool --mode app`，否则 AGC 报 996「软件包解析失败」。

## 10.1 0.8.3 交付物索引

| 产物 | 路径 | 字节 | SHA256 |
| --- | --- | --- | --- |
| Android APK | `dist/Sift-0.8.3.apk` | 55,641,950 | `563939C0849250E3A499EB515B70A18F072CAB527ED64324EF38FD445BECED03` |
| Android 源码 | `dist/Sift-0.8.3-source.zip` | 约 7.4 MB | 见 `dist/SHA256SUMS.txt` |
| Android 商店图标 | `dist/Sift-icon-512.png` | 360,737 | `D864FD584510254E3F86DFA8046DB83DE3B9E23B4B92624E1E89B6C3862BB2A8` |
| HarmonyOS x64 debug | `dist/Sift-0.8.3-ohos-x64-debug.hap` | 126,795,859 | `022C21A2C4FA570F15CC8DBA59916218A12E5E51BC47AB786F1ECD90E15D027D` |
| HarmonyOS x64 release | `dist/Sift-0.8.3-ohos-x64-release.hap` | 29,123,686 | `BFD3795D0EC42CE0A1FCDBEA981D023A481B156C3560B1A4ED981B23D1671C3F` |
| HarmonyOS arm64 release | `dist/Sift-0.8.3-ohos-arm64-release.hap` | 26,561,781 | `682CD57B685AD28D4B7A276312DA85383231FCC1F46C4EC182FF3C1EEAF84A50` |

- Android 签名：`keys/sift-upload.jks`（仓库外，需离线备份；证书 SHA-256 `d83e7a76d2fd563cae3c284f049af1e4f4c7102a0914534799773890f85930db`）
- 发布说明：`app/RELEASE-0.8.3.md`、`app/RELEASE-0.8.3-ohos.md`
- 隐私/协议草案：`docs/privacy-policy.md`、`docs/user-agreement.md`

## 11. 官方依据 / 材料入口

- 工信部《关于开展移动互联网应用程序备案工作的通知》：https://wap.miit.gov.cn/jgsj/xgj/wjfb/art/2023/art_dd783a581c9644a4aee10afa582811db.html
- 华为 HarmonyOS 应用发布（`.app`、签名、上架）：https://developer.huawei.com/consumer/cn/doc/harmonyos-guides-V14/ide-publish-app-V14
- 华为 AppGallery 发布应用（隐私、版权、AI 声明）：https://developer.huawei.com/consumer/en/doc/distribution/app/agc-help-releaseapkrpk-0000001106463276
- 华为应用市场审核指南：https://developer.huawei.com/consumer/cn/doc/App/50104-11
- 《互联网新闻信息服务管理规定》：https://www.cac.gov.cn/2017-05/02/c_1120902760.htm
- 《移动互联网应用程序信息服务管理规定》：https://www.cac.gov.cn/2022-06/14/c_1656821626455324.htm
- 腾讯云 APP 备案常见问题（域名/备案号）：https://cloud.tencent.com/document/product/243/97691
