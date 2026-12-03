from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import Article, DigestItem, Source
from ..schemas import DigestOut, FeedResponse
from ..services import compose, recommend
from ..services.llm import LLMError, ModelConfig
from .deps import model_config

router = APIRouter(prefix="/api/feed", tags=["feed"])


def _to_out(digest: DigestItem, article: Article | None, source: Source | None) -> DigestOut:
    topics = (article.topics if article else []) or []
    return DigestOut(
        article_id=digest.article_id,
        personalized_title=digest.personalized_title,
        summary=digest.summary,
        recommendation_reason=digest.recommendation_reason,
        relevance_score=digest.relevance_score,
        reliability_level=digest.reliability_level,
        evidence_links=digest.evidence_links or [],
        keywords=digest.keywords or [],
        layout=digest.layout or "full",
        generated_at=digest.generated_at,
        title=article.title if article else digest.personalized_title,
        category=compose.pick_category(digest.keywords or [], topics),
        image_url=article.image_url if article else "",
        source_name=source.name if source else "",
        canonical_url=article.canonical_url if article else "",
        published_at=article.published_at if article else None,
    )


def _serialize(db: Session, digests: list[DigestItem], cached: bool) -> FeedResponse:
    article_ids = {d.article_id for d in digests}
    articles = {
        a.article_id: a
        for a in db.execute(select(Article).where(Article.article_id.in_(article_ids))).scalars().all()
    } if article_ids else {}
    source_ids = {a.source_id for a in articles.values()}
    sources = {
        s.source_id: s
        for s in db.execute(select(Source).where(Source.source_id.in_(source_ids))).scalars().all()
    } if source_ids else {}

    items = [
        _to_out(
            d,
            articles.get(d.article_id),
            sources.get(articles[d.article_id].source_id) if d.article_id in articles else None,
        )
        for d in digests
    ]
    pages = compose.plan_pages([(d.article_id, d.layout or "full") for d in digests])
    generated_at = digests[0].generated_at if digests else None
    return FeedResponse(items=items, pages=pages, cached=cached, generated_at=generated_at)


@router.get("", response_model=FeedResponse)
def read_feed(limit: int = Query(default=10, ge=1, le=30), db: Session = Depends(get_db)) -> FeedResponse:
    """缓存优先：直接返回已生成内容，不在滑动时等模型。"""

    return _serialize(db, recommend.cached_digests(db, limit), cached=True)


@router.post("/refresh", response_model=FeedResponse)
async def refresh_feed(
    limit: int = Query(default=10, ge=1, le=30),
    db: Session = Depends(get_db),
    model: ModelConfig = Depends(model_config),
) -> FeedResponse:
    """后台刷新：重新生成一批个性化内容。"""

    try:
        digests = await recommend.generate_digests(db, model, limit)
    except LLMError as exc:
        raise HTTPException(status_code=502, detail={"code": "model_error", "message": str(exc)}) from exc

    if not digests:
        return _serialize(db, recommend.cached_digests(db, limit), cached=True)
    return _serialize(db, digests, cached=False)
