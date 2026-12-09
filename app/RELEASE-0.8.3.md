# Sift 0.8.3

**日期：2026-12-09**
**基线：0.8.0+21 → 0.8.3+23**

0.8.3 不改变信息流主界面，集中做国内 Android 商店和华为 AppGallery 上架前的技术收口。外部账号、备案和资质仍未完成，因此这不是“可立即提审”的商店版，而是把代码侧能做的 P0 先落地。

## 变更

### Android

- **release 签名**：新增 `signingConfigs.release`，从仓库外 `..\keys\key.properties` 读取 upload keystore；没有配置时不会偷偷用 debug 签名。
- **移除内置模型 Key**：`tools/build_release.ps1` 不再接收 `SIFT_API_KEY`，也不再通过 `--dart-define` 把 Key 写进 APK；公开包改为 BYOK。
- **HTTPS-only**：移除 `android:usesCleartextTraffic="true"`，新增 `network_security_config.xml`；BAIR Blog、人民网科技两个源从 `http://` 升级到 `https://`。
- **Manifest 加固**：`allowBackup=false`、`fullBackupContent=false`，补浏览器 `queries`。
- **隐私首启**：新增 `PrivacyScreen`，同意前不初始化信息流、不发起网络请求；拒绝可退出。
- **可跳过模型配置**：首次配置页新增“先不配置，用本地排序进入”；审核员无 Key 也能看到首页、阅读、收藏、设置。
- **AI 摘要标识**：模型改写摘要显示“AI 摘要”标签；设置里可切回源站摘要。
- **品牌图标**：重做 Android 自适应图标（前景 + 米白背景）、512 商店图标和 OHOS 图标。
- **移除遗留后端**：删除未使用的 `ApiClient` 和 `api.sift.app` 默认地址，首启状态改为本地 `onboarding_completed`。

### HarmonyOS

- **版本升级**：`AppScope/app.json5` 升级到 `0.8.3` / versionCode `23`。
- **安全存储**：新增 `SiftSecureStore.ets`，通过 `com.sift.sift/secure_store` 通道调用 **Asset Store Kit** 加密保存模型配置；旧 `key_store.json` 首次读取时迁移并删除。
- **arm64 构建**：`tool/ohos-build.ps1` 支持 `-Release`、`-Arm64`，输出 x64 / arm64 HAP。
- **图标**：替换 OHOS `app_icon.png` 和 entry `icon.png`。

## 产物

| 产物 | 路径 | 状态 |
| --- | --- | --- |
| Android 签名 APK | `dist/Sift-0.8.3.apk`（55,641,950 B，SHA256 `563939C0...BECED03`） | upload key 签名，universal（arm64-v8a / armeabi-v7a / x86_64） |
| Android 源码包 | `dist/Sift-0.8.3-source.zip`（约 7.4 MB） | 仅含 git 跟踪文件与根文档；SHA256 见 Release 页 |
| HarmonyOS x64 debug HAP | `dist/Sift-0.8.3-ohos-x64-debug.hap`（126,795,859 B，SHA256 `022C21A2...5D027D`） | 未签名，带 `SIFT_LOCAL`，模拟器验证包 |
| HarmonyOS x64 release HAP | `dist/Sift-0.8.3-ohos-x64-release.hap`（29,123,686 B，SHA256 `BFD3795D...1671C3F`） | 未签名 |
| HarmonyOS arm64 release HAP | `dist/Sift-0.8.3-ohos-arm64-release.hap`（26,561,781 B，SHA256 `682CD57B...AF84A50`） | 未签名 |
| 商店图标 | `dist/Sift-icon-512.png`（360,737 B，SHA256 `D864FD58...62BB2A8`） | 512×512 |

## 验证

```powershell
flutter analyze
flutter test
flutter build apk --release
apksigner verify --print-certs build\app\outputs\flutter-apk\app-release.apk
aapt dump badging build\app\outputs\flutter-apk\app-release.apk
```

当前结果：

- `flutter analyze`：No issues found
- `flutter test`：79 个测试通过
- APK：`com.sift.sift`，versionCode `23`，versionName `0.8.3`，targetSdk `36`
- 签名证书：`CN=Sift, OU=Mobile, O=Sift, L=Wuhan, ST=Hubei, C=CN`
- native-code：`arm64-v8a`、`armeabi-v7a`、`x86_64`

## 仍未完成

- Android / 鸿蒙商店开发者账号实名、APP 备案、软著/电子版权；
- 隐私政策正式公网 URL、运营主体、联系邮箱、备案号展示；
- 新闻信息服务许可/AI 安全评估的定位确认；
- 华为发布证书 `.p12/.cer/.p7b` 与签名 `.app`；
- 真机回归（Android 7/10/13/15/16、HarmonyOS 6/7）；
- 商店截图、介绍、分类、客服渠道和实际提审。

详见根目录 [RELEASE-TODO.md](../RELEASE-TODO.md)。
