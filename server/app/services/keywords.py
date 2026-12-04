"""本地关键词库：加载、匹配、打分。

词库是离线的 data/keywords.json（见 tools/build_keywords.py），
不在请求里现造词，保证同一段文本每次抽出来的关键词都一样，可复现。

匹配走前缀树，最长优先，避免「大模型」被「模型」抢先命中；
英文要求词边界，防止 "ai" 命中 "said" 这种。
仓库里没有 keywords.json 时，会直接用源词表就地生成一份（不联网、不写盘）。
"""

from __future__ import annotations

import json
import math
import re
import unicodedata
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

DATA_PATH = Path(__file__).resolve().parents[1] / "data" / "keywords.json"

_SPACE = re.compile(r"\s+")


def normalize(text: str) -> str:
    text = unicodedata.normalize("NFKC", text or "").lower()
    return _SPACE.sub(" ", text)


@dataclass(frozen=True, slots=True)
class Entry:
    term: str
    norm: str
    category: str
    weight: float


@dataclass(slots=True)
class Hit:
    term: str
    category: str
    weight: float
    count: int
    in_title: bool
    score: float = 0.0

    @property
    def key(self) -> str:
        return normalize(self.term)


class _Node:
    __slots__ = ("children", "entry")

    def __init__(self) -> None:
        self.children: dict[str, _Node] = {}
        self.entry: Entry | None = None


class KeywordLibrary:
    """词库本体。进程内只加载一次，七千多词，构建前缀树不到 100ms。"""

    def __init__(self, path: Path = DATA_PATH) -> None:
        payload = self._load(path)
        self.version: int = payload.get("version", 0)
        self.entries: dict[str, Entry] = {}
        self.root = _Node()
        for item in payload.get("items", []):
            term = str(item.get("k") or "").strip()
            key = normalize(item.get("n") or term)
            if len(key) < 2:
                continue
            entry = Entry(
                term=term,
                norm=key,
                category=str(item.get("c") or "general"),
                weight=float(item.get("w") or 0.3),
            )
            self.entries.setdefault(key, entry)
            self._insert(entry)

        self.categories = sorted({e.category for e in self.entries.values()})

    @staticmethod
    def _load(path: Path) -> dict:
        """优先读构建产物；仓库里没有就地用源词表生成（不联网、不写盘）。"""

        if path.exists():
            return json.loads(path.read_text(encoding="utf-8"))

        import importlib.util
        import sys

        repo_root = path.resolve().parents[3]
        script = repo_root / "tools" / "build_keywords.py"
        if not script.exists():
            raise FileNotFoundError(f"关键词库缺失，且找不到构建脚本：{script}")

        module_name = "sift_build_keywords"
        spec = importlib.util.spec_from_file_location(module_name, script)
        module = importlib.util.module_from_spec(spec)
        sys.modules[module_name] = module
        assert spec and spec.loader
        spec.loader.exec_module(module)
        return module.build(write=False)

    def _insert(self, entry: Entry) -> None:
        node = self.root
        for ch in entry.norm:
            node = node.children.setdefault(ch, _Node())
        # 同一词面只保留权重高的
        if node.entry is None or entry.weight > node.entry.weight:
            node.entry = entry

    def __len__(self) -> int:
        return len(self.entries)

    def stats(self) -> dict:
        by_category: dict[str, int] = {}
        for entry in self.entries.values():
            by_category[entry.category] = by_category.get(entry.category, 0) + 1
        return {
            "version": self.version,
            "count": len(self.entries),
            "categories": dict(sorted(by_category.items(), key=lambda kv: -kv[1])),
        }

    def lookup(self, term: str) -> Entry | None:
        return self.entries.get(normalize(term))

    def suggest(self, prefix: str, limit: int = 10) -> list[Entry]:
        prefix = normalize(prefix)
        if not prefix:
            return []
        node = self.root
        for ch in prefix:
            node = node.children.get(ch)
            if node is None:
                return []
        out: list[Entry] = []

        def walk(current: _Node) -> None:
            if len(out) >= limit:
                return
            if current.entry is not None:
                out.append(current.entry)
            for ch in sorted(current.children):
                walk(current.children[ch])
                if len(out) >= limit:
                    return

        walk(node)
        return out

    def extract(self, text: str, *, title: str = "", limit: int = 8) -> list[Hit]:
        """抽关键词。标题命中额外加权，命中次数取对数，避免长文堆频。"""

        body = normalize(text)
        head = normalize(title)
        if not body and not head:
            return []

        counts: dict[str, int] = {}
        in_title: dict[str, int] = {}
        for source, is_title in ((body, False), (head, True)):
            if not source:
                continue
            i = 0
            length = len(source)
            while i < length:
                node = self.root
                j = i
                matched: Entry | None = None
                matched_end = i
                while j < length:
                    node = node.children.get(source[j])
                    if node is None:
                        break
                    j += 1
                    if node.entry is not None and self._boundary_ok(source, j, node.entry.norm):
                        matched = node.entry
                        matched_end = j
                if matched is None:
                    i += 1
                    continue
                key = matched.norm
                counts[key] = counts.get(key, 0) + 1
                if is_title:
                    in_title[key] = in_title.get(key, 0) + 1
                i = max(matched_end, i + 1)

        hits: list[Hit] = []
        for key, count in counts.items():
            entry = self.entries[key]
            score = entry.weight
            if in_title.get(key):
                score *= 1.6
            score *= 1 + 0.12 * math.log1p(count)
            # 长词更具体，轻微抬权重
            if len(key) >= 4:
                score *= 1.08
            hits.append(
                Hit(
                    term=entry.term,
                    category=entry.category,
                    weight=entry.weight,
                    count=count,
                    in_title=bool(in_title.get(key)),
                    score=round(score, 4),
                )
            )

        hits.sort(key=lambda h: (h.score, len(h.term)), reverse=True)
        # 同一次抽取里去掉被更长词包含的短词（「芯片」被「存储芯片」吃掉）
        picked: list[Hit] = []
        for hit in hits:
            if any(hit.term != other.term and hit.term in other.term for other in picked):
                continue
            picked.append(hit)
            if len(picked) >= limit:
                break
        return picked

    @staticmethod
    def _boundary_ok(text: str, end: int, term: str) -> bool:
        """英文词要求两侧不是字母数字，中文不用管。"""

        if not term.isascii():
            return True
        if end < len(text) and (text[end].isalnum() or text[end] in "-_"):
            return False
        start = end - len(term)
        if start > 0 and (text[start - 1].isalnum() or text[start - 1] in "-_"):
            return False
        return True


@lru_cache(maxsize=1)
def library() -> KeywordLibrary:
    return KeywordLibrary()


def extract(text: str, *, title: str = "", limit: int = 8) -> list[Hit]:
    return library().extract(text, title=title, limit=limit)


def top_terms(category: str | None = None, limit: int = 40) -> list[Entry]:
    entries = library().entries.values()
    if category:
        entries = [e for e in entries if e.category == category]
    return sorted(entries, key=lambda e: -e.weight)[:limit]
