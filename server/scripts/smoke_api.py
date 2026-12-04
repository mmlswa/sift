"""接口冒烟：建临时库 → 塞几条新闻 → 调 /api/feed/refresh → 看返回结构。

跑法：cd server && .venv/bin/python scripts/smoke_api.py
"""

from __future__ import annotations

import os
import sys
import tempfile
from datetime import datetime, timedelta, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

db_file = Path(tempfile.gettempdir()) / "sift_smoke.db"
if db_file.exists():
    db_file.unlink()
os.environ["DATABASE_URL"] = f"sqlite:///{db_file}"

from fastapi.testclient import TestClient  # noqa: E402

from app.db import SessionLocal, ensure_schema  # noqa: E402
from app.main import app  # noqa: E402
from app.models import Article, Source  # noqa: E402

SAMPLES = [
    ("宁德时代固态电池中试线投产，2027 年装车", "固态电池能量密度 500Wh/kg，产线良率爬坡中。"),
    ("DeepSeek 推理模型降价，输入每百万 token 一元", "官方称数学与代码基准接近闭源一线。"),
    ("存储芯片现货价三周连涨", "DRAM 环比涨 12%，AI 服务器需求拉动。"),
    ("国足公布集训名单", "三名新人入选，下周昆明集结。"),
]


def main() -> None:
    ensure_schema()
    db = SessionLocal()
    db.add(
        Source(
            source_id="demo",
            name="示例来源",
            domain="example.com",
            feed_url="https://example.com/rss",
            trust_level="medium",
        )
    )
    now = datetime.now(timezone.utc)
    for index, (title, excerpt) in enumerate(SAMPLES):
        db.add(
            Article(
                article_id=f"demo{index}",
                source_id="demo",
                title=title,
                canonical_url=f"https://example.com/{index}",
                content_excerpt=excerpt,
                published_at=now - timedelta(hours=index * 3),
                topics=["technology"],
                reliability_level="medium",
                content_hash=f"hash{index}",
            )
        )
    db.commit()
    db.close()

    client = TestClient(app)
    print("health:", client.get("/health").json())
    print("keywords:", client.get("/api/keywords/stats").json()["count"])

    resp = client.post("/api/feed/refresh")
    print("refresh:", resp.status_code)
    if resp.status_code != 200:
        print(resp.text[:500])
        return
    items = resp.json().get("items", [])
    print("条数:", len(items))
    for item in items:
        print(
            " -",
            item["personalized_title"][:28],
            "| score",
            round(item["relevance_score"], 2),
            "| layout",
            item["layout"],
            "| kw",
            item.get("keywords"),
        )

    cached = client.get("/api/feed").json()
    print("缓存读取:", len(cached.get("items", [])))


if __name__ == "__main__":
    main()
