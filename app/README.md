<div align="center">
  <img src="docs/hero.png" alt="Sift — 把 RSS 重新排成一本只属于你的杂志" width="100%">
</div>

<h1 align="center">Sift</h1>

<p align="center">
  <strong>把 152 个公开 RSS 源，排成一本只属于你的杂志。</strong>
</p>

<p align="center">
  本地抓取 · 本地排序 · 模型只挑种子 · 无账号 · 无云端内容库
</p>

<p align="center">
  <a href="https://flutter.dev"><img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white&style=flat-square"></a>
  <a href="https://developer.android.com"><img alt="Android" src="https://img.shields.io/badge/Android-7.0%2B-3DDC84?logo=android&logoColor=white&style=flat-square"></a>
  <img alt="HarmonyOS" src="https://img.shields.io/badge/HarmonyOS-Flutter--OH%203.44-5F6F57?style=flat-square">
  <a href="RELEASE-0.8.8.md"><img alt="Version" src="https://img.shields.io/badge/version-0.8.8-5F6F57?style=flat-square"></a>
  <img alt="Tests" src="https://img.shields.io/badge/tests-103%20passed-5F6F57?style=flat-square">
</p>

<p align="center">
  <a href="RELEASE-0.8.8.md">0.8.8 更新</a> ·
  <a href="docs/ohos-plugin-audit.md">鸿蒙插件审计</a> ·
  <a href="docs/ohos-runtime-verification.md">鸿蒙运行验证</a> ·
  <a href="RELEASE-0.8.6.md">0.8.6 提审记录</a>
</p>

> 当前分支：`ohos/flutter-3.44`。0.8.7 补两块「用起来才知道缺」的地方：收藏/稍后再看的内容会在后台缓存全文，断网也能读；返回、收藏、封面、阅读进度都补了中文语义标签，读屏不再只念「按钮」。

## 界面

**Android**

<p align="center">
  <img src="docs/screenshots/feed.png" width="19%" alt="推荐卡片">
  <img src="docs/screenshots/reading.png" width="19%" alt="站内阅读">
  <img src="docs/screenshots/wide.png" width="19%" alt="超宽配图完整显示">
  <img src="docs/screenshots/text.png" width="19%" alt="连续流快讯">
  <img src="docs/screenshots/settings.png" width="19%" alt="设置">
</p>

<p align="center">
  <sub>连续流 · 站内阅读 · 超宽配图 · 快讯排版 · 设置</sub>
</p>

**HarmonyOS**

<p align="center">
  <img src="docs/screenshots/ohos/sift-ohos-home.jpeg" width="24%" alt="鸿蒙首页">
  <img src="docs/screenshots/ohos/sift-ohos-read.jpeg" width="24%" alt="鸿蒙阅读页">
  <img src="docs/screenshots/ohos/sift-settings.jpeg" width="24%" alt="鸿蒙设置页">
</p>

<p align="center">
  <sub>首页推荐流 · 阅读页 · 设置页</sub>
</p>

## 它是什么

Sift 是一个 **本地优先** 的 Flutter RSS 阅读器。它从随包的 152 个公开源里抓内容，优先抓设备系统语言的内容，在本机做标题分析、去重和排序，先排出约 40 条推荐 + 16 条探索。模型只从候选池里挑 8 + 6 条种子做改写，最终版面仍由本地排序器决定。

没有账号，也没有云端内容库。源、画像、收藏和阅读记录都留在本机。

## 为什么做这个

RSS 没死，只是大多数阅读器把“未读”变成了另一种工作。Sift 想先把“现在能读什么”准备好：打开先有约 40 条，滑到底继续补，不需要停在“没有更多了”。

- **打开就读**：不拦在兴趣选择、源订阅和问卷上。
- **一屏 2–4 条**：连续编辑部流，不是一屏一条的翻页卡片。
- **读得越多越像自己**：收藏、稍后再看、读完、快速划过都会进入画像，21 天半衰期。
- **模型不掌权**：模型只挑种子和改写摘要，排序、去重、版面都在本地。

## 功能

- **152 个随包源**，20 个分类，国内与海外混合；每轮轮转抓取 32 个，单源 4 秒超时。
- **系统语言优先**：源批次约 68% 来自系统语言；最终推荐约 75% 的软配额；不足时其他语言补位。
- **40 + 16 待读队列**：首轮本地排出 40 推荐 + 16 探索；旧版 8 + 6 缓存会被视为不完整并重新生成。
- **连续流 2–4 条**：Lead / Standard / Brief 三级卡片同列排列；无图快讯单列显示，不再两条并排塞满一屏。
- **触底续抓**：剩余不足约 8 页时自动补 12 + 6 条，按文章 ID 去重后追加；当前阅读位置不跳。
- **候选池先覆盖再排序**：每个领域、每个已抓取来源先留代表，再按分数补齐，避免小领域在模型前被淘汰。
- **站内阅读**：正文抓取成功就直接读；失败保留摘要和原文入口。
- **离线全文**：收藏 / 稍后再看时后台补抓正文，读过一遍的文章也会留一份；上限 120 篇 / 3 MB，按最近使用淘汰，设置里可一键清空。
- **无障碍**：返回、收藏、稍后再看、封面、阅读进度都有中文语义标签，卡片标题标为标题层级，读屏可以按标题跳读。
- **收藏 / 稍后再看**：左右滑或点卡片底部按钮，状态存在本机。
- **首页摘要**：可切换 AI 摘要 / 源站摘要；AI 摘要带明确标识，模型失败时保留本地内容。
- **图片自适应**：按宽高比、清晰度选择大图或侧图；图片失败自动收缩成快讯。
- **阅读画像**：收藏、稍后再看、读完会更新；行为权重平滑，21 天半衰期。
- **模型可替换**：默认 DeepSeek，也可以填任意 OpenAI 兼容接口。
- **缓存优先**：启动先读本地；5 分钟内不重复请求模型。

## 内容怎么流动

```mermaid
flowchart TD
    A["152 个随包源"] --> B["轮转抓取<br/>32 源 / 轮 · 系统语言优先"]
    B --> C["标题分析 · 去重"]
    C --> P["候选池<br/>模型候选 64 / 本地池 64"]
    P --> D["本地先排<br/>40 推荐 + 16 探索"]
    P --> F["模型挑选 8 + 6 条种子"]
    F --> G["标题 · 摘要改写"]
    G --> H["与本地池合并排序"]
    H --> R["合并后替换当前版面"]
    R --> I["卡片队列"]
    D --> I["卡片队列"]
    I --> J["剩余不足 8 页"]
    J --> K["续抓 12 + 6 条"]
    K --> I

    classDef local fill:#F7F3E8,stroke:#2B2B2B,stroke-width:1px,color:#1B1B1B;
    classDef model fill:#E8EEE4,stroke:#5F6F57,stroke-width:1px,color:#1B1B1B;
    class A,B,C,P,D,I,J,K,R local;
    class F,G,H model;
```

一次刷新分两段。前半段只在本机，决定先给你看什么；后半段才调用模型。模型只参与候选筛选和摘要改写，原文链接始终来自 RSS。

## HarmonyOS 移植

HarmonyOS 在独立分支 `ohos/flutter-3.44` 上推进，锁定 **Flutter-OH 3.44.9+ohos-1.0.0**，没有直接用 Android 的 Flutter 3.50 工程。

| 能力 | Android | HarmonyOS |
| --- | --- | --- |
| 路径与文件 | `path_provider 2.1.6` | `path_provider_ohos 2.2.1` |
| 网络图片缓存 | `cached_network_image 3.4.1` | `cached_network_image_ce 4.14.0` + `hive_ce` |
| Key 存储 | `flutter_secure_storage 9.2.4` | Asset Store Kit（`SiftSecureStore.ets`） |
| 外部浏览器 | `url_launcher 6.3.3` | `url_launcher_harmonyos 6.3.3` |

`flutter_secure_storage` 的 OHOS 端没有兼容 Dart 3.12 的实现，0.8.3 改为在 `EntryAbility` 注册 `com.sift.sift/secure_store` 通道，由 ArkTS 调用 **Asset Store Kit** 加密保存模型配置；旧版本 `key_store.json` 会在首次读取时迁移并删除。x64 模拟器已验证保存、强制停止后读取、清空 Key 三条路径，详见 [运行验证](docs/ohos-runtime-verification.md)。

### 构建 HarmonyOS

```powershell
cd app
.\tool\ohos-build.ps1                 # x64 debug，带 SIFT_LOCAL 演示源
.\tool\ohos-build.ps1 -Release        # x64 release，不带 SIFT_LOCAL
.\tool\ohos-build.ps1 -Release -Arm64  # arm64 release
.\tool\ohos-build.ps1 -Install        # 构建后安装到模拟器并启动
```

脚本固定 Flutter-OH 3.44.9，使用 `PUB_CACHE=D:\dev\pub-cache-real`。默认构建：

```text
--debug --target-platform ohos-x64 --dart-define=SIFT_LOCAL=true
```

`flutter build hap` 在未配置签名时会返回退出码 1，但会生成 unsigned HAP；脚本已兼容该情况。手工安装：

```powershell
hdc install -r ohos\entry\build\default\outputs\default\entry-default-unsigned.hap
hdc shell aa start -a EntryAbility -b com.sift.sift
```

0.8.4 HAP 产物：

- 包名 `com.sift.sift`，版本 `0.8.4` / versionCode `24`
- `dist/Sift-0.8.4-ohos-x64-debug.hap`：x64 模拟器验证包，未签名，带 `SIFT_LOCAL`
- `dist/Sift-0.8.4-ohos-x64-release.hap` / `dist/Sift-0.8.4-ohos-arm64-release.hap`：release 构建，未签名
- 正式上架需要华为发布证书 `.p12/.cer/.p7b`，用 DevEco `Build APP(s)` 重新生成签名 `.app`（0.8.3 的 `.app` 不能直接复用）

## 构建与运行（Android）

需要 Flutter 3.x、Dart 3.3+ 和 Android SDK。推荐与鸿蒙分支统一使用 Flutter-OH 3.44.9，避免 `pubspec.lock` 被更高版本 Dart 改写。

```bash
flutter pub get
flutter test
flutter run
```

发布构建使用 BYOK，不再把模型 Key 写进 APK：

```powershell
$env:FLUTTER_ROOT = "D:\dev\tools\flutter-ohos"
& '.\tools\build_release.ps1'
```

`tools/build_release.ps1` 会跑 analyze + test，再执行 `flutter build apk --release`。release 签名从仓库外的 `..\keys\key.properties` 读取，对应 `..\keys\sift-upload.jks`；没有 key.properties 时构建出的包不签名，避免误把 debug 包当商店包。

首次启动会先展示隐私政策；同意后可以填任意 OpenAI 兼容模型，也可以点“先不配置，用本地排序进入”。审核员不填 Key 也能看到首页、阅读、收藏、设置。模型调用费用由用户自己的服务商结算。

## 测试

```bash
flutter analyze
flutter test
```

当前结果：

- `flutter analyze`：No issues found
- `flutter test`：83 个测试通过

覆盖源目录、标题分析、去重、候选池覆盖、系统语言选源/排序、分页、图片尺寸/提取、卡片布局、连续流版式切分、阅读页回退、宽屏与大字号布局韧性，以及鸿蒙插件替换后的回归。

## 目录

```text
app/
├── lib/
│   ├── models/           内容条目、模型配置
│   ├── screens/          首页、阅读、收藏、设置、隐私首启、首次配置
│   ├── services/         抓取、排序、去重、画像、图片、KeyStore
│   └── widgets/          卡片、跟手滑动
├── android/              Android 工程（release 签名读取仓库外 keys/）
├── ohos/                 HarmonyOS 工程壳（EntryAbility / Asset Store / API 26）
├── assets/               演示内容、字体、源目录、关键词
├── docs/
│   ├── ohos-plugin-audit.md
│   └── screenshots/      Android / HarmonyOS 截图
├── tool/ohos-build.ps1   鸿蒙构建、安装、启动
├── test/                 79 个 Flutter 测试
└── pubspec.yaml
```

## 边界

- Sift 只做筛选和改写，不判断新闻真假；每条内容保留来源和原文链接。
- 首轮 40 条里只有 8 条推荐 + 6 条探索来自模型候选，其余由本地候选池排序补足；封面只补前 18 条窗口，后续条目可能沿用 RSS 原图或无图。
- 系统语言读取设备 locale，不跟随 App 内手动切换；在 `en-US` 模拟器上会优先英文源，这是预期行为。
- 模型调用费用由你的模型服务商结算。
- 图片和正文版权归原站，应用只做阅读展示。
- Android 没有云同步和多设备；HarmonyOS 当前提供 x64 / arm64 未签名 HAP，`.app` 需要华为发布证书。
- HarmonyOS 模型 Key 已走 Asset Store Kit；正文/图片缓存仍是应用私有目录，未做长时间缓存命中率和异常网络测试。
- 商店上架仍缺 APP 备案、软著、隐私政策公网 URL、新闻/AI 资质和开发者账号；这些是外部依赖，代码侧已尽量收口。
- 仓库里的 `server/` 是早期 FastAPI 原型，App 已不依赖它。

## 版本

当前 `0.8.3`。这一版不改变信息流主界面，集中做上架前技术收口：

- Android release 改为 upload key 签名，构建脚本不再注入模型 Key；
- 移除明文流量和 2 个 HTTP 源，补 network security config、`allowBackup=false`；
- 首启隐私政策闸门，同意后才初始化网络；首次配置可跳过模型 Key；
- AI 改写摘要加“AI 摘要”标识，设置里可切回源站摘要；
- 重做 Android 自适应图标和 OHOS 图标；
- HarmonyOS 升级到 0.8.3 / versionCode 23，模型 Key 改用 Asset Store Kit 加密，补 arm64 构建脚本。

详细记录见 [RELEASE-0.8.3.md](RELEASE-0.8.3.md)，鸿蒙构建见 [RELEASE-0.8.3-ohos.md](RELEASE-0.8.3-ohos.md)。

## 发布

国内 Android 商店和华为 AppGallery 的上架流程、签名、隐私、备案与验收清单见 [RELEASE-TODO.md](../RELEASE-TODO.md)。

## 关于

Sift 是一个个人项目。界面和交互参考了 [ReadYou](https://github.com/Ashinch/ReadYou)、[Capy Reader](https://github.com/jocmp/capyreader) 和 [Feeder](https://gitlab.com/spacecowboy/Feeder)。如果你也在用 RSS，欢迎在 [Issues](https://github.com/mmlswa/sift/issues) 里提建议。

仓库暂未选择开源许可，保留所有权利。如需引用或二次分发，请先联系作者。
