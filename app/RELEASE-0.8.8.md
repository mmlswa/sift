# Sift 轻读 0.8.8

> 2026-12-15。版本 `0.8.8` / build 28，包名 `com.sift.sift`。
> 定位：把 0.8.7 放到模拟器里真跑一遍，修掉实测才暴露的问题——乱码、体积、时长、空白、占位摘要。

## 一、这一版改了什么

| 方向 | 问题 | 处置 |
| --- | --- | --- |
| 订阅源编码 | 探索页里中关村在线、美团技术团队整条标题和摘要都是「ä¤§æ¨¡å」式乱码：GB2312/GBK 的源被 `http` 包当 latin1 读了 | 新增 `lib/services/text_decode.dart`，按 Content-Type → XML 声明 → 严格 UTF-8 → GBK 的顺序解码；`model_feed`、`sources`、`article_reader` 三条链路统一走它 |
| 正文抓取 | `article_reader` 里写着「GBK 没有内置解码器」，实际两个分支都按 UTF-8 读，GBK 站点正文必乱 | 删掉死分支，改用同一套 `TextDecode` |
| 离线体积 | `ArticleCache.bytes` 数的是字符数，中文一字三字节：3 MB 上限实际能到 9 MB，设置页 588 字节的文件只显示 0.2 KB | `_Entry` 落盘时按 UTF-8 记真实字节，淘汰与展示都用它 |
| 阅读时长 | 阅读页「约 1 分钟」取的是内置摘要长度，抓回十几段正文后仍写 1 分钟 | 改按 `_visibleBody()` 估算，长文能显示真实分钟数 |
| 空白配图 | 封面加载中/离线时占位色是纸白，一整屏出现约 500px 的空洞，看起来像排版断了 | 占位改成浅灰块（`_kLoadingBlock`），并在模糊层下铺底，加载中也有「位置感」 |
| 占位摘要 | InfoQ 的 description 就是「点击查看原文>」，卡片和阅读页都把它当正文摘要显示 | 新增 `cleanSummary()`：去标签，导航类短句（点击查看原文 / 阅读全文 / Read more…）按空摘要处理 |
| 离线正文重复 | `prime()` 把内置正文和抓取结果直接拼接，摘要段会读两遍 | 抓取段落若与内置正文开头 24 字重复则丢弃 |
| 语义顺序 | 进度条暴露成「0%, 阅读进度」，读屏先念数字 | 合成一句「阅读进度 N%」 |
| 设置页 | 离线统计夹在两个按钮中间，看不出是同一组 | 改成「离线全文 · N 篇 · X MB + 清理」一行，无缓存时清理按钮禁用 |

## 二、验证（模拟器实测）

- 设备：Android 14（API 34）x86_64 AVD `sift_demo`，1080×2400，release x64 包。
- 走通：首启隐私门禁 → 引导页 → 信息流 → 阅读页抓全文 → 返回重开命中缓存（显示「已缓存全文」）→ 收藏 → 强杀 → 飞行模式 → 冷启打开收藏，正文正常。
- 无障碍节点用 `uiautomator dump` 核对：返回 / 文章封面 / 已收藏（selected=true）/ 稍后再看 / 原文 / 推荐 / 探索 / 设置 均有中文标签，无「按钮」裸标签。
- 1.5× 字体下信息流与阅读页无溢出、无截断。
- `flutter analyze`：No issues found。
- `flutter test`：103 项通过（原 95 项 + `text_decode_test` 4 项 + `summary_clean_test` 4 项）。

## 三、涉及文件

- 新增：`lib/services/text_decode.dart`、`test/text_decode_test.dart`、`test/summary_clean_test.dart`
- 修改：`lib/services/model_feed.dart`、`lib/services/sources.dart`、`lib/services/article_reader.dart`、`lib/services/article_cache.dart`、`lib/models/digest_item.dart`、`lib/screens/reading_screen.dart`、`lib/screens/settings_screen.dart`、`lib/widgets/article_card.dart`、`lib/app_info.dart`、`pubspec.yaml`（新增 `fast_gbk`）、`ohos/AppScope/app.json5`、`README.md`、`TODO.md`、`test/reading_screen_test.dart`

## 四、边界与取舍

- `fast_gbk` 是纯 Dart 实现，Android / HarmonyOS 都能用；只解 GBK/GB2312/GB18030，Big5 等其它编码仍按 UTF-8 容错。
- 编码判断优先看服务端声明的 charset，其次看 XML 声明；两者都没有时先试严格 UTF-8，失败才按 GBK，避免把正常 UTF-8 内容误解成 GBK。
- 封面在极慢网络下仍会先占位再出现，没有做「超时自动收缩成快讯」——误判风险大于收益。
- 离线缓存仍只存文字；图片继续交给 `cached_network_image` 的磁盘缓存。

## 五、下一步

1. 0.8.8 出正式包（Android arm64 APK + HarmonyOS arm64 `.app`），替换 AGC 上预审中的 0.8.6。
2. 探索流的源质量再筛一轮：GBK 源修好后，可评估是否把加载慢、正文抓不到的源降权。
3. APP 备案与软著仍未办，正式铺量前必须补齐。