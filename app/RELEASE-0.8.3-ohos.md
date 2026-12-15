# Sift HarmonyOS 0.8.3 构建说明

**日期：2026-12-09**
**分支：`ohos/flutter-3.44`**
**Flutter-OH：`3.44.9+ohos-1.0.0`（Dart 3.12.2）**

## 这一版做了什么

- `AppScope/app.json5`：`versionCode 23`，`versionName 0.8.3`。
- 新增 `ohos/entry/src/main/ets/entryability/SiftSecureStore.ets`：用 **Asset Store Kit** 加密保存模型配置。
- `EntryAbility.ets` 注册 `com.sift.sift/secure_store` MethodChannel，提供 `read` / `write` / `clear`。
- Dart `KeyStore` 的 OHOS 分支改为走通道；旧 `key_store.json` 首次读取时迁移到 Asset Store，然后删除。
- 替换 `AppScope/resources/base/media/app_icon.png` 和 `entry/src/main/resources/base/media/icon.png`。
- `tool/ohos-build.ps1` 支持 `-Release`、`-Arm64`、`-NoLocalDemo`，并自动复制 HAP 到 `dist/`。

## 构建

```powershell
cd app

# x64 debug + SIFT_LOCAL，装模拟器看界面
.\tool\ohos-build.ps1 -Install

# x64 release（不带 SIFT_LOCAL）
.\tool\ohos-build.ps1 -Release

# arm64 release
.\tool\ohos-build.ps1 -Release -Arm64
```

脚本会设置：

```text
DEVECO_SDK_HOME=D:\Program Files\Huawei\DevEco Studio\sdk
HOS_SDK_HOME=D:\Program Files\Huawei\DevEco Studio\sdk
PUB_CACHE=D:\dev\pub-cache-real
PUB_HOSTED_URL=https://pub.flutter-io.cn
FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
```

未配置签名时 `flutter build hap` 返回退出码 1，但会生成 `entry-default-unsigned.hap`；脚本已兼容。

## 产物

| 产物 | 路径 | 字节 | SHA256 |
| --- | --- | --- | --- |
| x64 debug | `dist/Sift-0.8.3-ohos-x64-debug.hap` | 126,795,859 | `022C21A2C4FA570F15CC8DBA59916218A12E5E51BC47AB786F1ECD90E15D027D` |
| x64 release | `dist/Sift-0.8.3-ohos-x64-release.hap` | 29,123,686 | `BFD3795D0EC42CE0A1FCDBEA981D023A481B156C3560B1A4ED981B23D1671C3F` |
| arm64 release | `dist/Sift-0.8.3-ohos-arm64-release.hap` | 26,561,781 | `682CD57B685AD28D4B7A276312DA85383231FCC1F46C4EC182FF3C1EEAF84A50` |

## Asset Store 说明

- 别名：`sift.key_store`。
- 保存内容：Dart 侧序列化后的模型配置 JSON（API Key、Base URL、模型名）。
- 访问控制：`DEVICE_FIRST_UNLOCKED`，首次解锁后可读。
- 冲突策略：`OVERWRITE`，保存新配置直接覆盖。
- 旧版本 `key_store.json` 迁移成功后删除；如果迁移失败，旧文件保留，下一次保存会重试。

## 模拟器运行时验证

2026-12-09 在 DevEco `SiftNext`（HarmonyOS 7.0.0，API 26，x86_64）完成：

- 首启隐私页正常显示，同意后进入信息流；卡片显示“AI 摘要”。
- 设置页模型卡片可打开；保存测试 Key 后，应用私有目录没有生成 `key_store.json`。
- 强制停止并重启应用，设置页仍显示“使用本机 Key”，修改弹窗回填掩码 Key，说明 Asset Store 读取成功。
- 清空 Key 保存后，设置页回到“尚未配置 Key”，说明 `asset.remove` 清除成功。
- 在 `files/`、`preferences/` 中 `grep` 测试 Key 无结果，没有明文残留。

复现步骤与截图索引见 `docs/ohos-runtime-verification.md`。测试 Key 为假值，没有发起真实模型请求。

## 仍缺

- 华为发布证书 `.p12` / `.cer` / `.p7b` 和 AGC Profile；
- `ohos/build-profile.json5` 的 `signingConfigs` 仍为空，只能出 unsigned HAP；
- 用 DevEco `Build > Build Hap(s)/APP(s) > Build APP(s)` 生成签名 `.app`；
- arm64 真机（Mate/Pura，HarmonyOS 6/7）安装与回归；
- AppGallery 应用记录、隐私政策 URL、备案、软著、AI 功能声明。

## 已知限制

- 当前 emulator 为 x86_64，arm64 包只完成编译，未做真机验证。
- `SIFT_LOCAL=true` 只用于 debug 演示包；release 包不注入该参数。
- 模型 Key 已不写明文 JSON，但正文/图片缓存仍在应用私有目录，属于普通内容缓存，不是密钥。
