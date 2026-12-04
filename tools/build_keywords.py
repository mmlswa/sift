#!/usr/bin/env python3
"""把源词表展开成 data/keywords.json。

源表在 server/app/data/lexicon.py，词条写法 `主词==别名1,别名2`。
这里做两件事：
1. 展开别名与英文大小写、连字符、空格变体；
2. 给核心名词配通用后缀，生成新闻里常见的组合（「固态电池」→「固态电池产业」）。

不联网。想补现代科技词就往 lexicon.py 里加，跑一遍这个脚本即可。

用法：
    python tools/build_keywords.py
    python tools/build_keywords.py --min-weight 0.5
"""

from __future__ import annotations

import argparse
import importlib.util
import json
import re
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "server" / "app" / "data"
OUT = DATA / "keywords.json"

HAN = re.compile(r"^[\u4e00-\u9fff]+$")

# 这些后缀几乎能和任何领域名词组成新闻短语
SUFFIXES = ("产业", "市场", "产品", "技术", "公司", "价格", "政策", "成本", "供应链", "投资")

# 动词、形容词做根词会拼出病句，直接排除
BAD_EDGE = set("裁增降扩涨跌买卖做让使收发推开进变改选比超破管治打杀禁罚测评审考")

COMPOUND_CATEGORIES = {
    "chip", "ai", "tech", "mobile", "ev", "business", "finance", "energy",
    "health", "policy", "science", "space", "security", "consumer", "travel",
    "education", "career", "gaming", "entertainment", "sports", "international",
    "social", "company", "product",
}


def norm(term: str) -> str:
    return re.sub(r"\s+", " ", term.strip().lower())


def variants(term: str) -> list[str]:
    term = term.strip()
    if not term:
        return []
    out = [term]
    if term.isascii():
        low = term.lower()
        out += [low, low.replace("-", " "), low.replace(" ", "-"), low.replace(" ", "")]
    return out


def add(table: dict[str, dict], term: str, category: str, weight: float) -> None:
    term = term.strip()
    if len(term) < 2 or len(term) > 24:
        return
    key = norm(term)
    if not key:
        return
    base = min(1.0, weight + (0.1 if HAN.match(term) and len(term) >= 4 else 0.0))
    entry = table.get(key)
    if entry is None:
        table[key] = {"k": term, "n": key, "c": category, "w": round(base, 3)}
    elif base > entry["w"]:
        entry.update({"k": term, "c": category, "w": round(base, 3)})


def load_source(table: dict[str, dict]) -> None:
    """优先用 server 包里的源表，失败时按文件路径读，避免依赖 sys.path。"""

    try:
        from server.app.data.lexicon import ENTITIES, LEXICON  # type: ignore
    except Exception:
        spec = importlib.util.spec_from_file_location("sift_lexicon", DATA / "lexicon.py")
        module = importlib.util.module_from_spec(spec)
        sys.modules["sift_lexicon"] = module
        assert spec and spec.loader
        spec.loader.exec_module(module)
        ENTITIES, LEXICON = module.ENTITIES, module.LEXICON

    for source in (LEXICON, ENTITIES):
        for category, (base_weight, blob) in source.items():
            for chunk in blob.split(","):
                chunk = chunk.strip()
                if not chunk:
                    continue
                if "==" in chunk:
                    head, _, alias_blob = chunk.partition("==")
                    aliases = [a.strip() for a in alias_blob.split(",") if a.strip()]
                else:
                    head, aliases = chunk, []
                for word in [head, *aliases]:
                    for variant in variants(word):
                        add(table, variant, category, base_weight)


def expand_compounds(table: dict[str, dict], max_new: int = 6000) -> int:
    created = 0
    snapshot = list(table.values())
    for entry in snapshot:
        root = entry["k"]
        if entry["c"] not in COMPOUND_CATEGORIES or not (2 <= len(root) <= 4):
            continue
        if root[-1] in BAD_EDGE:
            continue
        for suffix in SUFFIXES:
            if created >= max_new:
                return created
            phrase = root + suffix
            key = norm(phrase)
            if key in table:
                continue
            add(table, phrase, entry["c"], max(0.25, entry["w"] - 0.22))
            created += 1
    return created


def build(write: bool = True, min_weight: float = 0.0) -> dict:
    table: dict[str, dict] = {}
    load_source(table)
    curated = len(table)
    mined = expand_compounds(table)

    items = [e for e in table.values() if e["w"] >= min_weight]
    items.sort(key=lambda e: (-e["w"], e["n"]))
    payload = {
        "version": 3,
        "generated_by": "tools/build_keywords.py",
        "count": len(items),
        "curated": curated,
        "mined": mined,
        "items": items,
    }
    if write:
        OUT.write_text(json.dumps(payload, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    return payload


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--min-weight", type=float, default=0.0)
    args = parser.parse_args()

    payload = build(min_weight=args.min_weight)
    print(f"keywords: {payload['count']} (curated {payload['curated']}, compounds {payload['mined']})")
    for category, count in Counter(e["c"] for e in payload["items"]).most_common():
        print(f"  {category:14s} {count}")


if __name__ == "__main__":
    main()
