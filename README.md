# Sift App

Flutter 客户端：一屏一条的 AI 信息流。没有自建内容服务，内容由本机按关键词检索公开 RSS，再交给你配置的在线模型挑选、改写，最后落在本地。

## 运行

```bash
flutter pub get
flutter run
# 打包（分发包内置模型配置，Key 不写入仓库）
$env:SIFT_API_KEY = "sk-..."
powershell -ExecutionPolicy Bypass -File tools/build_release.ps1
```

不注入 `SIFT_API_KEY` 的普通构建仍会进入首次配置页；分发包通过
`--dart-define` 注入 Key、`https://api.deepseek.com` 和 `deepseek-flash`，
安装后直接进信息流，不再要求填写模型地址或 Key。Key 只存在于 APK 和系统
安全存储中，不进入 Git 历史。

## 这一版做了什么（0.7.2）

- **安装即用**：分发 APK 通过 `--dart-define` 内置 DeepSeek Key、`https://api.deepseek.com` 和 `deepseek-flash`，首次启动跳过配置页；用户手动保存的模型配置仍可覆盖内置值。仓库只保留注入脚本，不提交明文 Key。
- **152 个随包内容源**：覆盖 20 个分类，国内与海外混合；与老版本已有的 20 个源合并后通常为 155 个。源目录在 `assets/sources/source_catalog.json`，由 `tools/build_source_catalog.py` 批量验证生成，可用源少于 100 个时脚本直接失败。
- **轮转抓取 + 源健康度**：每次刷新按分类交错取 80 个源，单轮最多 600 条候选；连续失败三次的源在 6 小时内自动降权，恢复后重新参与，不会永久删掉。
- **标题关键词与画像**：只分析标题，端侧词库 + 引号短语 + 型号/规格兜底；标题分、画像分、具体度、标题党惩罚分开算，不再把所有词权重直接相加。
- **本地排序器**：`ranker.dart` 把模型价值、画像匹配、新鲜度、来源质量、标题具体度融成一条分，再做同源/同领域/同主题惩罚的贪心挑选；同一主题最多一条，池子不够才放开。最终 8 条推荐和 6 条探索由本地决定，模型只负责给候选池和改写。
- **标题相似去重**：`dedupe.dart` 对 URL 和标题做归一化，先去掉“IT之家”这类短站点后缀，再按中文二元组、英文词集合计算相似度，同事件多源报道只留分最高的一条。
- **本地候选池也去偏**：模型失败时的 40 条本地池按来源、领域、主题限流，不会前 40 名全是同一个热点。
- **中外文平衡**：送模型的 120 条候选里先给中文留三分之一，避免 128 个英文源把 24 个中文源挤没。
- **画像升级**：关键词之外记录领域和来源权重；负反馈在匹配时扣分，但不直接封死某个领域。收藏、稍后再看、读完、点赞、快速划过都会更新画像，21 天半衰期。
- **图片挖取增强**：`image_extractor.dart` 统一解析 `media:content`、`media:thumbnail`、enclosure、Atom image enclosure、正文 `img` / `srcset` / `picture`、Open Graph、Twitter Card 和 JSON-LD；相对地址按原文链接补全，保留原文 http 图床，过滤 1x1 跟踪图、logo、icon 和装饰图。
- **首页图片配额**：排序前先取 24 条候选窗，对缺图条目并发回退原文页；推荐位前 7 条、探索位前 5 条优先选有图内容，最终 14 条里至少 12 条有真实封面（约 86%），避免首页只剩文字。封面抓取最多 8 路并发、5 秒超时，失败才保持无图。
- **卡片外观**：顶部细来源/时间线，标题下压一条短横线，摘要后单独写推荐理由，底部给关键词和收藏/稍后状态；无图内容不再放巨型关键词水印，也不重复关键词，标题和摘要从顶部自然排版，页脚贴底。
- **设置页统计**：源库/分类、本轮抓取、候选、去重、标题分析、排序池、推荐/探索数量都可见。

## 结构

```
lib/
├── main.dart                 启动与首次配置判断
├── embedded_config.dart      分发包内置模型配置（构建参数注入）
├── theme.dart                排版、字号、颜色
├── models/
│   ├── digest_item.dart      内容条目与分屏批次
│   └── model_config.dart     模型地址 / 名称 / Key
├── services/
│   ├── model_feed.dart       轮转抓源、标题预排序、调用模型、本地兜底
│   ├── sources.dart          源目录加载、轮转批次与模型补源
│   ├── source_health.dart    源健康度与冷却
│   ├── dedupe.dart           URL/标题相似去重
│   ├── ranker.dart           多因子融合、多样性与探索排序
│   ├── title_analyzer.dart   标题提词、具体度与标题党惩罚
│   ├── image_extractor.dart  feed 图片、srcset、og:image 与原文封面回退
│   ├── keyword_library.dart  端侧词库加载与匹配
│   ├── profile_store.dart    行为画像、领域/来源权重与衰减
│   ├── library_store.dart    收藏 / 稍后再看
│   ├── article_reader.dart   阅读页轻量正文抽取
│   ├── key_store.dart        Keychain / Keystore
│   └── settings.dart         字号、默认栏目等本地设置
├── screens/
│   ├── setup_screen.dart     首次配置与模型连通性测试
│   ├── feed_screen.dart      推荐 / 探索、滑动与刷新
│   ├── reading_screen.dart   站内阅读页
│   ├── library_screen.dart   收藏与稍后再看
│   └── settings_screen.dart  内容库、模型、字号、画像、缓存
└── widgets/
    ├── article_card.dart     整屏卡片（有图 / 无图）
    └── swipe_card.dart       跟手左右滑与收藏 / 稍后再看
```

## 测试

```bash
flutter test
```

词库测试会校验资源能加载、中文词能命中、短英文词不会误伤普通单词。源目录测试校验可用源不少于 100 个、URL 不重复、生活/美食/学术等分类存在。标题分析测试覆盖科技、生活、美食、学术、英文标题和词库未命中时的短语兜底。图片测试覆盖 media/enclosure、Atom image、相对地址、http 图床、srcset、Open Graph、logo 过滤和原文页封面抓取。排序测试校验同源/同领域惩罚、单主题上限、探索跨领域、标题党降权、冷启动和图片配额；去重测试校验追踪参数清理、相似标题合并、短站点后缀清理和短前缀不误合并。

## 边界

- 只做信息筛选，不判断新闻真假；每条内容保留来源和原文链接。
- 模型只负责挑选和改写，不生成不存在的链接。
- 模型调用费用由你的模型服务商结算。
