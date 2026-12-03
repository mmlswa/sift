"""推荐流水线：规则过滤 → 画像分档 → 模型抽取结构化字段 → 本地排序与组装。

模型只输出 title / url / image_url / keywords / weight，
摘要、推荐理由、分类、权重排序与分屏全部在本地完成（services/compose.py）。
"""

from __future__ import annotations

import json
from dataclasses import dataclass
from datetime import timedelta

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..config import get_settings
from ..models import Article, DigestItem, Feedback, Source, UserProfile, utcnow
from . import compose, dedup, llm, prompt

settings = get_settings()

NEGATIVE_ACTIONS = {"dislike"}
MAX_KEYWORDS = 5


@dataclass(slots=True)
class ModelItem:
    article_id: str
    title: str
    url: str
    image_url: str
    keywords: list[str]
    weight: float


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
                "image_url": article.image_url,
                "excerpt": (article.content_excerpt or "")[:400],
            }
        )
    return payload


def _normalize_keywords(raw) -> list[str]:
    if not isinstance(raw, list):
        return []
    keywords: list[str] = []
    for item in raw:
        word = str(item).strip()
        if not word or len(word) > 24:
            continue
        word = word.lower() if word.isascii() else word
        if word not in keywords:
            keywords.append(word)
        if len(keywords) >= MAX_KEYWORDS:
            break
    return keywords


def parse_model_output(raw: str, candidates: dict[str, Article]) -> list[ModelItem]:
    """校验模型输出：编造的 id 丢弃，链接一律回填候选原文，不采信模型给的 URL。"""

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

    parsed: list[ModelItem] = []
    seen: set[str] = set()
    for item in items:
        if not isinstance(item, dict):
            continue
        article_id = str(item.get("article_id") or "")
        article = candidates.get(article_id)
        if article is None or article_id in seen:
            continue

        title = (item.get("title") or "").strip() or article.title
        if len(title) > 120:
            title = title[:120].rstrip()

        # 链接与图片只信库里的，模型给的只用于比对
        url = article.canonical_url
        model_url = (item.get("url") or "").strip()
        if model_url and dedup.normalize_url(model_url) != article.canonical_url:
            url = article.canonical_url

        model_image = (item.get("image_url") or "").strip()
        image_url = article.image_url or (model_image if model_image.startswith("http") else "")

        try:
            weight = float(item.get("weight", 0.5))
        except (TypeError, ValueError):
            weight = 0.5
        weight = max(0.0, min(1.0, weight))

        parsed.append(
            ModelItem(
                article_id=article_id,
                title=title,
                url=url,
                image_url=image_url,
                keywords=_normalize_keywords(item.get("keywords")),
                weight=weight,
            )
        )
        seen.add(article_id)

    if not parsed:
        raise llm.LLMError("模型没有产出可用内容，请稍后重试")
    return parsed


def _profile_match(item: ModelItem, article: Article, interests: dict) -> tuple[float, str]:
    """画像匹配同时看模型关键词和文章主题，返回 (匹配度, 命中的词)。"""

    keys = [k.lower() for k in item.keywords]
    keys += [t.lower() for t in (article.topics or [])]
    if not keys:
        return 0.0, ""
    best_key = max(keys, key=lambda k: float(interests.get(k, 0.0)))
    return float(interests.get(best_key, 0.0)), best_key


async def generate_digests(db: Session, model: llm.ModelConfig, limit: int | None = None) -> list[DigestItem]:
    """生成一批个性化内容：模型只做抽取，排版与排序在本地。"""

    limit = limit or settings.digest_batch_size
    profile = get_or_create_profile(db)
    articles = select_candidates(db, profile, limit * 3)
    if not articles:
        return []

    sources = {s.source_id: s for s in db.execute(select(Source)).scalars().all()}
    payload = candidate_payload(articles, sources)
    messages = prompt.build_messages(profile_payload(profile), payload, limit)

    raw = await llm.chat(model, messages, temperature=0.2, json_mode=True)
    by_id = {a.article_id: a for a in articles}
    items = parse_model_output(raw, by_id)

    interests = profile.interests or {}
    scored: list[compose.ScoredItem] = []
    matched_terms: dict[str, str] = {}
    for item in items:
        match, matched_term = _profile_match(item, by_id[item.article_id], interests)
        matched_terms[item.article_id] = matched_term
        scored.append(
            compose.ScoredItem(
                article_id=item.article_id,
                weight=item.weight,
                match=match,
                score=round(0.7 * item.weight + 0.3 * match, 4),
            )
        )
    ranked = compose.rank_items(scored, limit=limit, explore_ratio=settings.explore_ratio)

    model_items = {item.article_id: item for item in items}
    created: list[DigestItem] = []
    for entry in ranked:
        item = model_items[entry.article_id]
        article = by_id[entry.article_id]
        source = sources.get(article.source_id)

        summary = compose.build_summary(article.content_excerpt)
        category = compose.pick_category(item.keywords, article.topics or [])
        is_explore = entry.match < 0.3
        reason = compose.build_reason(
            keywords=item.keywords,
            match=entry.match,
            is_explore=is_explore,
            source_name=source.name if source else "",
            matched_term=matched_terms.get(article.article_id, ""),
        )
        layout = compose.decide_layout(summary=summary, has_image=bool(item.image_url))

        if item.image_url and not article.image_url:
            article.image_url = item.image_url

        digest = DigestItem(
            article_id=article.article_id,
            personalized_title=item.title,
            summary=summary,
            recommendation_reason=reason,
            relevance_score=entry.score,
            reliability_level=article.reliability_level,
            evidence_links=[article.canonical_url]
            + list((article.evidence_summary or {}).get("corroborating", [])),
            keywords=item.keywords,
            layout=layout,
            generated_at=utcnow(),
        )
        db.add(digest)
        created.append(digest)

    db.commit()
    for digest in created:
        db.refresh(digest)
    return created


def cached_digests(db: Session, limit: int) -> list[DigestItem]:
    """缓存优先：先给已有内容，不在滑动时等模型。

    同一篇文章可能被多次生成，这里按 article_id 只保留最新一条。
    """

    since = utcnow() - timedelta(hours=settings.regenerate_cooldown_hours)
    rows = (
        db.execute(
            select(DigestItem)
            .where(DigestItem.generated_at >= since)
            .order_by(DigestItem.generated_at.desc(), DigestItem.relevance_score.desc())
            .limit(limit * 3)
        )
        .scalars()
        .all()
    )

    seen: set[str] = set()
    picked: list[DigestItem] = []
    for row in rows:
        if row.article_id in seen:
            continue
        seen.add(row.article_id)
        picked.append(row)
        if len(picked) >= limit:
            break
    return picked
