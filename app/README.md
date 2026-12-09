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
  <a href="RELEASE-0.8.0.md"><img alt="Version" src="https://img.shields.io/badge/version-0.8.0-5F6F57?style=flat-square"></a>
  <img alt="Tests" src="https://img.shields.io/badge/tests-78%20passed-5F6F57?style=flat-square">
</p>

<p align="center">
  <a href="https://github.com/mmlswa/sift/releases/tag/ohos-0.8.0">下载 HarmonyOS HAP</a> ·
  <a href="docs/ohos-plugin-audit.md">鸿蒙插件审计</a> ·
  <a href="RELEASE-0.8.0.md">0.8.0 更新</a> ·
  <a href="RELEASE-0.8.0-ohos.md">鸿蒙移植说明</a>
</p>

> 当前分支：`ohos/flutter-3.44`。Android 0.8.0 代码保持可用；HarmonyOS 已完成首页、阅读页、设置页和外链验证，目前是 x64 模拟器未签名包。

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
- **收藏 / 稍后再看**：左右滑或点卡片底部按钮，状态存在本机。
- **首页摘要**：可切换模型总结 / 源站摘要；模型失败时保留本地内容。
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
| Key 存储 | `flutter_secure_storage 9.2.4` | 应用沙箱 JSON 降级，**未加密** |
| 外部浏览器 | `url_launcher 6.3.3` | `url_launcher_harmonyos 6.3.3` |

`flutter_secure_storage` 的 OHOS 端没有兼容 Dart 3.12 的实现，所以当前只做到“文件不进入公共存储、不写日志”，不能当成正式安全存储。正式版需要换 HUKS 或自写插件。

### 构建 HarmonyOS

```powershell
cd app
.\tool\ohos-build.ps1 -Install
```

脚本固定 Flutter-OH 3.44.9，使用 `PUB_CACHE=D:\dev\pub-cache-real`，默认构建：

```text
--debug --target-platform ohos-x64 --dart-define=SIFT_LOCAL=true
```

`flutter build hap` 在未配置签名时会返回退出码 1，但会生成 unsigned HAP；脚本已兼容该情况。手工安装：

```powershell
hdc install -r ohos\entry\build\default\outputs\default\entry-default-unsigned.hap
hdc shell aa start -a EntryAbility -b com.sift.sift
```

当前 HAP：

- 包名 `com.sift.sift`，版本 `0.8.0` / versionCode `21`
- 大小 `126,043,786` 字节
- SHA256 `e0d8480778b637c55ec7cce0f3ac801cdf8aa6da5c31d35fe1d8f7116f9ceaa2`
- 未签名，仅验证 x86_64 模拟器
- 使用 `SIFT_LOCAL=true`，首页读取内置演示内容，不连生产后端

## 构建与运行（Android）

需要 Flutter 3.x、Dart 3.3+ 和 Android SDK。

```bash
flutter pub get
flutter test
flutter run
```

打包时通过环境变量注入模型配置：

```powershell
$env:FLUTTER_ROOT = "<Flutter SDK 路径>"
$env:SIFT_API_KEY = "sk-..."
$env:SIFT_BASE_URL = "https://api.deepseek.com"
$env:SIFT_MODEL = "deepseek-flash"
& '.\tools\build_release.ps1'
```

不注入 Key 的构建会进入首次配置页。分发包把地址、模型名和 Key 通过 `--dart-define` 写进 APK；Key 也会存进系统安全存储，但不会进入仓库。

## 测试

```bash
flutter analyze
flutter test
```

当前结果：

- `flutter analyze`：No issues found
- `flutter test`：78 个测试通过

覆盖源目录、标题分析、去重、候选池覆盖、系统语言选源/排序、分页、图片尺寸/提取、卡片布局、连续流版式切分、阅读页回退和鸿蒙插件替换后的回归。

## 目录

```text
app/
├── lib/
│   ├── models/           内容条目、模型配置
│   ├── screens/          首页、阅读、收藏、设置、首次配置
│   ├── services/         抓取、排序、去重、画像、图片、KeyStore
│   └── widgets/          卡片、跟手滑动
├── android/              Android 工程
├── ohos/                 HarmonyOS 工程壳（EntryAbility / API 26）
├── assets/               演示内容、字体、源目录、关键词
├── docs/
│   ├── ohos-plugin-audit.md
│   └── screenshots/      Android / HarmonyOS 截图
├── tool/ohos-build.ps1   鸿蒙构建、安装、启动
├── test/                 78 个 Flutter 测试
└── pubspec.yaml
```

## 边界

- Sift 只做筛选和改写，不判断新闻真假；每条内容保留来源和原文链接。
- 首轮 40 条里只有 8 条推荐 + 6 条探索来自模型候选，其余由本地候选池排序补足；封面只补前 18 条窗口，后续条目可能沿用 RSS 原图或无图。
- 系统语言读取设备 locale，不跟随 App 内手动切换；在 `en-US` 模拟器上会优先英文源，这是预期行为。
- 模型调用费用由你的模型服务商结算。
- 图片和正文版权归原站，应用只做阅读展示。
- Android 没有云同步和多设备；HarmonyOS 目前只有 x64 模拟器未签名包，没有 arm64 真机包。
- HarmonyOS 的 `flutter_secure_storage` 是沙箱 JSON 降级，不是加密存储；`cached_network_image_ce` 还没有做长时间缓存命中率和异常网络测试。
- 仓库里的 `server/` 是早期 FastAPI 原型，App 已不依赖它。

## 版本

当前 `0.8.0`。这一版把全屏 `PageView` 改成连续编辑部流：一屏约 2–4 条，Lead / Standard / Brief 三级卡片，标题和摘要不再垂直居中，首页去掉 hashtag 和推荐理由；保留 40 + 16 队列、触底续抓和左右滑收藏/稍后再看。详细记录见 [RELEASE-0.8.0.md](RELEASE-0.8.0.md)，鸿蒙移植见 [RELEASE-0.8.0-ohos.md](RELEASE-0.8.0-ohos.md)。

## 发布

国内 Android 商店和华为 AppGallery 的上架流程、签名、隐私、备案与验收清单见 [RELEASE-TODO.md](../RELEASE-TODO.md)。

## 关于

Sift 是一个个人项目。界面和交互参考了 [ReadYou](https://github.com/Ashinch/ReadYou)、[Capy Reader](https://github.com/jocmp/capyreader) 和 [Feeder](https://gitlab.com/spacecowboy/Feeder)。如果你也在用 RSS，欢迎在 [Issues](https://github.com/mmlswa/sift/issues) 里提建议。

仓库暂未选择开源许可，保留所有权利。如需引用或二次分发，请先联系作者。
