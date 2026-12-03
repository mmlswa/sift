from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import Article
from ..schemas import ArticleOut

router = APIRouter(prefix="/api/articles", tags=["articles"])


@router.get("", response_model=list[ArticleOut])
def list_articles(
    limit: int = Query(default=20, ge=1, le=100),
    source_id: str | None = None,
    db: Session = Depends(get_db),
) -> list[ArticleOut]:
    """采集结果自检用：看看库里到底抓到了什么。"""

    stmt = select(Article).order_by(Article.fetched_at.desc()).limit(limit)
    if source_id:
        stmt = stmt.where(Article.source_id == source_id)
    rows = db.execute(stmt).scalars().all()
    return [ArticleOut.model_validate(article) for article in rows]


@router.get("/{article_id}", response_model=ArticleOut)
def read_article(article_id: str, db: Session = Depends(get_db)) -> ArticleOut:
    article = db.get(Article, article_id)
    if article is None:
        raise HTTPException(status_code=404, detail={"code": "article_not_found", "message": "文章不存在"})
    return ArticleOut.model_validate(article)
