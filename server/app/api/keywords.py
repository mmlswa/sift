from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from ..db import get_db
from ..services import keywords as kwlib
from ..services import recommend

router = APIRouter(prefix="/api/keywords", tags=["keywords"])


@router.get("/stats")
def stats() -> dict:
    return kwlib.library().stats()


@router.get("/search")
def search(q: str = Query(default="", max_length=32), limit: int = 20) -> dict:
    library = kwlib.library()
    limit = max(1, min(limit, 50))
    if not q.strip():
        entries = kwlib.top_terms(None, limit)
    else:
        entries = library.suggest(q.strip(), limit)
        if not entries:
            entries = list(library.extract(q, limit=limit))
    return {
        "items": [
            {
                "term": getattr(item, "term", ""),
                "category": getattr(item, "category", ""),
                "weight": round(float(getattr(item, "weight", 0.0)), 3),
            }
            for item in entries
        ]
    }


@router.get("/profile")
def profile_keywords(limit: int = 40, db: Session = Depends(get_db)) -> dict:
    """画像里权重最高的关键词，用于设置页展示与调试。"""

    profile = recommend.get_or_create_profile(db)
    vector = recommend.profile_vector(profile)
    return {
        "keywords": [{"term": term, "weight": round(value, 3)} for term, value in vector.top(limit)],
        "categories": [
            {"category": term, "weight": round(value, 3)} for term, value in vector.top_categories(8)
        ],
        "avoid": vector.avoid_terms()[:20],
    }
