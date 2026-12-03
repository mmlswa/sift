"""本地组装与排版。

模型只返回结构化字段（标题 / 链接 / 图片 / 关键词 / 权重），
摘要、推荐理由、分类、排序、分屏全部由这里算，模型不参与写作。
"""

from __future__ import annotations

import re
from dataclasses import dataclass

COMPACT_SUMMARY_LIMIT = 110

# 分类只用于展示，主题名太长会挤掉标题，这里给短标签。
TOPIC_LABELS = {
    "artificial_intelligence": "AI",
    "technology": "科技",
    "science": "科学",
    "business": "商业",
    "policy": "政策",
    "health": "健康",
    "general": "综合",
}


@dataclass(slots=True)
class ScoredItem:
    article_id: str
    weight: float
    match: float
    score: float


def rank_items(
    items: list[ScoredItem],
    *,
    limit: int,
    explore_ratio: float = 0.2,
) -> list[ScoredItem]:
    """本地排序：模型权重为主、画像匹配为辅，再按比例插入探索内容。

    score = 0.7 * 模型权重 + 0.3 * 画像匹配
    探索位只对 match < 0.3 的条目开放，避免信息茧房。
    """

    ordered = sorted(items, key=lambda it: it.score, reverse=True)
    if len(ordered) <= limit:
        return ordered

    picked = ordered[:limit]
    explore_target = max(1, round(limit * explore_ratio))
    explore_picked = [it for it in picked if it.match < 0.3]

    if len(explore_picked) < explore_target:
        pool = [it for it in ordered[limit:] if it.match < 0.3]
        for candidate in pool[: explore_target - len(explore_picked)]:
            # 换掉尾部匹配度最高、价值最低的那条
            victims = [it for it in picked if it.match >= 0.3]
            if not victims:
                break
            victim = min(victims, key=lambda it: it.score)
            picked.remove(victim)
            picked.append(candidate)

    picked.sort(key=lambda it: it.score, reverse=True)
    return picked


def build_summary(excerpt: str, limit: int = 160) -> str:
    """本地截断原文摘录，优先在句末断开，绝不改写原意。"""

    text = re.sub(r"\s+", " ", (excerpt or "")).strip()
    if not text:
        return ""
    if len(text) <= limit:
        return text

    window = text[: limit + 40]
    cut = max(window.rfind("。"), window.rfind(". "), window.rfind("！"), window.rfind("？"))
    if cut >= limit // 2:
        return window[: cut + 1].strip()
    return text[:limit].rstrip() + "…"


def pick_category(keywords: list[str], topics: list[str], fallback: str = "综合") -> str:
    """分类只做展示用，取关键词里最像领域词的一个。"""

    for keyword in keywords:
        word = keyword.strip()
        if len(word) >= 3 and word.isascii():
            return word.upper()
    for topic in topics:
        label = TOPIC_LABELS.get(topic)
        if label:
            return label
    if topics:
        return topics[0].replace("_", " ").upper()
    return fallback


def build_reason(
    *,
    keywords: list[str],
    match: float,
    is_explore: bool,
    source_name: str,
    matched_term: str = "",
) -> str:
    """推荐理由由本地规则模板生成，不做主观评价。"""

    parts: list[str] = []
    if is_explore:
        parts.append("你还没读过这一类，本次作为探索")
    elif matched_term:
        parts.append(f"与你近期关注的「{matched_term}」相关")
    elif match >= 0.6:
        parts.append("与你长期关注的方向一致")
    else:
        parts.append("与你近期的阅读偏好相关")

    if keywords:
        parts.append("关键词：" + "、".join(keywords[:3]))
    if source_name:
        parts.append(f"来源：{source_name}")
    return "；".join(parts)


def decide_layout(*, summary: str, has_image: bool) -> str:
    """短内容无图时用紧凑卡片，两屏合一条；其余整屏一张。"""

    if not has_image and len(summary) <= COMPACT_SUMMARY_LIMIT:
        return "compact"
    return "full"


def plan_pages(items: list[tuple[str, str]]) -> list[list[str]]:
    """把 (article_id, layout) 列表分屏：连续两条 compact 合并为一屏。"""

    pages: list[list[str]] = []
    pending_compact: str | None = None

    for article_id, layout in items:
        if layout == "compact":
            if pending_compact is None:
                pending_compact = article_id
                continue
            pages.append([pending_compact, article_id])
            pending_compact = None
            continue

        if pending_compact is not None:
            pages.append([pending_compact])
            pending_compact = None
        pages.append([article_id])

    if pending_compact is not None:
        pages.append([pending_compact])
    return pages
