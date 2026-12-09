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
  <img alt="Version" src="https://img.shields.io/badge/version-0.8.3-5F6F57?style=flat-square">
  <img alt="Tests" src="https://img.shields.io/badge/tests-79%20passed-5F6F57?style=flat-square">
</p>

<p align="center">
  <a href="app/README.md">应用文档</a> ·
  <a href="https://github.com/mmlswa/sift/releases/tag/ohos-0.8.3">HarmonyOS HAP</a> ·
  <a href="app/docs/ohos-plugin-audit.md">鸿蒙插件审计</a> ·
  <a href="app/RELEASE-0.8.3.md">0.8.3 更新</a>
</p>

> 仓库当前 Android / HarmonyOS 代码是 0.8.3。HarmonyOS 在独立分支 `ohos/flutter-3.44` 上，锁定 Flutter-OH 3.44.9+ohos-1.0.0，已提供 x64 / arm64 未签名 HAP，模型 Key 改走 Asset Store Kit。

## 现在有什么

- **Android 0.8.3**：152 个随包源，40 推荐 + 16 探索队列，连续流 2–4 条，触底续抓，收藏 / 稍后再看，本地画像；release 使用 upload key 签名。
- **HarmonyOS 分支**：同一套 Flutter 页面迁移到 OHOS，提供 x64 / arm64 未签名 HAP；模型 Key 走 Asset Store Kit，不再明文落盘。
- **本地优先**：源、画像、收藏和阅读记录都在本机；模型只负责候选筛选和摘要改写，排序与版面由本地决定。
- **上架收口**：首启隐私闸门、可跳过模型 Key、HTTPS-only、AI 摘要标识、自适应图标。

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
$env:FLUTTER_ROOT = "D:\dev\tools\flutter-ohos"
& '.\tools\build_release.ps1'
```

公开包不再注入模型 Key，改为用户自填 BYOK；release 签名从仓库外 `keys/key.properties` 读取。没有签名文件时不会用 debug 签名糊弄过去。

### HarmonyOS

```powershell
cd app
.\tool\ohos-build.ps1 -Install            # x64 debug + SIFT_LOCAL
.\tool\ohos-build.ps1 -Release -Arm64     # arm64 release
```

脚本固定 Flutter-OH 3.44.9，使用 `PUB_CACHE=D:\dev\pub-cache-real`。未配置签名时 `flutter build hap` 会返回退出码 1，但 unsigned HAP 仍然可用；正式 `.app` 需要华为发布证书。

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
- [隐私政策](docs/privacy-policy.md) / [用户协议](docs/user-agreement.md)：当前草案，上架前替换运营主体、邮箱和备案号
- [鸿蒙插件审计](app/docs/ohos-plugin-audit.md)：`path_provider`、`cached_network_image`、`flutter_secure_storage`、`url_launcher` 的替代与降级
- [0.8.3 更新](app/RELEASE-0.8.3.md)：上架技术收口、签名、隐私首启与 AI 标识
- [鸿蒙构建说明](app/RELEASE-0.8.3-ohos.md)：构建命令、HAP 产物、Asset Store 与已知限制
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
│   └── test/            79 个 Flutter 测试
├── readme/              产品设计文档
├── server/              早期 FastAPI 原型，App 已不依赖
├── todo/                分阶段任务
└── tools/               词库构建脚本
```

## 说明

- Sift 只做筛选和改写，不判断新闻真假；每条内容保留来源和原文链接。
- 模型调用费用由你的模型服务商结算；图片和正文版权归原站。
- HarmonyOS 提供 x64 / arm64 未签名 HAP；正式 `.app` 需华为发布证书。模型 Key 已改走 Asset Store Kit 加密。
- 国内商店仍缺 APP 备案、软著、隐私政策公网 URL、新闻/AI 资质和开发者账号；这些是外部依赖。
- `server/` 是早期原型，当前客户端直接抓公开 RSS，不需要自建内容 API。
- 仓库暂未选择开源许可，保留所有权利。如需引用或二次分发，请先联系作者。
