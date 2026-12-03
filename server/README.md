# Sift Server

FastAPI 后端：内容服务、可靠性评估与个性化推荐编排。

## 运行

```bash
cd server
python -m venv .venv && source .venv/bin/activate   # Windows: .venv\Scripts\activate
pip install -r requirements.txt
cp .env.example .env
uvicorn app.main:app --reload --port 8000
```

启动后自动建表（SQLite 默认库 `sift.db`），接口文档见 http://127.0.0.1:8000/docs 。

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
| GET | `/api/feed?limit=10` | 读取缓存信息流（不需要 Key，秒开） |
| POST | `/api/feed/refresh` | 调模型生成一批新内容（需要 Key） |
| POST | `/api/feedback` | 上报行为信号并更新画像 |
| GET / PUT | `/api/profile` | 读取 / 覆盖本地画像 |
| GET / POST | `/api/sources` | 来源列表 / 新增或更新来源 |
| PATCH | `/api/sources/{id}/enabled` | 启停来源 |
| POST | `/api/models/test` | 接口连通性测试 |

## 分层

- `app/api/` 路由与入参校验
- `app/services/llm.py` OpenAI 兼容调用与错误归类
- `app/services/prompt.py` 推荐提示词（与产品文档 6.1 同步）
- `app/services/reliability.py` 基于来源与证据的可靠性分级
- `app/services/recommend.py` 规则过滤 → 80/20 分档 → 模型排序 → 落库

## 状态

阶段一完成：工程骨架、数据模型、接口、提示词与可靠性评估。
RSS 采集、正文提取、去重（阶段二）尚未实现，`articles` 表当前为空，信息流会返回空列表。
