<div align="center">
  <img src="app/docs/hero.png" alt="Sift — 把 RSS 重新排成一本只属于你的杂志" width="100%">
</div>

<h1 align="center">Sift</h1>

<p align="center">
  <strong>把 152 个公开 RSS 源，排成一本只属于你的杂志。</strong>
</p>

<p align="center">
  本地抓取 · 本地排序 · 模型只挑种子 · 无账号 · 无云端内容库
</p>

<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white&style=flat-square">
  <img alt="Android" src="https://img.shields.io/badge/Android-7.0%2B-3DDC84?logo=android&logoColor=white&style=flat-square">
  <img alt="HarmonyOS" src="https://img.shields.io/badge/HarmonyOS-Flutter--OH%203.44-5F6F57?style=flat-square">
  <img alt="Version" src="https://img.shields.io/badge/version-0.8.0-5F6F57?style=flat-square">
  <img alt="Tests" src="https://img.shields.io/badge/tests-78%20passed-5F6F57?style=flat-square">
</p>

<p align="center">
  <a href="app/README.md">应用文档</a> ·
  <a href="https://github.com/mmlswa/sift/releases/tag/ohos-0.8.0">HarmonyOS HAP</a> ·
  <a href="app/docs/ohos-plugin-audit.md">鸿蒙插件审计</a> ·
  <a href="app/RELEASE-0.8.0.md">0.8.0 更新</a>
</p>

> 仓库当前 Android 代码是 0.8.0。HarmonyOS 在独立分支 `ohos/flutter-3.44` 上，锁定 Flutter-OH 3.44.9+ohos-1.0.0，已完成首页、阅读页、设置页和外链验证。

## 现在有什么

- **Android 0.8.0**：152 个随包源，40 推荐 + 16 探索队列，连续流 2–4 条，触底续抓，收藏 / 稍后再看，本地画像。
- **HarmonyOS 分支**：同一套 Flutter 页面迁移到 OHOS，x64 模拟器验证通过；HAP 未签名，适合先看交互和验证插件链路。
- **本地优先**：源、画像、收藏和阅读记录都在本机；模型只负责候选筛选和摘要改写，排序与版面由本地决定。

## 快速开始

### Android

```bash
cd app
flutter pub get
flutter test
flutter run
```

打包时在 `app/` 目录执行：

```powershell
$env:SIFT_API_KEY = "sk-..."
$env:SIFT_BASE_URL = "https://api.deepseek.com"
$env:SIFT_MODEL = "deepseek-flash"
& '.\tools\build_release.ps1'
```

不注入 Key 的构建会进入首次配置页；Key 不会进入仓库。

### HarmonyOS

```powershell
cd app
.\tool\ohos-build.ps1 -Install
```

脚本固定 Flutter-OH 3.44.9，使用 `PUB_CACHE=D:\dev\pub-cache-real`，构建 `ohos-x64` debug HAP 并安装到模拟器。未配置签名时 `flutter build hap` 会返回退出码 1，但 unsigned HAP 仍然可用。

手工安装：

```powershell
hdc install -r ohos\entry\build\default\outputs\default\entry-default-unsigned.hap
hdc shell aa start -a EntryAbility -b com.sift.sift
```

## 界面

<p align="center">
  <img src="app/docs/screenshots/feed.png" width="24%" alt="Android 推荐流">
  <img src="app/docs/screenshots/reading.png" width="24%" alt="Android 阅读页">
  <img src="app/docs/screenshots/ohos/sift-ohos-home.jpeg" width="24%" alt="HarmonyOS 首页">
</p>

<p align="center">
  <sub>Android 推荐流 · Android 阅读页 · HarmonyOS 首页</sub>
</p>

## 文档

- [应用 README](app/README.md)：功能、架构、Android / HarmonyOS 构建、测试与边界
- [上架 TODO](RELEASE-TODO.md)：国内 Android / HarmonyOS 商店上架、合规、签名与验收清单
- [鸿蒙插件审计](app/docs/ohos-plugin-audit.md)：`path_provider`、`cached_network_image`、`flutter_secure_storage`、`url_launcher` 的替代与降级
- [0.8.0 更新](app/RELEASE-0.8.0.md)：连续流版式与 0.8.0 变更
- [鸿蒙移植说明](app/RELEASE-0.8.0-ohos.md)：构建命令、HAP SHA256、已知限制
- [产品设计](readme/sift.md) 与 [分阶段任务](todo/README.md)

## 仓库结构

```text
sift/
├── app/                 Flutter 客户端
│   ├── lib/             页面、服务、模型、组件
│   ├── android/         Android 工程
│   ├── ohos/            HarmonyOS 工程壳
│   ├── docs/            插件审计与截图
│   ├── tool/            鸿蒙构建脚本
│   └── test/            78 个 Flutter 测试
├── readme/              产品设计文档
├── server/              早期 FastAPI 原型，App 已不依赖
├── todo/                分阶段任务
└── tools/               词库构建脚本
```

## 说明

- Sift 只做筛选和改写，不判断新闻真假；每条内容保留来源和原文链接。
- 模型调用费用由你的模型服务商结算；图片和正文版权归原站。
- HarmonyOS 目前只有 x64 模拟器未签名包，没有 arm64 真机包；`flutter_secure_storage` 的 OHOS 实现是未加密沙箱 JSON，正式版需换 HUKS。
- `server/` 是早期原型，当前客户端直接抓公开 RSS，不需要自建内容 API。
- 仓库暂未选择开源许可，保留所有权利。如需引用或二次分发，请先联系作者。
