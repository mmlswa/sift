"""首批信息源的导入与校验。

源清单放在 app/data/sources.json，改清单无需改代码。
"""

from __future__ import annotations

import json
from pathlib import Path

from sqlalchemy import select
from sqlalchemy.orm import Session

from .models import Source

DATA_FILE = Path(__file__).parent / "data" / "sources.json"


def load_seed_definitions() -> list[dict]:
    raw = json.loads(DATA_FILE.read_text(encoding="utf-8"))
    if not isinstance(raw, list):
        raise ValueError("sources.json 必须是数组")
    return raw


def sync_seed_sources(db: Session, *, overwrite: bool = False) -> tuple[int, int]:
    """返回 (新增数, 更新数)。overwrite=False 时不动已有来源的启停状态。"""

    created = 0
    updated = 0
    for item in load_seed_definitions():
        existing = db.get(Source, item["source_id"])
        if existing is None:
            db.add(Source(**item))
            created += 1
            continue
        if not overwrite:
            continue
        for key, value in item.items():
            setattr(existing, key, value)
        updated += 1
    db.commit()
    return created, updated


def list_seed_ids() -> list[str]:
    return [item["source_id"] for item in load_seed_definitions()]


def enabled_source_count(db: Session) -> int:
    return len(db.execute(select(Source).where(Source.enabled.is_(True))).scalars().all())
