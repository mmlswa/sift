# Sift App

Flutter 客户端：单页面全屏信息流。

## 首次运行

仓库只提交了 `lib/` 与 `pubspec.yaml`，平台工程（android/ios）需本地生成一次：

```bash
cd app
flutter create --platforms=android,ios --project-name sift .
flutter pub get
flutter run
```

后端地址通过 `--dart-define` 注入，默认 `http://10.0.2.2:8000`（Android 模拟器指向宿主机）：

```bash
flutter run --dart-define=SIFT_API=http://192.168.1.10:8000
```

## 结构

```
lib/
├── main.dart                 启动时判断是否已配置模型
├── theme.dart                杂志风主题与可靠性配色
├── models/
│   ├── model_config.dart     模型配置，headers 透传给后端
│   └── digest_item.dart      信息流条目，字段与后端 DigestOut 对齐
├── services/
│   ├── key_store.dart        Keychain / Keystore 读写 API Key
│   └── api_client.dart       信息流、刷新、反馈、接口测试
├── screens/
│   ├── setup_screen.dart     首次配置：Key / Base URL / Model + 测试
│   └── feed_screen.dart      全屏信息流与全部手势
└── widgets/
    └── article_card.dart     内容卡片
```

## 手势

| 手势 | 行为 |
| --- | --- |
| 上滑 | 下一条 |
| 长按 | 弹出「还不错 / 不喜欢」 |
| 左滑 | 收藏 |
| 右滑 | 稍后再看 |
| 点击 | 打开原文 |

## 安全约定

- API Key 只进 `flutter_secure_storage`，不写 SharedPreferences、不进日志。
- 不做任何 Key 的 print / debugPrint，异常提示里也只出现「API Key 不可用」。
- 请求后端必须 HTTPS（生产环境），Key 只随请求头透传，服务端不落库。
