<div align="center">

# Sift

**一个由 AI 持续运营的私人信息编辑部**

不用选兴趣 · 不用订阅源 · 不用填问卷 —— 打开就读，读得越多越像给自己做的

[![Flutter](https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![FastAPI](https://img.shields.io/badge/FastAPI-0.115-009688?logo=fastapi&logoColor=white)](https://fastapi.tiangolo.com)
[![Python](https://img.shields.io/badge/Python-3.12-3776AB?logo=python&logoColor=white)](https://www.python.org)
[![Release](https://img.shields.io/badge/release-v1.0.0-black)](../../releases)

</div>

---

## 它解决什么

现在的新闻客户端要你先表态：选频道、选媒体、选标签。选完还要自己在一堆重复报道里挑。
Sift 反过来：**先给你看，再根据你的真实反应调整**。

- 首次打开直接出内容，不拦截在配置页
- 每次只看一条，纵向滑动，一屏一个判断
- 喜欢、不喜欢、收藏、快速划过，都算信号
- 每条都保留来源与原文链接，不给结论只给事实

## 界面与交互

| 推荐 | 探索 | 设置 |
| --- | --- | --- |
| 按画像挑选，越读越准 | 跳出画像，给没见过的东西 | 字号、默认栏目、模型配置 |

交互：上下滑翻页（带吸附）、左右滑跟手位移并露出「收藏 / 稍后再看」、长按快捷反馈、点击进详情。

## 架构

```
┌──────────────┐   HTTP    ┌───────────────────────────────┐
│  Flutter APP │ ────────▶ │  FastAPI                      │
│  单页信息流   │           │  ├─ 采集：RSS + Trafilatura   │
└──────────────┘           │  ├─ 关键词：本地词库 + 前缀树  │
                           │  ├─ 画像：关键词兴趣向量       │
                           │  ├─ 排序：四因子融合 + 去重    │
                           │  └─ 排版：摘要 / 分屏 / 版式   │
                           └────────────┬──────────────────┘
                                        │ 只在这一层调用
                                   ┌────▼─────┐
                                   │ DeepSeek │
                                   └──────────┘
```

模型只做一件事：给候选打「值不值得看」的分。抽词、匹配、排序、摘要、排版全在本地，
所以刷新不用等模型，也不会因为模型抽风就换一套推荐逻辑。

## 推荐链路

1. **规则过滤** — 负反馈、停用来源、已读、重复链接与重复正文
2. **本地抽词** — 7500 条关键词库（35 类）前缀树最长匹配，标题加权，子串去重
3. **模型打分** — 候选压成标题 + 来源 + 时长 + 本地词 + 260 字摘录，只回权重与关键词
4. **画像匹配** — 行为写入关键词向量，21 天半衰期，命中越集中分越高
5. **融合排序** — `0.44×模型 + 0.36×画像 + 0.12×新鲜度 + 0.08×来源质量`，再做来源/类目/主题去重，尾部保留探索位

## 快速开始

### 后端

```bash
cd server
python -m venv .venv && source .venv/bin/activate   # Windows: .venv\Scripts\activate
pip install -r requirements.txt

cp .env.example .env      # 填入 MODEL_API_KEY
uvicorn app.main:app --reload --port 8000
```

默认模型 `deepseek-chat`。不填 Key 也能跑，但需要客户端在请求头里自带
`X-Sift-Model-Key`。Key 不落库、不打日志，也不进仓库。

### 关键词库

```bash
python tools/build_keywords.py     # 源表 → server/app/data/keywords.json
```

词表源文件 `server/app/data/lexicon.py`，改完重跑脚本即可。
产物可重建，不入库；服务端找不到时会就地生成。

### 客户端

```bash
cd app
flutter pub get
flutter build apk --release --dart-define=SIFT_DEMO=true
```

`SIFT_DEMO=true` 用内置演示数据，不连后端，适合先看交互；
去掉这个参数后走真实接口。

## API

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| GET | `/api/feed` | 取当前信息流（缓存优先） |
| POST | `/api/feed/refresh` | 重新生成一批 |
| POST | `/api/feedback` | 上报行为，更新画像 |
| GET / PUT | `/api/profile` | 读取 / 覆盖画像 |
| GET | `/api/keywords/stats` | 词库规模与分类分布 |
| GET | `/api/keywords/search?q=` | 词库检索 |
| GET | `/api/keywords/profile` | 画像里的高权重词 |
| GET | `/api/sources` | 来源列表与启停 |
| POST | `/api/models/test` | 模型连通性测试 |

## 工程结构

```
sift/
├── app/                Flutter 客户端
│   ├── lib/screens/    信息流 / 详情 / 设置 / 配置
│   ├── lib/widgets/    卡片、跟手滑动
│   └── assets/         字体与演示图
├── server/             FastAPI 后端
│   ├── app/api/        路由
│   ├── app/services/   采集、关键词、画像、排序、排版、模型调用
│   ├── app/data/       词表源文件与来源清单
│   └── tests/          用例
├── tools/              词库构建
├── readme/sift.md      产品设计文档
└── todo/               分阶段任务清单
```

## 设计取舍

- **不让模型写文案**：摘要和推荐理由本地生成，风格稳定，也不给模型幻觉留位置
- **不让模型判断真假**：可靠性按来源基线、原始证据、交叉验证、时间准确性分档
- **不让滑动等模型**：先读缓存，后台刷新
- **不追数量**：一屏 10 条，宁缺毋滥
- **关键词离线化**：同一段文本每次抽出同样的词，画像和排序才有可比性

## 已知限制

- 搜索类 RSS（Google News / Bing News / 百度新闻）在部分网络环境不可达，主动发现会回落到订阅源
- 客户端暂未做本地 SQLite 缓存与断网阅读
- 词库规模停在 7500 量级，继续放宽语料阈值会引入碎片词

## 路线图

- [x] 采集、去重、可靠性分级
- [x] 关键词库、画像向量、融合排序
- [x] 双栏目、跟手滑动、设置页
- [ ] 客户端本地缓存与后台刷新
- [ ] 中文搜索源接入
- [ ] 真机长时稳定性验证

详细任务见 [todo/README.md](todo/README.md)，产品设计见 [readme/sift.md](readme/sift.md)。

## 许可

仓库暂未选择开源许可，保留所有权利。如需引用或二次分发，请先联系作者。
