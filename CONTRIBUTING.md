# 参与贡献

先谢谢。Sift 是我一个人在做，代码、源目录、文档都欢迎别人插一手；提 bug、提建议也算。

动手之前建议先看两处：README 里「几个设计选择」和「边界」，很多「为什么不那样做」都写在那儿了；再看一眼 [ROADMAP](ROADMAP.md)，免得撞车。

## 跑起来

需要 Flutter 3.x、Dart 3.3 以上、Android SDK。目前只有 Android，iOS 还没碰。

```bash
cd app
flutter pub get
flutter analyze
flutter test
flutter run
```

测试现在 72 个。改排序、分页、抓取、图片版式这几块得顺手补测试，不然我不会合。

打包只有 `app/tools/build_release.ps1`（Windows + PowerShell，要先设 `FLUTTER_ROOT`）。Mac 和 Linux 上的脚本还没写，欢迎补，这条正好挂在 good first issue 里。

## 模型

不填 Key 也能跑，首次启动会让你手填地址、模型名和 Key。分发包是打包时用 `--dart-define` 写进去的：

```bash
flutter build apk --dart-define=SIFT_API_KEY=sk-... \
  --dart-define=SIFT_BASE_URL=https://api.deepseek.com \
  --dart-define=SIFT_MODEL=deepseek-flash
```

默认 DeepSeek，任何 OpenAI 兼容接口都行。Key 别出现在 commit、issue 或者截图里，它只该待在系统安全存储里。

## 代码在哪

- `app/lib/` 应用代码
- `app/test/` 测试，改核心逻辑时对着看
- `app/assets/sources/source_catalog.json` 随包源目录，152 个源、20 个分类
- `app/assets/keywords/` 标题分析用的关键词
- `app/tools/*.py` 生成源目录、关键词、README 素材的脚本
- `tools/` 仓库级的小工具

## 提之前

`flutter analyze` 别有 error，info 无所谓；`flutter test` 要全绿。`build/`、`.dart_tool/`、`.idea/`、APK/HAP、Key、本地缓存都别提交。改界面的附两张图，改前一张改后一张。

提交信息用 `feat:` `fix:` `docs:` `ci:` 这种前缀，中文英文都行。

## PR

从 main 拉分支，`feat/xxx` 或者 `fix/xxx`。一个 PR 只干一件事，顺手重构别的地方请另开。

PR 模板里「会不会影响现有行为」那栏认真填，尤其是 40 + 16 的队列构成会不会变、会不会多打模型。

CI 过了我会看，一般几天内回。想大改（排序器、抓取架构、加平台）先开 issue 聊方向，别埋头写两周再来。

## 认领 issue

在 issue 下面留一句「我来做」就行，我会指派给你。带 `good first issue` 的是给第一次参与准备的，一两天能完。

## 改核心逻辑

排序、分页、图片版式是这个项目的骨架，动它们的时候顺便说一下：40 推荐 + 16 探索的队列会怎么变、会不会多花钱打模型、断网和模型挂掉的时候还能不能用。离线可读是底线，任何必须联网才能用的改动我都不会合。

## 不会合的 PR

把模型改成必需的；加账号、云端内容库、强制登录；只改文案或截图、没实际内容的批量提交；没聊过就大规模重写；去掉原文链接和来源标注，或者干脆整站抓正文。

## 说话方式

对人不对事，拿复现和数据说话。我回得可能慢，但不会装没看见。
