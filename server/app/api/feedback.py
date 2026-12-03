from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import Article, DigestItem, Feedback
from ..schemas import FeedbackIn, ProfileOut
from ..services import recommend

router = APIRouter(prefix="/api/feedback", tags=["feedback"])

# 行为信号权重：强信号改得多，弱信号只做微调（产品文档 5.2）
# like 两次即可让该关键词脱离“探索区”（阈值 0.3），避免冷启动后长期没有个性化。
ACTION_WEIGHTS = {
    "like": 0.20,
    "dislike": -0.40,
    "open": 0.10,
    "save": 0.25,
    "read_later": 0.15,
    "skip_fast": -0.08,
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

    # 画像词表 = 文章主题 + 该条信息流的关键词，
    # 保证模型抽出来的关键词和本地画像用的是同一套词。
    # 关键词拿全额权重，主题只拿一半：一次点赞不该把整个大领域都拉高。
    keywords = set()
    latest_digest = db.execute(
        select(DigestItem)
        .where(DigestItem.article_id == article.article_id)
        .order_by(DigestItem.generated_at.desc())
        .limit(1)
    ).scalar_one_or_none()
    if latest_digest is not None:
        keywords = {str(k).lower() for k in (latest_digest.keywords or [])}

    for key in keywords:
        interests[key] = _clamp(float(interests.get(key, 0.0)) + delta)

    for topic in {str(t).lower() for t in (article.topics or [])}:
        interests[topic] = _clamp(float(interests.get(topic, 0.0)) + delta * 0.5)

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
