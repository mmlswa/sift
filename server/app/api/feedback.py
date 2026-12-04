from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import Article, DigestItem, Feedback
from ..schemas import FeedbackIn, ProfileOut
from ..services import keywords as kwlib
from ..services import recommend

router = APIRouter(prefix="/api/feedback", tags=["feedback"])


def _to_out(profile) -> ProfileOut:
    return ProfileOut(
        interests=profile.interests or {},
        reading_preferences=profile.reading_preferences or {},
        avoid=profile.avoid or [],
        updated_at=profile.updated_at,
    )


@router.post("", response_model=ProfileOut)
def create_feedback(payload: FeedbackIn, db: Session = Depends(get_db)) -> ProfileOut:
    """记录行为，并把信号写进关键词画像（带时间衰减）。

    画像词表就是本地关键词库的词面，和排序、提示词用同一套词，
    避免「模型抽的词」和「画像记的词」对不上。
    """

    article = db.get(Article, payload.article_id)
    if article is None:
        raise HTTPException(status_code=404, detail={"code": "article_not_found", "message": "文章不存在"})

    db.add(
        Feedback(
            article_id=payload.article_id,
            action=payload.action,
            reason=payload.reason,
            dwell_ms=payload.dwell_ms,
        )
    )

    profile = recommend.get_or_create_profile(db)
    vector = recommend.profile_vector(profile)

    hits = kwlib.extract(article.content_excerpt or "", title=article.title, limit=8)
    if not hits:
        # 正文太短时，退回用该条信息流的关键词，保证点一次也有反馈
        latest = db.execute(
            select(DigestItem)
            .where(DigestItem.article_id == article.article_id)
            .order_by(DigestItem.generated_at.desc())
            .limit(1)
        ).scalar_one_or_none()
        for word in (latest.keywords if latest else [])[:6]:
            entry = kwlib.library().lookup(str(word))
            if entry is not None:
                hits.append(
                    kwlib.Hit(
                        term=entry.term,
                        category=entry.category,
                        weight=entry.weight,
                        count=1,
                        in_title=False,
                        score=entry.weight,
                    )
                )

    vector.apply(hits, payload.action)

    avoid = list(profile.avoid or [])
    if payload.action == "dislike" and payload.reason and payload.reason not in avoid:
        avoid.append(payload.reason)

    profile.interests = vector.to_json()
    profile.avoid = avoid
    db.commit()
    db.refresh(profile)
    return _to_out(profile)
