# Sift 轻读 0.8.7

> 2026-12-15。版本 `0.8.7` / build 27，包名 `com.sift.sift`。
> 定位：不提新功能面，只补两个「用一段时间才发现缺」的地方——断网读不了收藏、读屏念不清按钮。

## 一、这一版改了什么

| 方向 | 问题 | 处置 |
| --- | --- | --- |
| 离线阅读 | 收藏和稍后再看只存条目快照，正文靠打开时现抓；地铁、飞机上点开只剩摘要 | 新增 `lib/services/article_cache.dart`：收藏 / 稍后再看后后台补抓一次正文；阅读页打开先查缓存，命中就不再请求网络；抓到的正文顺手落盘 |
| 离线缓存边界 | 无上限会一直长胖 | 上限 120 篇 / 3 MB，按最近使用淘汰；只存文字不存图片，避免和图片缓存重复占空间 |
| 阅读页反馈 | 缓存命中和联网抓取看起来一模一样 | 元信息里加「已缓存全文」，读到的是本地副本时能看出来 |
| 设置页 | 没有入口知道离线占了多少 | 缓存区新增「离线全文 · N 篇 · X MB」，可单独清理，不影响收藏条目 |
| 无障碍 | 返回、收藏、稍后再看、原文都是纯图标，读屏只念「按钮」 | 补 `Semantics` 中文标签与 `selected` 状态；封面标为图片、进度条报百分比；卡片标题标为标题层级，读屏可按标题跳读 |
| 无障碍 | 顶部「推荐 / 探索」看不出是标签页 | 补 `button` + `selected` 语义，读屏会念当前选中项 |

## 二、验证

- `flutter analyze`：No issues found。
- `flutter test`：95 项通过（原 88 项 + 新增 `test/article_cache_test.dart` 6 项、`test/reading_screen_test.dart` 1 项）。
- 新增测试覆盖：按文章 ID 存取、过短正文不落盘、重复段落去重、超上限淘汰最旧、内置正文不联网、体积文案；阅读页关键操作的语义标签。
- 未重出安装包：本轮只改 Dart 层与版本号，HarmonyOS `.app` / Android APK 需在 0.8.7 正式发版时按 0.8.6 的流程重签。

## 三、涉及文件

- 新增：`lib/services/article_cache.dart`、`test/article_cache_test.dart`、`test/reading_screen_test.dart`
- 修改：`lib/screens/reading_screen.dart`、`lib/screens/feed_screen.dart`、`lib/screens/settings_screen.dart`、`lib/screens/library_screen.dart`、`lib/screens/setup_screen.dart`、`lib/widgets/article_card.dart`、`lib/app_info.dart`、`pubspec.yaml`、`ohos/AppScope/app.json5`、`README.md`、`TODO.md`

## 四、边界与取舍

- 只缓存文字：正文配图仍走 `cached_network_image` 的磁盘缓存，离线时可能显示占位块；完整离线图片留到下一版。
- 缓存按 `articleId` 去重，不区分推荐 / 探索来源；同一篇内容在两栏都出现时只存一份。
- 补抓走 8 秒超时，失败静默跳过；下次打开阅读页还会再试一次，不阻塞收藏动作。
- 硬件返回、外链、系统分享未改动，0.8.6 的提审口径（AI 摘要关闭、隐私政策走华为托管）保持不变。

## 五、下一步

1. 0.8.7 出包（Android APK + HarmonyOS arm64 `.app`），先自测离线场景：飞行模式下打开收藏、稍后再看。
2. 补离线图片与「下载整篇」手动入口。
3. APP 备案与软著仍未办，正式铺量前必须补齐。