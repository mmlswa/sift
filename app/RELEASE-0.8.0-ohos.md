# Sift 0.8.0 · HarmonyOS 移植说明

- 分支：`ohos/flutter-3.44`
- Flutter-OH：`3.44.9+ohos-1.0.0`
- Dart：`3.12.2`
- OHOS 包名：`com.sift.sift`
- 版本：`0.8.0` / versionCode `21`
- 目标设备：HarmonyOS 7.0.0.107，API 26，x86_64 模拟器

## 已完成

- 生成 `ohos/` 工程壳，入口 `EntryAbility`，应用名 `Sift`
- 首页、推荐/探索切换、列表滚动、阅读页、设置页迁移通过
- 外链“原文”调用系统浏览器
- 四个插件完成审计与替代/降级：
  - `path_provider` + `path_provider_ohos 2.2.1`
  - `cached_network_image_ce 4.14.0`（替代 `cached_network_image`）
  - `flutter_secure_storage`：Android 保留原实现；OHOS 使用沙箱 JSON 降级
  - `url_launcher` + `url_launcher_harmonyos 6.3.3`

## 构建

```powershell
cd app
.\tool\ohos-build.ps1 -Install
```

脚本固定 Flutter-OH 3.44.9、`PUB_CACHE=D:\dev\pub-cache-real`，默认构建 `--debug --target-platform ohos-x64 --dart-define=SIFT_LOCAL=true`。

`flutter build hap` 在未配置签名时会返回退出码 1，但会生成 unsigned HAP；脚本已兼容该情况。

## 产物

- HAP：`Sift-0.8.0-ohos-x64-unsigned.hap`
- 大小：`126,043,786` 字节
- SHA256：`e0d8480778b637c55ec7cce0f3ac801cdf8aa6da5c31d35fe1d8f7116f9ceaa2`
- 安装：

```powershell
hdc install -r Sift-0.8.0-ohos-x64-unsigned.hap
hdc shell aa start -a EntryAbility -b com.sift.sift
```

## 已知限制

- HAP 未签名，只验证了 x64 模拟器，未构建 arm64 真机包
- 未配置 DevEco 自动签名，`flutter run` / 热重载未验证
- `flutter_secure_storage` 的 OHOS 路径是未加密沙箱 JSON，正式版需换 HUKS 或自写插件
- 当前包使用 `SIFT_LOCAL=true`，首页读取内置演示内容，不连接生产后端
- `cached_network_image_ce` 未做长时间缓存命中率和异常网络测试

## 截图

`docs/screenshots/ohos/` 下包含首页、滚动、阅读页、设置、模型弹窗、外链等模拟器截图。
