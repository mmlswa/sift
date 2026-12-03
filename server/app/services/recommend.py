"""推荐流水线：规则过滤 → 画像分档 → 大模型排序与摘要 → 落库。

规则权重、用户反馈、大模型三部分职责分离（产品文档 6.2）。
"""

from __future__ import annotations

import json
from datetime import timedelta

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..config import get_settings
from ..models import Article, DigestItem, Feedback, Source, UserProfile, utcnow
from . import llm, prompt

settings = get_settings()

NEGATIVE_ACTIONS = {"dislike"}


def get_or_create_profile(db: Session) -> UserProfile:
    profile = db.get(UserProfile, "local")
    if profile is None:
        profile = UserProfile(
            profile_id="local",
            interests={},
            reading_preferences={
                "content_depth": "medium_deep",
                "style": "analytical",
                "length": "short",
                "preference": "insightful",
            },
            avoid=[],
        )
        db.add(profile)
        db.commit()
        db.refresh(profile)
    return profile


def profile_payload(profile: UserProfile) -> dict:
    return {
        "interests": profile.interests or {},
        "reading_preferences": profile.reading_preferences or {},
        "avoid": profile.avoid or [],
    }


def _blocked_article_ids(db: Session) -> set[str]:
    rows = db.execute(select(Feedback.article_id).where(Feedback.action.in_(NEGATIVE_ACTIONS))).scalars()
    return set(rows)


def select_candidates(db: Session, profile: UserProfile, limit: int | None = None) -> list[Article]:
    """规则层：屏蔽负反馈、关闭的来源与 avoid 主题，再按兴趣分档。"""

    limit = limit or settings.candidate_limit
    blocked_ids = _blocked_article_ids(db)

    disabled_sources = set(
        db.execute(select(Source.source_id).where(Source.enabled.is_(False))).scalars()
    )
    avoid_topics = {t.lower() for t in (profile.avoid or [])}
    interests = profile.interests or {}

    stmt = select(Article)
    if disabled_sources:
        stmt = stmt.where(Article.source_id.notin_(disabled_sources))
    stmt = stmt.order_by(Article.published_at.desc().nullslast(), Article.fetched_at.desc()).limit(limit * 4)
    rows = db.execute(stmt).scalars().all()

    seen_urls: set[str] = set()
    seen_hashes: set[str] = set()
    candidates: list[Article] = []
    for article in rows:
        if article.article_id in blocked_ids:
            continue
        topics = {t.lower() for t in (article.topics or [])}
        if avoid_topics & topics:
            continue
        if article.canonical_url in seen_urls:
            continue
        if article.content_hash and article.content_hash in seen_hashes:
            continue
        seen_urls.add(article.canonical_url)
        if article.content_hash:
            seen_hashes.add(article.content_hash)
        candidates.append(article)

    def interest_score(article: Article) -> float:
        topics = [t.lower() for t in (article.topics or [])]
        if not topics:
            return 0.35
        return max(float(interests.get(t, 0.0)) for t in topics)

    candidates.sort(key=interest_score, reverse=True)

    explore_n = max(1, int(limit * settings.explore_ratio)) if candidates else 0
    matched = [a for a in candidates if interest_score(a) >= 0.5]
    explore = [a for a in candidates if interest_score(a) < 0.5]

    picked = matched[: limit - explore_n]
    picked += explore[:explore_n]
    if len(picked) < limit:
        picked_ids = {a.article_id for a in picked}
        rest = [a for a in candidates if a.article_id not in picked_ids]
        picked += rest[: limit - len(picked)]
    return picked


def candidate_payload(articles: list[Article], sources: dict[str, Source]) -> list[dict]:
    payload = []
    for article in articles:
        source = sources.get(article.source_id)
        payload.append(
            {
                "article_id": article.article_id,
                "title": article.title,
                "source": source.name if source else article.source_id,
                "published_at": article.published_at.isoformat() if article.published_at else None,
                "topics": article.topics or [],
                "reliability_level": article.reliability_level,
                "url": article.canonical_url,
                "excerpt": (article.content_excerpt or "")[:600],
            }
        )
    return payload


def parse_model_output(raw: str, valid_ids: set[str]) -> list[dict]:
    """模型输出必须通过结构化校验，越界内容直接丢弃而不是猜。"""

    text = raw.strip()
    if text.startswith("```"):
        text = text.strip("`")
        text = text[text.find("{") :] if "{" in text else text
    try:
        data = json.loads(text)
    except json.JSONDecodeError as exc:
        raise llm.LLMError("模型返回不是合法 JSON，请重试或更换模型") from exc

    items = data.get("items") if isinstance(data, dict) else None
    if not isinstance(items, list):
        raise llm.LLMError("模型返回缺少 items 数组")

    cleaned = []
    for item in items:
        if not isinstance(item, dict):
            continue
        article_id = item.get("article_id")
        if article_id not in valid_ids:
            # 模型编造或串号，丢弃
            continue
        summary = (item.get("summary") or "").strip()
        title = (item.get("personalized_title") or "").strip()
        if not summary or not title:
            continue
        try:
            score = float(item.get("relevance_score") or 0.0)
        except (TypeError, ValueError):
            score = 0.0
        cleaned.append(
            {
                "article_id": article_id,
                "personalized_title": title,
                "summary": summary,
                "recommendation_reason": (item.get("recommendation_reason") or "").strip(),
                "relevance_score": max(0.0, min(1.0, score)),
            }
        )
    if not cleaned:
        raise llm.LLMError("模型没有产出可用内容，请稍后重试")
    return cleaned


async def generate_digests(db: Session, model: llm.ModelConfig, limit: int | None = None) -> list[DigestItem]:
    """生成一批个性化内容并写入 digest_items。"""

    limit = limit or settings.digest_batch_size
    profile = get_or_create_profile(db)
    articles = select_candidates(db, profile, limit * 3)
    if not articles:
        return []

    sources = {s.source_id: s for s in db.execute(select(Source)).scalars().all()}
    payload = candidate_payload(articles, sources)
    messages = prompt.build_messages(profile_payload(profile), payload, limit)

    raw = await llm.chat(model, messages, temperature=0.3, json_mode=True)
    valid_ids = {a.article_id for a in articles}
    items = parse_model_output(raw, valid_ids)[:limit]

    by_id = {a.article_id: a for a in articles}
    created: list[DigestItem] = []
    for item in items:
        article = by_id[item["article_id"]]
        digest = DigestItem(
            article_id=article.article_id,
            personalized_title=item["personalized_title"],
            summary=item["summary"],
            recommendation_reason=item["recommendation_reason"],
            relevance_score=item["relevance_score"],
            reliability_level=article.reliability_level,
            evidence_links=[article.canonical_url]
            + list((article.evidence_summary or {}).get("corroborating", [])),
            generated_at=utcnow(),
        )
        db.add(digest)
        created.append(digest)

    db.commit()
    for digest in created:
        db.refresh(digest)
    return created


def cached_digests(db: Session, limit: int) -> list[DigestItem]:
    """缓存优先：先给已有内容，不在滑动时等模型。"""

    since = utcnow() - timedelta(hours=settings.regenerate_cooldown_hours)
    rows = (
        db.execute(
            select(DigestItem)
            .where(DigestItem.generated_at >= since)
            .order_by(DigestItem.generated_at.desc(), DigestItem.relevance_score.desc())
            .limit(limit)
        )
        .scalars()
        .all()
    )
    return list(rows)
