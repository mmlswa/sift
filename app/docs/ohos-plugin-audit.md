# Sift OHOS 插件审计与迁移记录

## 环境基线

- 分支：`ohos/flutter-3.44`
- Flutter：`3.44.9+ohos-1.0.0`（Dart `3.12.2`）
- HarmonyOS SDK：API 26
- 目标设备：`SiftNext` x64 模拟器，HarmonyOS `7.0.0.107`
- OHOS 包名：`com.sift.sift`

## 四个插件的结论

| 插件 | 当前版本 | OHOS 可用性 | 处理方式 |
| --- | --- | --- | --- |
| `path_provider` | `2.1.6` | 官方主包不带 OHOS；`path_provider_ohos 2.2.1` 是联邦实现 | 保留主包，增加 `path_provider_ohos` |
| `cached_network_image` | `3.4.1` | 包本身是 Dart，但依赖 `flutter_cache_manager -> sqflite`，OHOS 没有稳定 sqflite 实现 | 换成 `cached_network_image_ce 4.14.0` |
| `flutter_secure_storage` | `9.2.4` | 没有 OHOS 平台实现；pub 上的 `flutter_secure_storage_ohos 1.0.0` 约束 `<3.0.0`，与 Dart 3.12 不兼容 | Android 保留原插件；OHOS 走应用沙箱文件降级 |
| `url_launcher` | `6.3.3` | `url_launcher_harmonyos 6.3.3` 提供联邦实现 | 保留主包，增加 `url_launcher_harmonyos` |

### path_provider

`path_provider_ohos 2.2.1` 通过 `implements: path_provider` 注册，支持：

- `getTemporaryPath()`
- `getApplicationSupportPath()`
- `getApplicationDocumentsPath()`
- `getApplicationCachePath()`
- `getExternalStoragePath()` / `getExternalStoragePaths()`
- `getDownloadsPath()`

Sift 实际只用了 `getApplicationSupportDirectory()`，用于设置、内容缓存、阅读库、反馈队列和画像落盘。这个目录在 OHOS 上位于应用沙箱内，不需要额外存储权限。

### cached_network_image

原包的调用点有三处：

- `lib/widgets/article_card.dart`：`CachedNetworkImageProvider`
- `lib/screens/reading_screen.dart`：`CachedNetworkImageProvider`
- `lib/screens/library_screen.dart`：`CachedNetworkImage`

原包依赖链里的 `flutter_cache_manager 3.6.0` 使用 `sqflite` 维护缓存索引。OHOS 上即使装了 `path_provider_ohos`，`sqflite` 仍然没有对应平台实现，首次取图会走到 `MissingPluginException`。

替换为 `cached_network_image_ce 4.14.0`：

- 缓存后端改成纯 Dart 的 `hive_ce`，不需要 sqflite。
- `CachedNetworkImage`、`CachedNetworkImageProvider` 的类名和主要参数保持一致。
- 仍通过 `path_provider` 拿缓存目录，所以需要 `path_provider_ohos`。
- `library_screen.dart` 的旧 `errorWidget` 参数已改为 `errorBuilder`，消除 3.44 的弃用告警。

### flutter_secure_storage

这是本轮唯一没有“直接可用实现”的插件。

- `flutter_secure_storage 9.2.4` 没有 `ohos` 平台声明。
- pub.dev 的 `flutter_secure_storage_ohos 1.0.0` 发布于 2024 年，`environment.sdk` 是 `>=2.19.6 <3.0.0`，Dart 3.12 无法解析。
- CPF 的 `fluttertpc_flutter_secure_storage` 仓库主包仍是 8.0.0，OHOS 子包同样限制 `<3.0.0`，不是可直接用于 3.44 的联邦实现。

本轮处理：

- Android 继续使用 `flutter_secure_storage` 的 Keystore/EncryptedSharedPreferences。
- OHOS 在 `lib/services/key_store.dart` 中把三个 Key 写入应用沙箱的 `key_store.json`，不进入公共存储，不写日志。
- 文件内容没有加密，不能宣称是“安全存储”。当前 Sift 分发包本身内置模型 Key，这个降级只用于技术验证；正式上架前应接入 HUKS 或自行写一个 OHOS 安全存储插件。

### url_launcher

`url_launcher_harmonyos 6.3.3` 兼容 `url_launcher 6.3.3`，通过 `implements: url_launcher` 自动注册。

Sift 只在阅读页的“打开原文”使用：

```dart
launchUrl(uri, mode: LaunchMode.externalApplication)
```

这个模式在 OHOS 上支持。需要避开的是 `LaunchMode.inAppWebView`：该实现要求 headers 里带 `harmony_browser_page`，指向宿主工程已注册的页面路由；Sift 没有使用应用内 WebView，所以不受影响。

## 代码改动

- `pubspec.yaml`
  - 增加 `cached_network_image_ce: ^4.14.0`
  - 增加 `path_provider_ohos: ^2.2.1`
  - 增加 `url_launcher_harmonyos: ^6.3.3`
  - 移除 `cached_network_image: ^3.4.1`
- 三个图片调用点改为 `package:cached_network_image_ce/cached_network_image.dart`
- `lib/services/key_store.dart` 增加 OHOS 文件降级
- `lib/main.dart` 让 `SIFT_LOCAL=true` 同时跳过配置页，便于无后端验证
- 生成 `ohos/` 工程壳，包名 `com.sift.sift`，版本 `0.8.0+21`

## 验证结果

- `flutter analyze`：`No issues found!`
- `flutter test`：`78` 个测试全部通过
- x64 HAP：`126,043,786` 字节，`2026-12-09 11:25` 生成
- 安装包名：`com.sift.sift`，版本 `0.8.0+21`
- unsigned HAP 在 `SiftNext` 模拟器安装成功
- 首页：推荐流正常渲染，滚动加载正常
- 阅读页：封面图、正文、底部操作栏正常
- 沙箱文件：`settings.json`、`sources.json`、`profile.json` 已生成，`path_provider_ohos` 生效
- 安全存储降级：在设置页保存测试 Key 后生成 `files/key_store.json`，内容为三个键值；验证后已清除
- 外链：点击“原文”后 `com.huawei.hmos.browser` 进入前台，`url_launcher_harmonyos` 生效

## 构建环境注意

Flutter-OH 的 hvigor 插件会把 pub 缓存里的插件 `ohos` 目录动态加入工程。hvigor 的 `exitIfNotExists` 会同时检查：

```text
fs.existsSync(path) && fs.realpathSync.native(path) === path
```

因此：

- pub 缓存不能放在 C 盘，否则跨盘算不出相对路径。
- 也不能用目录联接（junction）把 D 盘路径映射到 C 盘，因为 `realpath` 会还原成 C 盘路径，校验失败。
- 本轮使用真实目录 `D:\dev\pub-cache-real`，构建前设置 `PUB_CACHE` 指向它。

可复现命令：

```powershell
$env:PUB_CACHE = 'D:\dev\pub-cache-real'
D:\dev\tools\flutter-ohos\bin\flutter.bat build hap --debug --target-platform ohos-x64 --dart-define=SIFT_LOCAL=true
```

`flutter build hap` 最后仍会因未配置调试签名返回退出码 1，但 unsigned HAP 已经生成，可手动安装：

```powershell
$hdc = 'D:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe'
& $hdc install -r 'D:\dev\sift-demo\app\ohos\entry\build\default\outputs\default\entry-default-unsigned.hap'
& $hdc shell aa start -a EntryAbility -b com.sift.sift
```

## 后续风险

1. OHOS 安全存储是降级实现，正式版需要 HUKS 插件或平台侧密钥托管。
2. `cached_network_image_ce` 的磁盘缓存行为与旧包不完全一致，需要观察长时间滑动后的缓存命中率和磁盘占用。
3. `url_launcher_harmonyos` 只验证外链跳转；如果以后要应用内 WebView，需要补 `harmony_browser_page` 页面。
4. 当前只构建 x64 模拟器产物；真机 arm64 需要另建 `--target-platform ohos-arm64` 并配置签名。
