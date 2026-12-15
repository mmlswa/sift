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
| `flutter_secure_storage` | `9.2.4` | 没有 OHOS 平台实现；pub 上的 `flutter_secure_storage_ohos 1.0.0` 约束 `<3.0.0`，与 Dart 3.12 不兼容 | Android 保留原插件；OHOS 自写 MethodChannel + Asset Store Kit |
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

`flutter_secure_storage 9.2.4` 没有 `ohos` 平台声明；pub 上的 `flutter_secure_storage_ohos 1.0.0` 和 CPF 的 `fluttertpc_flutter_secure_storage` OHOS 子包都限制 Dart `<3.0.0`，不能用于 3.44。

0.8.3 的处理：

- Android 继续使用 `flutter_secure_storage` 的 Keystore/EncryptedSharedPreferences。
- OHOS 不再写明文 `key_store.json`。`EntryAbility` 注册 `com.sift.sift/secure_store` 通道，`SiftSecureStore.ets` 调用 **Asset Store Kit** 的 `asset.add / query / remove`，由系统加密保存。
- Dart 侧 `KeyStore` 的 `_ohosRead/_ohosWrite/_ohosClear` 走通道；旧版本留下的 `key_store.json` 会在首次读取时迁移到 Asset Store，迁移成功后删除。
- 只有在没有通道的开发环境（例如桌面跑测试）才回退旧文件逻辑，正式 OHOS 包不会静默写明文。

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
- `lib/services/key_store.dart` 增加 OHOS MethodChannel 分支
- `ohos/entry/src/main/ets/entryability/SiftSecureStore.ets` 用 Asset Store Kit 保存模型配置
- `lib/main.dart` 让 `SIFT_LOCAL=true` 完成首启，隐私弹窗仍保留
- 生成 `ohos/` 工程壳，包名 `com.sift.sift`，0.8.3 版本 `0.8.3+23`

## 验证结果

- `flutter analyze`：`No issues found!`
- `flutter test`：`79` 个测试全部通过
- x64 debug HAP：`126,795,859` 字节，SHA256 `022C21A2C4FA570F15CC8DBA59916218A12E5E51BC47AB786F1ECD90E15D027D`
- 安装包名：`com.sift.sift`，版本 `0.8.3+23`
- 0.8.3 x64 debug HAP 已在 `SiftNext` 模拟器（HarmonyOS 7.0.0 / API 26 / x86_64）安装并启动
- 已验证：首启隐私页、同意后进入信息流、AI 摘要标识、设置页、Asset Store 保存 / 重启读取 / 清除
- Asset Store 保存后没有 `key_store.json`；在 `files/`、`preferences/` 搜索测试 Key 无明文残留
- 旧 `key_store.json` 迁移路径保留；迁移成功后删除旧文件
- 复现步骤与截图索引见 `docs/ohos-runtime-verification.md`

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

1. Asset Store 通道已在 x64 模拟器跑通保存、重启读取、清除；arm64 真机仍待复测。
2. `cached_network_image_ce` 的磁盘缓存行为与旧包不完全一致，需要观察长时间滑动后的缓存命中率和磁盘占用。
3. `url_launcher_harmonyos` 只验证外链跳转；如果以后要应用内 WebView，需要补 `harmony_browser_page` 页面。
4. 当前只构建 x64 / arm64 unsigned HAP；签名 `.app` 需要华为发布证书。
