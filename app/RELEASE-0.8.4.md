# Sift 0.8.4

**日期：2026-12-11**
**测试：`flutter analyze` 无问题，83 项测试通过（新增 4 项布局韧性）**

0.8.4 是鸿蒙观感迭代，不新增内容源，不改排序和阅读逻辑。Android 与鸿蒙共用 Dart 代码，本轮只重出鸿蒙安装包。

## 改了什么

1. **宽屏不再拉满**：新增 `PageFrame`，首页 760、表单 720、阅读 680 的宽度上限并居中。手机宽度小于上限时完全无变化；鸿蒙平板、折叠屏展开态不再把一行正文拉成整屏。
2. **字号叠加有上限**：`MaterialApp.builder` 把系统字号夹到 0.9–1.2，与应用内 0.9 / 1.0 / 1.15 三档叠加后最大约 1.38 倍。此前系统最大字号会把卡片标题、设置行直接挤破。
3. **深色模式不打架**：明确 `ThemeMode.light`。纸白版式是产品的一部分，系统深色下应用保持纸白，状态栏和手势条前景由 ArkTS 主窗口与 `SystemChrome` 两处固定为深色，时钟、电量始终可读。
4. **组件默认色归位**：`ColorScheme` 的 primary 收成墨色、secondary 收成唯一的强调蓝。主按钮从 M3 默认紫胶囊改为黑底白字、14 圆角；开关、进度条同步变墨色。
5. **启动不闪白**：鸿蒙 `start_window_background` 从 `#FFFFFF` 改为纸色 `#FBFBFD`，与首屏一致。
6. **浮动提示避让手势条**：`SnackBar` 的 `margin` 加上 `MediaQuery.padding.bottom`，收藏、稍后再看这类提示不再压住底部手势区。
7. **细节一致性**：阅读页封面高度随宽度走（手机 260dp，宽屏封顶 340dp）；隐私页生效日期改读 `AppInfo.privacyVersion`，不再手写。

## 测试

新增 `test/layout_resilience_test.dart`：

- 1024dp 宽度下 `PageFrame` 收到 760，手机宽度不受影响；
- 平板 1.38 倍字号下阅读页不溢出、正文不超行宽；
- 手机 1.38 倍字号下阅读页正常；
- 平板 1.38 倍字号下隐私页正常。

## 产物

| 产物 | 路径 |
| --- | --- |
| 鸿蒙 x64 release | `dist/Sift-0.8.4-ohos-x64-release.hap` |
| 鸿蒙 arm64 release | `dist/Sift-0.8.4-ohos-arm64-release.hap` |
| SHA256 | 见 `dist/SHA256SUMS.txt` |

签名 `.app` 需要在 DevEco 用 0.8.3 的同一套发布证书重新 `Build APP(s)`；旧 `.app` 不能直接改版本号复用。

## 没做

- Android APK 未重出：本轮没有 Android 侧行为改动，`0.8.3` APK 仍是可用的商店包；重出时会自动带上 `0.8.4+24`。
- 真机（Mate/Pura）未回归：只有 x64 模拟器截图与测试证据，见 `docs/ohos-runtime-verification.md`。
