"""推荐流水线。

本地先算，模型只做最后一层判断：
1. 规则过滤（负反馈、停用来源、已读、重复链接）
2. 本地词库抽关键词 → 画像匹配分（不花钱、可解释）
3. 模型给每条候选一个「值不值得看」的权重，并校准关键词
4. 融合排序 + 多样性 + 探索位（rank.py）
5. 摘要、排版在本地生成（compose.py）
"""

from __future__ import annotations

import json
from dataclasses import dataclass
from datetime import timedelta

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..config import get_settings
from ..models import Article, DigestItem, Feedback, Source, UserProfile, utcnow
from . import compose, dedup, keywords as kwlib, llm, prompt, rank
from .profile import ProfileVector, freshness, source_quality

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


def profile_vector(profile: UserProfile) -> ProfileVector:
    return ProfileVector.from_json(profile.interests or {})


def profile_payload(profile: UserProfile) -> dict:
    return {
        "interests": profile.interests or {},
        "reading_preferences": profile.reading_preferences or {},
        "avoid": profile.avoid or [],
    }


def _blocked_article_ids(db: Session) -> set[str]:
    rows = db.execute(select(Feedback.article_id).where(Feedback.action.in_(NEGATIVE_ACTIONS))).scalars()
    return set(rows)


def _hits_for(article: Article) -> list[kwlib.Hit]:
    return kwlib.extract(article.content_excerpt or "", title=article.title, limit=8)


def select_candidates(db: Session, profile: UserProfile, limit: int | None = None) -> list[Article]:
    """规则层：屏蔽负反馈、关闭的来源与 avoid 主题，再按画像分档。"""

    limit = limit or settings.candidate_limit
    blocked_ids = _blocked_article_ids(db)
    vector = profile_vector(profile)

    disabled_sources = set(
        db.execute(select(Source.source_id).where(Source.enabled.is_(False))).scalars()
    )
    avoid_topics = {t.lower() for t in (profile.avoid or [])}
    avoid_terms = set(vector.avoid_terms())

    stmt = select(Article)
    if disabled_sources:
        stmt = stmt.where(Article.source_id.notin_(disabled_sources))
    stmt = stmt.order_by(Article.published_at.desc().nullslast(), Article.fetched_at.desc()).limit(limit * 6)
    rows = db.execute(stmt).scalars().all()

    seen_urls: set[str] = set()
    seen_hashes: set[str] = set()
    scored: list[tuple[float, Article]] = []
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
        hits = _hits_for(article)
        terms = {h.term.lower() for h in hits}
        if avoid_terms & terms:
            continue
        seen_urls.add(article.canonical_url)
        if article.content_hash:
            seen_hashes.add(article.content_hash)
        match, _ = vector.match(hits)
        scored.append((match, article))

    scored.sort(key=lambda pair: -pair[0])
    matched = [a for m, a in scored if m >= 0.3]
    explore = [a for m, a in scored if m < 0.3]
    explore_n = max(1, int(limit * settings.explore_ratio)) if scored else 0

    picked = matched[: limit - explore_n] + explore[:explore_n]
    if len(picked) < limit:
        chosen = {a.article_id for a in picked}
        picked += [a for m, a in scored if a.article_id not in chosen][: limit - len(picked)]
    return picked


def candidate_payload(articles: list[Article], sources: dict[str, Source]) -> list[dict]:
    now = utcnow()
    payload = []
    for article in articles:
        source = sources.get(article.source_id)
        hits = _hits_for(article)
        age_hours = None
        if article.published_at:
            published = article.published_at
            if published.tzinfo is None:
                published = published.replace(tzinfo=now.tzinfo)
            age_hours = round(max(0.0, (now - published).total_seconds() / 3600), 1)
        payload.append(
            {
                "article_id": article.article_id,
                "title": article.title,
                "source": source.name if source else article.source_id,
                "age_hours": age_hours,
                "topics": article.topics or [],
                "keywords": [hit.term for hit in hits[:5]],
                "url": article.canonical_url,
                "image_url": article.image_url,
                "excerpt": (article.content_excerpt or "")[:300],
                "reliability_level": article.reliability_level,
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


def _merge_keywords(model_words: list[str], hits: list[kwlib.Hit]) -> tuple[list[str], str]:
    """模型词和本地词库词合并：词库命中的为准，模型补的留作长尾。

    返回 (关键词, 主类目)。
    """

    merged: list[str] = []
    seen: set[str] = set()

    def add(word: str) -> None:
        key = word.strip().lower()
        if not key or key in seen or len(merged) >= MAX_KEYWORDS:
            return
        seen.add(key)
        merged.append(word.strip())

    for hit in hits:
        add(hit.term)
    for word in model_words:
        add(word)
    category = hits[0].category if hits else "general"
    return merged, category


async def generate_digests(db: Session, model: llm.ModelConfig, limit: int | None = None) -> list[DigestItem]:
    """生成一批个性化内容：本地算匹配与排序，模型只补权重。"""

    limit = limit or settings.digest_batch_size
    profile = get_or_create_profile(db)
    articles = select_candidates(db, profile, limit * 3)
    if not articles:
        return []

    sources = {s.source_id: s for s in db.execute(select(Source)).scalars().all()}
    vector = profile_vector(profile)
    payload = candidate_payload(articles, sources)
    messages = prompt.build_messages(profile_payload(profile), payload, limit)

    result = await llm.chat_ex(model, messages, temperature=0.15, json_mode=True)
    by_id = {a.article_id: a for a in articles}
    items = parse_model_output(result.text, by_id)

    hits_by_id = {article.article_id: _hits_for(article) for article in articles}
    candidates: list[rank.Candidate] = []
    for item in items:
        article = by_id[item.article_id]
        hits = hits_by_id[article.article_id]
        match, _ = vector.match(hits)
        keywords, category = _merge_keywords(item.keywords, hits)
        candidates.append(
            rank.Candidate(
                article_id=article.article_id,
                title=item.title,
                source_id=article.source_id,
                category=category,
                relevance=item.weight,
                match=match,
                fresh=freshness(article.published_at),
                quality=source_quality(article.reliability_level),
                keywords=keywords,
                topics=[str(t) for t in (article.topics or [])],
            )
        )

    ordered = rank.rank(candidates, limit=limit, explore_ratio=settings.explore_ratio)
    model_items = {item.article_id: item for item in items}

    created: list[DigestItem] = []
    for entry in ordered:
        item = model_items[entry.article_id]
        article = by_id[entry.article_id]
        source = sources.get(article.source_id)

        summary = compose.build_summary(article.content_excerpt)
        reason = compose.build_reason(
            keywords=entry.keywords,
            match=entry.match,
            is_explore=entry.match < 0.3,
            source_name=source.name if source else "",
            matched_term=entry.keywords[0] if entry.keywords else "",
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
            keywords=entry.keywords,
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
    """缓存优先：先给已有内容，不在滑动时等模型。"""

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
