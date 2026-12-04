# Sift

Sift 是一个 Android 上的个人信息流阅读器。它不要求你选兴趣、填问卷或者订阅一堆公众号，只拿一个模型 API Key，然后根据你读什么、跳过什么慢慢调整推送。内容只有一种呈现方式：一条一条往下滑，滑走就是下一条。

目前还在做 MVP。真机能装上跑通的版本是内置了文章的测试包，接后端的在线模式也完成了，但只用替身模型验过。

## 目录结构

```
sift/
├── app/          Flutter 客户端（Android 已能跑）
├── server/       FastAPI 后端：抓取、去重、可靠性分级、排序
├── readme/       产品设计文档
├── todo/         阶段任务与当前待办
└── tools/        生成字体子集、演示数据等一次性脚本
```

## 客户端

Flutter 写的，只有一个页面，顶部两个栏目：

- **推荐**：按画像排，最常读的分类排在前面，末尾留两条探索位但不打乱主序列。
- **探索**：不读画像，按来源轮转重排，再从候选池中段起头，保证和推荐首屏不是同一条。

手势：上滑下一条；左右拖动时卡片跟手位移、轻微旋转并缩放，背后露出动作提示，超过 104pt 或甩得够快就执行（左滑收藏、右滑稍后再看），没到阈值弹回原位置；长按表态；点击进站内读正文。

设置页只有两栏，字号和默认栏目。字号分三档 0.9 / 1.0 / 1.15，正文吃全额、标题吃一半，卡片和阅读页共用一套比例；默认栏目决定下次打开先落到哪一栏。

字体用思源黑体（Noto Sans SC，SIL OFL 1.1，可商用）。仓库不存二进制，`tools/make_fonts.py` 会从系统字体里按需裁出子集，三个字重加起来 1MB 左右。

## 后端

FastAPI + SQLite。分四段：

1. `collect` 定时拉 RSS。仓库里 28 个源是实测能连的，连不上的几个（Google Blog、经济学人、BBC、36 氪等）没有放进去。
2. `extract` 用 Trafilatura 抽正文，顺手取 og:image 当配图。
3. `reliability` 按来源基线、原始证据、交叉验证给三档标记，**不交给模型判断真假**。
4. `compose` 做排序和排版。模型只返回结构化文本（标题、链接、图片、关键词、权重），摘要截断、分类、推荐理由、一屏一条还是两条，全部本地算。

排序是 `0.7 × 权重 + 0.3 × 画像匹配`，末尾固定留探索位。分屏规则：无配图且摘要短于 110 字的，两条并一屏。

API Key 不写库、不打日志，客户端每次请求用 `X-Sift-Model-Key` 这类头透传。

## 跑起来

后端：

```bash
cd server
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
uvicorn app.main:app --reload
```

采集一次真实源：

```bash
python -m app.collect --limit 5
```

不接模型、用库里已有文章生成一批信息流（离线演示用）：

```bash
python -m app.demo --reset --count 14
```

客户端：

```bash
cd app
flutter pub get
# 在线模式，需要后端跑在 8000
flutter run --dart-define=SIFT_API=http://10.0.2.2:8000
# 内置内容模式，不连后端、不调模型
flutter run --dart-define=SIFT_DEMO=true --dart-define=SIFT_LOCAL=true
```

打测试包：

```bash
flutter build apk --release \
  --dart-define=SIFT_DEMO=true \
  --dart-define=SIFT_LOCAL=true
```

## 现状与限制

- 真实模型 Key 还没接过，选文链路只用替身模型和本地数据验证过。
- 客户端缓存是文件级的，没有按文章做增量；离线时只展示上一次整批内容。
- 字号设置目前只作用在正文和标题上，栏目标签、来源行保持固定。
- 没有登录、没有多端同步，所有数据都在本地。
- 仓库里的 `app/` 比本地构建版本落后一轮：字体子集和演示配图是二进制，没入库，需要先跑 `tools/make_fonts.py` 生成字体；这轮改的双栏目、跟手滑动、设置页还没推上来。

## 几条不做的事

不做第二个 Google News；不让用户填兴趣问卷；不加多余页面和导航；不让每次滑动都等模型；不让模型判断内容真假；不拿数量换质量；每条内容都保留来源和原文链接。

阶段拆分见 [`todo/README.md`](todo/README.md)，产品原文见 [`readme/sift.md`](readme/sift.md)。
