from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import Article, Feedback
from ..schemas import FeedbackIn, ProfileOut
from ..services import recommend

router = APIRouter(prefix="/api/feedback", tags=["feedback"])

# 行为信号权重：强信号改得多，弱信号只做微调（产品文档 5.2）
ACTION_WEIGHTS = {
    "like": 0.10,
    "dislike": -0.25,
    "open": 0.06,
    "save": 0.12,
    "read_later": 0.08,
    "skip_fast": -0.04,
}


def _clamp(value: float) -> float:
    return max(0.0, min(0.99, value))


@router.post("", response_model=ProfileOut)
def create_feedback(payload: FeedbackIn, db: Session = Depends(get_db)) -> ProfileOut:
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
    interests = dict(profile.interests or {})
    delta = ACTION_WEIGHTS.get(payload.action, 0.0)

    for topic in article.topics or []:
        key = str(topic).lower()
        interests[key] = _clamp(float(interests.get(key, 0.0)) + delta)

    # 明确不喜欢时顺带记录原因，供后续规则屏蔽
    avoid = list(profile.avoid or [])
    if payload.action == "dislike" and payload.reason and payload.reason not in avoid:
        avoid.append(payload.reason)

    profile.interests = interests
    profile.avoid = avoid
    db.commit()
    db.refresh(profile)

    return ProfileOut(
        interests=profile.interests or {},
        reading_preferences=profile.reading_preferences or {},
        avoid=profile.avoid or [],
        updated_at=profile.updated_at,
    )
