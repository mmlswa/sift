"""用户画像：关键词级兴趣向量。

不填兴趣问卷。画像完全由行为累积：打开、收藏、读完、快滑、不感兴趣。
权重存归一化后的关键词（词库词面），带时间衰减，长期不碰的兴趣自己淡出。
"""

from __future__ import annotations

import math
from dataclasses import dataclass, field
from datetime import datetime, timezone

from .keywords import Hit, normalize

HALF_LIFE_DAYS = 21.0
MAX_KEYWORDS = 400
CAP = 1.0

# 行为 → 关键词增量。负反馈给得比正反馈重，避免一次误点把兴趣带偏。
ACTION_DELTA: dict[str, float] = {
    "like": 0.18,
    "save": 0.24,
    "read_later": 0.14,
    "open": 0.10,
    "read_full": 0.16,
    "skip_fast": -0.08,
    "dislike": -0.38,
}


def _now() -> datetime:
    return datetime.now(timezone.utc)


@dataclass(slots=True)
class ProfileVector:
    keywords: dict[str, float] = field(default_factory=dict)
    categories: dict[str, float] = field(default_factory=dict)
    updated_at: datetime = field(default_factory=_now)

    # ---------- 序列化 ----------

    @classmethod
    def from_json(cls, payload: object) -> "ProfileVector":
        data = payload if isinstance(payload, dict) else {}
        keywords = data.get("kw") if isinstance(data.get("kw"), dict) else {}
        categories = data.get("cat") if isinstance(data.get("cat"), dict) else {}
        stamp = data.get("updated_at")
        try:
            updated = datetime.fromisoformat(str(stamp)) if stamp else _now()
        except ValueError:
            updated = _now()
        return cls(
            keywords={str(k): float(v) for k, v in keywords.items()},
            categories={str(k): float(v) for k, v in categories.items()},
            updated_at=updated,
        )

    def to_json(self) -> dict:
        return {
            "kw": {k: round(v, 4) for k, v in self.keywords.items()},
            "cat": {k: round(v, 4) for k, v in self.categories.items()},
            "updated_at": self.updated_at.isoformat(),
            "version": 2,
        }

    # ---------- 更新 ----------

    def decay(self, now: datetime | None = None) -> None:
        now = now or _now()
        days = max(0.0, (now - self.updated_at).total_seconds() / 86400)
        if days < 0.5:
            return
        factor = 0.5 ** (days / HALF_LIFE_DAYS)
        for table in (self.keywords, self.categories):
            for key in list(table):
                value = table[key] * factor
                if abs(value) < 0.01:
                    del table[key]
                else:
                    table[key] = value

    def apply(self, hits: list[Hit], action: str, *, now: datetime | None = None) -> None:
        delta = ACTION_DELTA.get(action)
        if not delta or not hits:
            return
        self.decay(now)

        # 一条内容里的关键词按权重分摊增量，长尾词不至于和主词吃得一样多
        total = sum(max(h.score, 0.01) for h in hits) or 1.0
        for hit in hits:
            share = max(hit.score, 0.01) / total
            key = normalize(hit.term)
            self.keywords[key] = _clip(self.keywords.get(key, 0.0) + delta * (0.4 + 0.6 * share))

        # 分类层面同时记一份，关键词稀疏时靠它兜底
        for hit in hits:
            share = max(hit.score, 0.01) / total
            self.categories[hit.category] = _clip(
                self.categories.get(hit.category, 0.0) + delta * 0.5 * share
            )

        self._prune()
        self.updated_at = now or _now()

    def _prune(self) -> None:
        if len(self.keywords) <= MAX_KEYWORDS:
            return
        keep = sorted(self.keywords.items(), key=lambda kv: -abs(kv[1]))[:MAX_KEYWORDS]
        self.keywords = dict(keep)

    # ---------- 匹配 ----------

    def match(self, hits: list[Hit]) -> tuple[float, list[str]]:
        """0～1 的相关度。命中越集中、权重越高，分越高。

        关键词权重乘上画像亲和度求和，再除以总权重，避免「词多就分高」。
        """

        if not hits:
            return 0.0, []
        total = sum(h.score for h in hits) or 1.0
        weighted = 0.0
        matched: list[tuple[float, str]] = []
        for hit in hits:
            affinity = self.keywords.get(normalize(hit.term), 0.0)
            if affinity > 0:
                weighted += hit.score * affinity
                matched.append((hit.score * affinity, hit.term))
        keyword_score = weighted / total

        category_score = 0.0
        seen: set[str] = set()
        for hit in hits:
            if hit.category in seen:
                continue
            seen.add(hit.category)
            category_score = max(category_score, self.categories.get(hit.category, 0.0))
        category_score *= 0.25

        score = _clip01(keyword_score * 2.2 + category_score)
        matched.sort(reverse=True)
        return score, [term for _, term in matched[:3]]

    def avoid_terms(self, threshold: float = -0.18) -> list[str]:
        return [k for k, v in self.keywords.items() if v <= threshold]

    def top(self, limit: int = 30) -> list[tuple[str, float]]:
        return sorted(self.keywords.items(), key=lambda kv: -kv[1])[:limit]

    def top_categories(self, limit: int = 8) -> list[tuple[str, float]]:
        return sorted(self.categories.items(), key=lambda kv: -kv[1])[:limit]


def _clip(value: float) -> float:
    return max(-CAP, min(CAP, value))


def _clip01(value: float) -> float:
    return max(0.0, min(1.0, value))


def freshness(published_at: datetime | None, now: datetime | None = None) -> float:
    """新鲜度：24 小时内接近 1，三天后快速掉。"""

    if published_at is None:
        return 0.45
    now = now or _now()
    if published_at.tzinfo is None:
        published_at = published_at.replace(tzinfo=timezone.utc)
    hours = max(0.0, (now - published_at).total_seconds() / 3600)
    return round(math.exp(-hours / 36.0), 4)


def source_quality(trust_level: str) -> float:
    return {"high": 1.0, "medium": 0.62, "pending": 0.35}.get(trust_level, 0.4)
