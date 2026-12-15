# Sift HarmonyOS 运行时验证

**最近验证：2026-12-11，0.8.4**
**设备：DevEco `SiftNext` 模拟器，HarmonyOS 7.0.0，API 26，x86_64**
**包：`dist/Sift-0.8.4-ohos-x64-debug.hap`（带 `SIFT_LOCAL=true`，未签名）**

## 连接与解锁

模拟器的 HDC 端口必须在 `10000–16555`，`5555` 会被拒绝：

```powershell
& 'D:\Program Files\Huawei\DevEco Studio\tools\emulator\Emulator.exe' `
  -start SiftNext -hdcPort 12580 -noWindow

$hdc = 'D:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe'
& $hdc tconn 127.0.0.1:12580
& $hdc list targets
```

开发者模式不会自动解锁。先唤醒再上滑：

```powershell
& $hdc shell power-shell wakeup
& $hdc shell uitest uiInput swipe 600 2200 600 500 500
```

`uitest dumpLayout` 比按截图估坐标可靠，按钮被裁切时尤其明显：

```powershell
& $hdc shell uitest dumpLayout -p /data/local/tmp/layout.json
& $hdc file recv /data/local/tmp/layout.json .\layout.json
```

## 安装与启动

```powershell
& $hdc install -r 'D:\dev\sift-demo\dist\Sift-0.8.4-ohos-x64-debug.hap'
& $hdc shell aa start -a EntryAbility -b com.sift.sift
```

## 0.8.4 已验证

截图保留在本机 `D:\dev\sift-demo\dist\`，未提交到仓库。

| 项目 | 结果 | 证据 |
| --- | --- | --- |
| 启动窗口底色 | 通过；纸色 `#FBFBFD`，不再闪白 | `dist/ohos-084-after-reboot.jpeg` |
| 隐私页与墨色主按钮 | 通过；主按钮黑底白字、14 圆角，生效日期读 `privacyVersion` | `dist/ohos-084-privacy.jpeg` |
| 信息流 | 通过；419dp 手机宽度下版式与 0.8.3 一致 | `dist/ohos-084-feed.jpeg` |
| 阅读页 | 通过；封面 260dp，底部工具栏回到屏幕底部 | `dist/ohos-084-reading.jpeg` |
| 设置页 | 通过；开关、卡片、字号档位均为墨色体系 | `dist/ohos-084-settings.jpeg` |
| 应用内大字号 | 通过；标题、摘要放大后不溢出、不裁切 | `dist/ohos-084-feed-large.jpeg` |
| 系统深色模式 | 通过；应用保持纸白，状态栏时钟/图标为深色可读 | `dist/ohos-084-dark-feed.jpeg` |
| 系统返回 | 通过；阅读页按返回键回到信息流 | 命令行与截图记录 |
| 宽屏宽度上限 | 通过；widget 测试在 1024dp 宽度下验证 760/680 上限 | `test/layout_resilience_test.dart` |
| 大字号布局韧性 | 通过；1.15（应用内大）× 1.2（系统上限）= 1.38 倍下无 overflow | `test/layout_resilience_test.dart` |

## 0.8.3 已验证（安全存储，仍有效）

| 项目 | 结果 | 证据 |
| --- | --- | --- |
| 首启隐私页 | 通过 | `dist/ohos-083-privacy.jpeg` |
| Asset Store 保存 | 通过；写入后应用私有目录没有 `key_store.json` | `dist/ohos-083-keystore-saved.jpeg` |
| 进程重启后读取 | 通过；强制停止并重启后，设置页仍显示“使用本机 Key”，弹窗回填 16 位掩码 Key | `dist/ohos-083-keystore-saved.jpeg` |
| Asset Store 清除 | 通过；清空 Key 保存后显示“尚未配置 Key” | `dist/ohos-083-keystore-cleared.jpeg` |
| 无明文残留 | 通过；`grep -R SIFT_TEST_KEY_083` 在 `files/`、`preferences/` 无结果，也没有 `*key*` 文件 | 命令行记录 |

测试 Key 为假值 `SIFT_TEST_KEY_083`，没有发起真实模型请求。

## 0.8.4 走查要点

1. **宽屏**：首页、设置、隐私、引导、收藏都套了 `PageFrame`，内容上限 760 / 720；阅读页 680。手机宽度小于上限时不产生视觉变化。
2. **字号**：系统字号在 `MaterialApp.builder` 里夹到 0.9–1.2，叠加应用内 0.9 / 1.0 / 1.15 三档后最大约 1.38 倍；设置页“字号”随时可切。
3. **深色**：产品是固定纸白，`themeMode: ThemeMode.light`。系统开深色后应用不反色，状态栏由 ArkTS 主窗口与 `SystemChrome` 两处固定为深色前景。
4. **启动窗口**：`start_window_background` 改为 `#FBFBFD`。HarmonyOS 的启动窗口（S 图标那张）状态栏前景由系统配色决定，系统深色下会出现约 1 秒白色图标压在纸色上，属于平台行为，应用首帧后恢复。
5. **浮动提示**：`SnackBar` 的 `margin` 加上 `MediaQuery.padding.bottom`，不再压住底部手势条。

## 仍未验证

- arm64 真机（Mate/Pura，HarmonyOS 6/7）安装与回归。
- 平板 / 折叠屏展开态真机走查（宽度逻辑有测试覆盖，缺真机截图）。
- 华为发布证书签名的 `.app` 与 AppGallery 云测试。
- 真实模型 Key 的 AI 排序/摘要请求（当前只用 `SIFT_LOCAL` 本地样例）。
