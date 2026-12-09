<div align="center">
  <img src="docs/hero.png" alt="Sift — 把 RSS 重新排成一本只属于你的杂志" width="100%">
</div>

<p align="center">
  <a href="https://flutter.dev"><img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white&style=flat-square"></a>
  <a href="https://developer.android.com"><img alt="Android" src="https://img.shields.io/badge/Android-7.0%2B-3DDC84?logo=android&logoColor=white&style=flat-square"></a>
  <a href="RELEASE-0.8.0.md"><img alt="Version" src="https://img.shields.io/badge/version-0.8.0-5F6F57?style=flat-square"></a>
  <img alt="Tests" src="https://img.shields.io/badge/tests-78%20passed-5F6F57?style=flat-square">
  <a href="https://github.com/mmlswa/sift"><img alt="GitHub" src="https://img.shields.io/badge/GitHub-mmlswa%2Fsift-181717?logo=github&style=flat-square"></a>
</p>

<p align="center">
  <sub>抓取在本地，排序在本地，读不完也没关系。</sub>
</p>

Sift 是一个 Flutter 写的 Android RSS 阅读器。它从随包的 152 个公开源里抓内容，优先抓设备系统语言的内容，在本机做标题分析、去重，先排出约 40 条推荐 + 16 条探索。模型只挑 8 + 6 条种子做改写，最终版面仍由本地排序器决定；首页按连续流排版，一屏通常 2–4 条，滑到接近末尾时再抓一小批追加到队列尾部。

没有账号，也没有云端内容库。源、画像、收藏和阅读记录都留在手机上。

## 界面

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

## 为什么做这个

RSS 没死，只是大多数阅读器把“未读”变成了另一种工作。Sift 想先把“现在能读什么”准备好：打开先有约 40 条，滑到底继续补，不需要停在“没有更多了”。

推荐来自收藏、稍后再看和读完。探索位留给画像还没覆盖到的领域，免得越读越窄。左右滑可以收藏或稍后再看；这些动作会慢慢改变下一次的排序。

## 几个设计选择

**先按系统语言选源。** 用 `Platform.localeName` 识别设备语言，中文设备优先中文源，英文设备优先英文源；每批源里系统语言约占 68%，最终版面再保留约 75% 的软配额。系统语言源不够时用其他语言补满，不会为了配额重复凑数，也不会硬过滤到空。

**先本地 40 条，再让模型挑种子。** 首轮先在本机排出 40 条推荐 + 16 条探索，信息流立刻铺开；模型只从 64 条候选里挑 8 + 6 条做改写，最终 40 条仍由“模型候选 + 本地候选池”合并排序。模型失败时本地池照样能读。

**尾部续抓，不打断当前页。** 剩余页数小于约 8 页时，后台抓下一批源，产出 12 推荐 + 6 探索，按 `articleId` 去重后追加到当前栏尾部。补货不覆盖首轮缓存；连续撞到已有内容或失败时冷却 20 秒，避免每翻一页都打模型。

**连续编辑部流，一屏 2–4 条。** 首页不再把每条内容锁进一整屏：第一张有合适图片的条目做 Lead，之后每 6–8 条再给一次大图机会；普通有图条目用 Standard，无图或低清条目收成单列 Brief。标题从图片下方左对齐开始，不再垂直居中，也不再出现上下大片空白。版式只影响卡片级别，不改变内容顺序。

**图片不硬裁。** Lead 和 Standard 的图按容器比例完整显示，背后用同一张图模糊填充；极端长图才在首页展示上半部分，阅读页仍可完整查看。图片加载失败时，Lead/Standard 收缩成 Brief，不留下大灰块。

**首页摘要可切换。** 设置里可以优先显示模型改写的 2 句摘要，也可以关掉，回到源站摘要；模型不可用时自动回退。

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
    H --> I["后台替换当前版面"]
    D --> I["卡片队列"]
    I --> J["剩余不足 8 页"]
    J --> K["续抓 12 + 6 条"]
    K --> I

    classDef local fill:#F7F3E8,stroke:#2B2B2B,stroke-width:1px,color:#1B1B1B;
    classDef model fill:#E8EEE4,stroke:#5F6F57,stroke-width:1px,color:#1B1B1B;
    class A,B,C,P,D,I,J,K local;
    class F,G,H model;
```

一次刷新分两段。前半段只在本机，决定先给你看什么；后半段才调用模型。模型只参与候选筛选和摘要改写，原文链接始终来自 RSS。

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

## 构建与运行

需要 Flutter 3.x、Dart 3.3+ 和 Android SDK。项目 minSdk 24，targetSdk 36。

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

78 项 Flutter 测试覆盖源目录、标题分析、去重、候选池覆盖、系统语言选源/排序、分页、图片尺寸/提取、卡片布局、连续流版式切分和阅读页回退。

## 边界

- Sift 只做筛选和改写，不判断新闻真假；每条内容保留来源和原文链接。
- 首轮 40 条里只有 8 条推荐 + 6 条探索来自模型候选，其余由本地候选池排序补足；封面只补前 18 条窗口，后续条目可能沿用 RSS 原图或无图。
- 系统语言读取设备 locale，不跟随 App 内手动切换；在 `en-US` 模拟器上会优先英文源，这是预期行为。
- 模型调用费用由你的模型服务商结算。
- 图片和正文版权归原站，应用只做阅读展示。
- 目前只有 Android 版本，没有云同步和多设备。

## 版本

当前 `0.8.0`。这一版把全屏 `PageView` 改成连续编辑部流：一屏约 2–4 条，Lead/Standard/Brief 三级卡片，标题和摘要不再垂直居中，首页去掉 hashtag 和推荐理由；保留 40 + 16 队列、触底续抓和左右滑收藏/稍后再看。详细记录见 [RELEASE-0.8.0.md](RELEASE-0.8.0.md)。

## 关于

Sift 是一个个人项目。界面和交互参考了 [ReadYou](https://github.com/Ashinch/ReadYou)、[Capy Reader](https://github.com/jocmp/capyreader) 和 [Feeder](https://gitlab.com/spacecowboy/Feeder)。如果你也在用 RSS，欢迎在 [Issues](https://github.com/mmlswa/sift/issues) 里提建议。
