# Sift

> AI 个性化信息流 APP —— 一个由 AI 持续运营的私人信息编辑部。

用户无需选择兴趣、订阅信息源或填写问卷。首次启动只配置自己的大模型 API Key，
系统先推送各领域精选内容，再根据阅读与反馈行为逐步建立兴趣画像，持续生成个性化信息流。

**核心体验：打开即阅读，上滑看下一条，长按表达喜好，左右滑动管理内容。**

## 工程结构

```
sift/
├── server/          FastAPI 后端：采集、可靠性评估、推荐编排
│   └── app/data/sources.json   首批 28 个信息源（已实测连通）
├── app/             Flutter 客户端：单页全屏信息流
├── readme/          产品与技术文档
│   └── sift.md      产品设计文档（V1）
└── todo/            按 MVP 阶段拆分的任务清单
```

- 后端启动与采集命令见 [`server/README.md`](server/README.md)
- 客户端运行方式见 [`app/README.md`](app/README.md)

## 三行跑起来

```bash
cd server && pip install -r requirements.txt
python -m app.collect --seed      # 导入信息源 + 抓第一批内容
uvicorn app.main:app --reload      # 起服务，另开终端看 /docs
```

## 技术栈

- 移动端：Flutter（Android / iOS）
- 后端：Python + FastAPI
- 数据库：PostgreSQL（生产）/ SQLite（默认开发库）
- 采集：RSS + feedparser，正文提取用 Trafilatura
- 密钥存储：iOS Keychain / Android Keystore

第一版不需要 Redis、消息队列、微服务或自研推荐模型。

## 已实现

**阶段一 · 工程与交互**

- 数据模型（Source / Article / Feedback / UserProfile / DigestItem）与全套接口
- 推荐链路：规则过滤 → 兴趣分档（80% 匹配 + 20% 探索）→ 提示词 → JSON 校验 → 落库
- 客户端：配置页 + 全屏信息流 + 上滑/长按/左右滑/点击五套手势

**阶段二 · 信息采集**

- 28 个信息源（中英各半，含 Nature / Science / IEEE Spectrum / OpenAI / 少数派 / IT之家 等），逐个实测连通后入库
- 采集链路：RSS → 原文页 → Trafilatura 提正文与配图 → URL 归一化 + 正文指纹去重 → 关键词归类 → 可靠性分级
- 支持单轮采集与常驻定时（`python -m app.scheduler --interval 1800`）
- 开放 `/api/articles` 供自检抓取结果

## 尚未实现

- 真实模型接入选内容（阶段三）：目前需要自己填 Key 才能生成信息流
- 客户端本地 SQLite 缓存与后台刷新（阶段四）
- 真机联调与内测包（阶段五）

## 产品红线

1. 不做另一个 Google News。
2. 不让用户填写兴趣问卷。
3. 不设置多余页面和导航。
4. 不让用户每次滑动都等待大模型。
5. 不让大模型凭空判断信息真假。
6. 不以内容数量代替内容质量。
7. 所有内容保留来源和原文链接。

## 状态

采集已跑通端到端（3 个源试跑：抓 9 条、二次执行全部识别为重复）。
下一步是阶段三：把真实模型接进推荐链路，验证“不同行为 → 不同排序”。
