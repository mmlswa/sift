# Sift 0.8.4 鸿蒙构建说明

**日期：2026-12-11**
**分支：`ohos/flutter-3.44`**
**版本：`0.8.4` / versionCode `24`**

## 环境

- Flutter-OH `3.44.9+ohos-1.0.0`（`D:\dev\tools\flutter-ohos`）
- DevEco Studio 自带 SDK，API 26；`DEVECO_SDK_HOME` / `HOS_SDK_HOME` 指向 `D:\Program Files\Huawei\DevEco Studio\sdk`
- `PUB_CACHE=D:\dev\pub-cache-real`（**不能**用 junction 指到 C 盘默认缓存）
- ohpm / hvigor / hdc 走 DevEco 安装目录

## 构建

```powershell
cd D:\dev\sift-demo\app
.\tool\ohos-build.ps1                 # x64 debug，带 SIFT_LOCAL，装模拟器用
.\tool\ohos-build.ps1 -Release        # x64 release
.\tool\ohos-build.ps1 -Release -Arm64 # arm64 release，真机 / 上架用
```

未配置签名时 `flutter build hap` 返回退出码 1，但会产出 `entry-default-unsigned.hap`，脚本已兼容并复制到 `dist/`。

### 一个会踩的坑

先单独跑 `flutter analyze`（没设 `PUB_CACHE`）会触发一次默认缓存的 `pub get`，把 `ohos` 工程里的插件路径写成 `C:/Users/.../Pub/Cache/...`，随后 hvigor 报：

```
The srcPath is not a relative path: C:/Users/.../Pub/Cache/hosted/pub.dev/path_provider_ohos-2.2.1/ohos
```

处理：用 D 盘缓存重新 `flutter pub get`，再构建：

```powershell
$env:PUB_CACHE='D:\dev\pub-cache-real'
flutter pub get
```

## 产物

| 产物 | 字节 | SHA256 |
| --- | --- | --- |
| `dist/Sift-0.8.4-ohos-x64-debug.hap` | 126,832,046 | `8482117E68DB719543FC548C426BBD7621A02EE28DD2C98A9C8AFBDE459B0E1C` |
| `dist/Sift-0.8.4-ohos-x64-release.hap` | 29,140,354 | `D50090FEF4A4108090E1B205910D2DC3C3F7782DE85D6F0BCCFB1C8018A5C3BF` |
| `dist/Sift-0.8.4-ohos-arm64-release.hap` | 26,578,449 | `3B015089550172866E29A03A2BB1EA791AE9F6C5FD352BFC028E9716E18BDD08` |

## 模拟器安装

```powershell
$hdc = 'D:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe'
& $hdc install -r 'D:\dev\sift-demo\dist\Sift-0.8.4-ohos-x64-debug.hap'
& $hdc shell aa start -a EntryAbility -b com.sift.sift
```

0.8.4 的首页、阅读、设置、大字号、系统深色、系统返回都在 x64 模拟器走过一遍，截图清单见 `docs/ohos-runtime-verification.md`。

## 签名 `.app`

`ohos/build-profile.json5` 的 `signingConfigs` 仍为空，CLI 只出 unsigned HAP。上架包要在 DevEco 里：

1. 打开 `ohos` 工程 → `File > Project Structure > Signing Configs`；
2. 选 `keys/harmony` 里的发布证书 `.p12` / `.cer` / `.p7b`；
3. `Build > Build Hap(s)/APP(s) > Build APP(s)`。

0.8.3 的 `.app` 不能改版本号复用，必须对 0.8.4 重新打包。

## 已知平台行为

系统深色模式下，HarmonyOS 的启动窗口（S 图标那张）状态栏前景由系统配色决定，会出现约 1 秒白色图标压在纸色背景上；应用首帧后由 ArkTS 主窗口和 `SystemChrome` 固定成深色。主窗口阶段已处理，启动窗口阶段无公开接口可改。
