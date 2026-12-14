# 参与贡献

谢谢愿意花时间。Sift 是个个人项目，但代码、源目录和文档都欢迎外部参与；提问和报 bug 也算贡献。

开始之前建议先读三处：

- [README](README.md) 里的「几个设计选择」和「边界」——大部分「为什么不这样做」都已经写在那里。
- [ROADMAP](ROADMAP.md) 里的方向，避免重复提议。
- [app/TODO.md](app/TODO.md) 里的待办。

## 环境要求

| 项目 | 要求 |
| --- | --- |
| Flutter | 3.x stable |
| Dart | >= 3.3.0 |
| Android SDK | minSdk 24 / targetSdk 36 |
| 平台 | 目前只支持 Android；iOS 尚未适配 |

## 本地跑起来

```bash
cd app
flutter pub get
flutter analyze
flutter test
flutter run
```

`flutter test` 目前是 72 项，改排序、分页、抓取、图片版式时必须补测试，否则 PR 会被打回。

打包现状：`app/tools/build_release.ps1`（Windows / PowerShell，需要先设 `FLUTTER_ROOT`）。macOS 与 Linux 上的出包脚本还没写，欢迎补——这是 `good first issue` 之一。

## 模型配置

本地运行不注入 Key 也能用：会进入首次配置页，手填地址、模型名和 Key。分发包通过 `--dart-define` 注入：

```bash
flutter build apk --dart-define=SIFT_API_KEY=sk-... \
  --dart-define=SIFT_BASE_URL=https://api.deepseek.com \
  --dart-define=SIFT_MODEL=deepseek-flash
```

默认 DeepSeek，任何 OpenAI 兼容接口都能填。**不要在任何 commit、issue 或截图里出现真实 Key**；Key 只存在系统安全存储里。

## 代码在哪

- `app/lib/` —— 应用代码。
- `app/test/` —— Flutter 测试，改动核心逻辑时对照着看。
- `app/assets/sources/source_catalog.json` —— 随包源目录（152 个源、20 个分类）。
- `app/assets/keywords/` —— 标题分析用的关键词表。
- `app/tools/*.py` —— 生成源目录、关键词、README 素材的脚本。
- `tools/` —— 仓库级的辅助脚本。

## 提交之前

- `flutter analyze` 不能有 error（info 可以容忍）。
- `flutter test` 必须全绿。
- 不要提交 `build/`、`.dart_tool/`、`.idea/`、APK/HAP、任何 Key 或本地缓存。
- 界面改动附改前 / 改后截图。

## 提交信息

用约定式前缀，中英文都行：

```
feat: 新增英文科技源 12 个
fix: 长图在窄屏出现灰底
ci: 加上 analyze 与 test
docs: 补充模型配置说明
```

## 分支与 PR

1. Fork 后从 `main` 拉分支，命名 `feat/xxx`、`fix/xxx`。
2. 一个 PR 只做一件事。想顺手重构别的，另开 PR。
3. 填完 PR 模板，尤其「对现有行为的影响」那栏。
4. CI 必须过；过了之后维护者会看，通常几天内回复。
5. 大改动（排序器、抓取架构、新增平台）请先开 issue 对齐方向，别直接写两周再提。

## 认领 issue

在 issue 下留言「我来做这个」即可，维护者会指派给你。挂着 `good first issue` 的是给第一次参与准备的，通常一两天能做完。

## 改核心逻辑的额外要求

排序、分页、图片版式是这个项目的核心，改动时请一并说明：

- 对「40 推荐 + 16 探索」队列构成的影响；
- 是否会增加模型调用次数或费用；
- 断网 / 模型失败时是否仍然可用——**离线可读是底线**，任何让 App 必须联网才能用的改动都不会被合并。

## 不会被合并的 PR

- 把模型调用改成必需，破坏「模型失败也能读」。
- 引入账号体系、云端内容库或强制登录。
- 只改文案或截图、没有实际功能的批量提交。
- 未经 issue 讨论的大规模重写。
- 移除原文链接、来源标注，或加入整站抓取正文的逻辑。

## 交流方式

对人不对事，就事论事。技术分歧用数据和复现说话；维护者时间有限，回复可能慢，但不会无视。
