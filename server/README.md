# Sift Server

FastAPI 后端：信息采集、可靠性评估与个性化推荐编排。

## 运行

```bash
cd server
python -m venv .venv && source .venv/bin/activate   # Windows: .venv\Scripts\activate
pip install -r requirements.txt
cp .env.example .env
uvicorn app.main:app --reload --port 8000
```

启动后自动建表（SQLite 默认库 `sift.db`），接口文档见 http://127.0.0.1:8000/docs 。

## 采集

```bash
python -m app.collect --seed        # 首次：导入 28 个信息源并采集
python -m app.collect              # 日常：采集全部启用来源
python -m app.collect --source nature --limit 5
python -m app.scheduler --interval 1800   # 常驻：每 30 分钟一轮
python -m app.scheduler --once            # 只跑一轮（配 cron）
```

采集链路：拉 RSS → 请求原文页 → Trafilatura 提正文与 og:image →
URL 归一化 + 正文指纹去重 → 关键词归类 → 可靠性分级 → 落 `articles` 表。

信息源清单在 `app/data/sources.json`，改清单不用改代码；
`--overwrite` 会把清单里的改动同步到已有记录（默认不覆盖，避免把已停用的源重新打开）。

## 模型 Key 的处理

服务端**不保存** API Key。客户端每次调用需要模型的接口时，通过请求头透传：

| Header | 说明 |
| --- | --- |
| `X-Sift-Base-Url` | OpenAI 兼容接口地址，默认 `https://api.openai.com/v1` |
| `X-Sift-Model-Key` | 用户自己的 API Key |
| `X-Sift-Model` | 模型名称 |

Key 只在单次请求内存中使用，不落库、不写日志、不进埋点。生产环境必须走 HTTPS。

## 接口

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| GET | `/health` | 健康检查 |
| GET | `/api/articles?limit=20&source_id=` | 采集到的文章（自检用） |
| GET | `/api/feed?limit=10` | 读取缓存信息流（不需要 Key，秒开） |
| POST | `/api/feed/refresh` | 调模型生成一批新内容（需要 Key） |
| POST | `/api/feedback` | 上报行为信号并更新画像 |
| GET / PUT | `/api/profile` | 读取 / 覆盖本地画像 |
| GET / POST | `/api/sources` | 来源列表 / 新增或更新来源 |
| PATCH | `/api/sources/{id}/enabled` | 启停来源 |
| POST | `/api/models/test` | 接口连通性测试 |

## 分层

- `app/api/` 路由与入参校验
- `app/services/collect.py` RSS 采集编排（拉取 → 提取 → 去重 → 入库）
- `app/services/extract.py` Trafilatura 正文与 og:image 提取
- `app/services/dedup.py` URL 归一化、正文指纹、标题相似度
- `app/services/llm.py` OpenAI 兼容调用与错误归类
- `app/services/prompt.py` 推荐提示词（与产品文档 6.1 同步）
- `app/services/reliability.py` 基于来源与证据的可靠性分级
- `app/services/recommend.py` 规则过滤 → 80/20 分档 → 模型排序 → 落库

## 已知取舍

- `has_original_evidence` 目前恒为 False，“找出原文里的官方文件”留给阶段三的模型判断 + 人工抽样。
- 关键词归类只是兰位方案，语义分类会在阶段三接入模型。
- 单轮采集每源上限 25 条，避免首次暴力拉取全部历史。
