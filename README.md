# Sift

> AI 个性化信息流 APP —— 一个由 AI 持续运营的私人信息编辑部。

用户无需选择兴趣、订阅信息源或填写问卷。首次启动只配置自己的大模型 API Key，
系统先推送各领域精选内容，再根据阅读与反馈行为逐步建立兴趣画像，持续生成个性化信息流。

**核心体验：打开即阅读，上滑看下一条，长按表达喜好，左右滑动管理内容。**

## 工程结构

```
sift/
├── server/          FastAPI 后端：内容服务、可靠性评估、推荐编排
├── app/             Flutter 客户端：单页全屏信息流
├── readme/          产品与技术文档
│   └── sift.md      产品设计文档（V1）
└── todo/            按 MVP 阶段拆分的任务清单
```

- 后端启动方式见 [`server/README.md`](server/README.md)
- 客户端运行方式见 [`app/README.md`](app/README.md)

## 技术栈

- 移动端：Flutter（Android / iOS）
- 后端：Python + FastAPI
- 数据库：PostgreSQL（生产）/ SQLite（默认开发库）
- 本地缓存：SQLite（客户端，阶段四接入）
- 信息采集：RSS + Python 定时任务，正文提取用 Trafilatura 等
- 密钥存储：iOS Keychain / Android Keystore

第一版不需要 Redis、消息队列、微服务或自研推荐模型。

## 已实现（阶段一）

- 后端工程骨架：数据模型（Source / Article / Feedback / UserProfile / DigestItem）、信息流、反馈、画像、来源、模型测试接口
- 推荐链路骨架：规则过滤 → 兴趣分档（80% 匹配 + 20% 探索）→ 提示词 → 模型输出 JSON 校验 → 落库
- 可靠性评估：按来源基线、原始证据、交叉验证、时间准确性分档，不交给模型判断真假
- 客户端：首次配置页（Key / Base URL / Model / 接口测试）、全屏信息流、上滑 / 长按 / 左右滑 / 点击五套手势

## 尚未实现

- RSS 采集、正文提取、URL 归一化与去重（阶段二，`articles` 表当前为空）
- 客户端本地 SQLite 缓存与后台刷新（阶段四）
- 真实设备联调与内测包（阶段五）

## 产品红线

1. 不做另一个 Google News。
2. 不让用户填写兴趣问卷。
3. 不设置多余页面和导航。
4. 不让用户每次滑动都等待大模型。
5. 不让大模型凭空判断信息真假。
6. 不以内容数量代替内容质量。
7. 所有内容保留来源和原文链接。

## 状态

阶段一代码已提交，等阶段二（信息采集）接入真实内容后即可跑通端到端链路。
任务拆分见 [`todo/README.md`](todo/README.md)。
