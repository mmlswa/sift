"""常驻采集进程。

    python -m app.scheduler --interval 1800   # 每 30 分钟采集一轮
    python -m app.scheduler --once            # 只跑一轮，便于 cron
"""

from __future__ import annotations

import argparse
import asyncio
import logging

from sqlalchemy import func, select

from .db import Base, SessionLocal, engine
from .models import Article
from .seeds import enabled_source_count
from .services.collect import collect_all

logger = logging.getLogger("sift.scheduler")


async def collect_once(limit: int) -> int:
    with SessionLocal() as db:
        stats = await collect_all(db, limit=limit)
        total = db.execute(select(func.count()).select_from(Article)).scalar_one()
    created = sum(item.created for item in stats)
    for item in stats:
        logger.info(item.summary())
    logger.info("本轮新增 %s 条，库内共 %s 条", created, total)
    return created


async def run(interval: int, limit: int, once: bool) -> None:
    while True:
        try:
            await collect_once(limit)
        except Exception:
            logger.exception("采集轮次异常，下一轮继续")
        if once:
            return
        await asyncio.sleep(interval)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Sift 定时采集")
    parser.add_argument("--interval", type=int, default=1800, help="两轮之间的秒数")
    parser.add_argument("--limit", type=int, default=25, help="每个来源最多处理条数")
    parser.add_argument("--once", action="store_true", help="只跑一轮")
    args = parser.parse_args(argv)

    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    Base.metadata.create_all(bind=engine)

    with SessionLocal() as db:
        if enabled_source_count(db) == 0:
            logger.error("没有启用的信息源，先执行：python -m app.collect --seed")
            return 1

    asyncio.run(run(args.interval, args.limit, args.once))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
