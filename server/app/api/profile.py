from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from ..db import get_db
from ..schemas import ProfileIn, ProfileOut
from ..services import recommend

router = APIRouter(prefix="/api/profile", tags=["profile"])


def _to_out(profile) -> ProfileOut:
    return ProfileOut(
        interests=profile.interests or {},
        reading_preferences=profile.reading_preferences or {},
        avoid=profile.avoid or [],
        updated_at=profile.updated_at,
    )


@router.get("", response_model=ProfileOut)
def read_profile(db: Session = Depends(get_db)) -> ProfileOut:
    return _to_out(recommend.get_or_create_profile(db))


@router.put("", response_model=ProfileOut)
def update_profile(payload: ProfileIn, db: Session = Depends(get_db)) -> ProfileOut:
    profile = recommend.get_or_create_profile(db)
    profile.interests = payload.interests
    profile.reading_preferences = payload.reading_preferences
    profile.avoid = payload.avoid
    db.commit()
    db.refresh(profile)
    return _to_out(profile)
