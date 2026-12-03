# Sift Server

FastAPI 后端：内容采集、可靠性评估、模型结构化抽取与本地排版。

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
python -m app.seeds                 # 写入 28 个内置信息源
python -m app.collect --limit 3     # 手动跑一轮采集，每源 3 条
python -m app.scheduler             # 常驻定时采集
```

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
| GET | `/api/feed?limit=10` | 读取缓存信息流（不需要 Key，秒开），带 `pages` 分屏 |
| POST | `/api/feed/refresh` | 调模型抽取一批新内容（需要 Key） |
| GET | `/api/articles` | 已采集文章列表 |
| POST | `/api/feedback` | 上报行为信号并更新画像 |
| GET / PUT | `/api/profile` | 读取 / 覆盖本地画像 |
| GET / POST | `/api/sources` | 来源列表 / 新增或更新来源 |
| PATCH | `/api/sources/{id}/enabled` | 启停来源 |
| POST | `/api/models/test` | 接口连通性测试 |

## 模型契约

模型被视为**不可信的信息抽取器**，只输出五个字段：

```json
{
  "items": [
    {
      "article_id": "a1b2c3",
      "title": "中文标题",
      "url": "https://原文链接",
      "image_url": "https://配图直链",
      "keywords": ["关键词 1", "关键词 2"],
      "weight": 0.82
    }
  ]
}
```

- 编造的 `article_id` 直接丢弃；
- `url` / `image_url` 不采信模型值，一律回填 `articles` 表里的 `canonical_url` / `image_url`；
- `weight` 夹在 0～1，`keywords` 最多保留 5 个；
- 摘要、推荐理由、分类、排版、分屏与最终顺序全部由本地算法完成。

排序公式：`score = 0.7 × 模型权重 + 0.3 × 画像匹配`，按 `explore_ratio` 保留探索位。
画像匹配同时看模型关键词与文章主题，命中词会写进推荐理由。

## 分屏

每条内容带 `layout`：无图且摘要 ≤ 110 字的为 `compact`；`pages` 给出每一屏放哪些 `article_id`，
连续两条 `compact` 合为一屏，客户端不用自己判断排版。

## 分层

- `app/api/` 路由与入参校验
- `app/services/llm.py` OpenAI 兼容调用与错误归类
- `app/services/prompt.py` 信息抽取提示词（约束只输出结构化字段）
- `app/services/reliability.py` 基于来源与证据的可靠性分级
- `app/services/recommend.py` 候选筛选 → 模型抽取 → 校验回填 → 叫本地排序 → 落库
- `app/services/compose.py` 本地摘要、分类、推荐理由、排版与分屏
- `app/services/{dedup,extract,collect}.py` URL 归一化、正文提取、采集流水

## 升级注意

`DigestItem` 新增 `keywords`、`layout` 两列，`create_all` 不会给已有表加列：

```sql
ALTER TABLE digest_items ADD COLUMN keywords JSON;
ALTER TABLE digest_items ADD COLUMN layout VARCHAR(16);
```

或者直接删掉 `digest_items` 表让它重建（历史生成结果不影响采集）。

## 状态

阶段一～三完成：工程骨架、采集（28 源实测连通）、模型抽取 + 本地排版与排序。
验证用替身模型（62 篇真实文章）跑通，真实 Key 的选文调用待补；阶段四客户端联调未开始。
