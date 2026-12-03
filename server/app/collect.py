"""RSS 采集命令。

用法：
    python -m app.collect --seed          # 首次：导入首批信息源并采集
    python -m app.collect                 # 日常：采集全部启用来源
    python -m app.collect --source nature --limit 5
    python -m app.collect --overwrite     # 用 sources.json 覆盖已有来源配置
"""

from __future__ import annotations

import argparse
import asyncio

from sqlalchemy import func, select

from .db import Base, SessionLocal, engine
from .models import Article
from .seeds import enabled_source_count, sync_seed_sources
from .services.collect import collect_all


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Sift RSS 采集")
    parser.add_argument("--seed", action="store_true", help="导入或同步 app/data/sources.json")
    parser.add_argument("--overwrite", action="store_true", help="同步时覆盖已有来源配置")
    parser.add_argument("--source", action="append", help="只采集指定 source_id，可重复")
    parser.add_argument("--limit", type=int, default=25, help="每个来源最多处理条数")
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    Base.metadata.create_all(bind=engine)

    with SessionLocal() as db:
        if args.seed:
            created, updated = sync_seed_sources(db, overwrite=args.overwrite)
            print(f"信息源同步：新增 {created}，更新 {updated}，当前启用 {enabled_source_count(db)} 个")

        if enabled_source_count(db) == 0:
            print("没有启用的信息源，先执行：python -m app.collect --seed")
            return 1

        stats = asyncio.run(collect_all(db, source_ids=args.source, limit=args.limit))

        for item in stats:
            print("·", item.summary())

        total = db.execute(select(func.count()).select_from(Article)).scalar_one()
        new_total = sum(item.created for item in stats)
        print(f"本次新增 {new_total} 条，库内共 {total} 条文章")
        failed = [item for item in stats if item.error]
        if failed:
            print(f"有 {len(failed)} 个来源异常，可稍后重试或在 sources.json 里停用")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
