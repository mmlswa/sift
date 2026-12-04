"""排序融合：模型判断 + 画像匹配 + 新鲜度 + 来源质量，再做多样性。

模型给的是「这条内容本身值不值得看」，画像给的是「跟你有没有关系」，
两者分开算，最后才加权，避免模型把个人偏好和内容质量混成一个数。
"""

from __future__ import annotations

import math
from dataclasses import dataclass, field

W_RELEVANCE = 0.44
W_MATCH = 0.36
W_FRESH = 0.12
W_QUALITY = 0.08

# 贪心挑选时对同来源、同主类的惩罚，防止一屏全是同一家、同一话题
PENALTY_SOURCE = 0.16
PENALTY_CATEGORY = 0.10
PENALTY_TOPIC = 0.10


@dataclass(slots=True)
class Candidate:
    article_id: str
    title: str = ""
    source_id: str = ""
    category: str = "general"
    relevance: float = 0.5          # 模型权重
    match: float = 0.0              # 画像匹配
    fresh: float = 0.5
    quality: float = 0.6
    keywords: list[str] = field(default_factory=list)
    topics: list[str] = field(default_factory=list)
    explore: bool = False
    score: float = 0.0

    def base_score(self) -> float:
        return (
            W_RELEVANCE * self.relevance
            + W_MATCH * self.match
            + W_FRESH * self.fresh
            + W_QUALITY * self.quality
        )


def rank(candidates: list[Candidate], *, limit: int, explore_ratio: float = 0.2) -> list[Candidate]:
    """打分 + 贪心去重。探索位保证屏上至少有一条低匹配内容。"""

    if not candidates or limit <= 0:
        return []

    for item in candidates:
        item.score = round(item.base_score(), 4)

    pool = sorted(candidates, key=lambda c: -c.score)
    picked: list[Candidate] = []
    source_count: dict[str, int] = {}
    category_count: dict[str, int] = {}

    while pool and len(picked) < limit:
        best_index = 0
        best_value = -1e9
        for index, item in enumerate(pool):
            value = item.score
            value -= PENALTY_SOURCE * source_count.get(item.source_id, 0)
            value -= PENALTY_CATEGORY * category_count.get(item.category, 0)
            if item.topics:
                shared = sum(1 for t in item.topics if t in _picked_topics(picked))
                value -= PENALTY_TOPIC * shared
            if value > best_value:
                best_value = value
                best_index = index
        chosen = pool.pop(best_index)
        chosen.score = round(max(best_value, 0.0), 4)
        picked.append(chosen)
        source_count[chosen.source_id] = source_count.get(chosen.source_id, 0) + 1
        category_count[chosen.category] = category_count.get(chosen.category, 0) + 1

    explore_slots = max(1, int(round(limit * explore_ratio))) if limit >= 3 else 0
    if explore_slots:
        low_match = sorted(
            (c for c in candidates if c.match < 0.3), key=lambda c: -c.fresh
        )
        picked_ids = {item.article_id for item in picked}
        already = sum(1 for item in picked if item.match < 0.3)
        need = explore_slots - already
        if need > 0 and low_match:
            extras = [c for c in low_match if c.article_id not in picked_ids][:need]
            if extras:
                keep = max(0, limit - len(extras))
                picked = picked[:keep] + extras
        # 只把最不匹配的那几条标成探索，客户端据此换一种呈现
        low_in_screen = sorted((c for c in picked if c.match < 0.3), key=lambda c: c.match)
        for item in low_in_screen[:explore_slots]:
            item.explore = True
    return picked


def _picked_topics(picked: list[Candidate]) -> set[str]:
    out: set[str] = set()
    for item in picked[:6]:
        out.update(item.topics)
    return out


def entropy_weights(values: list[float]) -> list[float]:
    """把一组原始分归一到 0～1，供展示或调试用。"""

    if not values:
        return []
    lo, hi = min(values), max(values)
    if math.isclose(lo, hi):
        return [0.5 for _ in values]
    return [round((v - lo) / (hi - lo), 4) for v in values]
