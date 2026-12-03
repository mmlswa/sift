from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..db import get_db
from ..models import Source
from ..schemas import SourceIn, SourceOut

router = APIRouter(prefix="/api/sources", tags=["sources"])


@router.get("", response_model=list[SourceOut])
def list_sources(enabled_only: bool = False, db: Session = Depends(get_db)) -> list[SourceOut]:
    stmt = select(Source).order_by(Source.name)
    if enabled_only:
        stmt = stmt.where(Source.enabled.is_(True))
    return [SourceOut.model_validate(s) for s in db.execute(stmt).scalars().all()]


@router.post("", response_model=SourceOut)
def upsert_source(payload: SourceIn, db: Session = Depends(get_db)) -> SourceOut:
    source = db.get(Source, payload.source_id)
    if source is None:
        source = Source(source_id=payload.source_id)
        db.add(source)
    for field, value in payload.model_dump().items():
        setattr(source, field, value)
    db.commit()
    db.refresh(source)
    return SourceOut.model_validate(source)


@router.patch("/{source_id}/enabled", response_model=SourceOut)
def toggle_source(source_id: str, enabled: bool, db: Session = Depends(get_db)) -> SourceOut:
    source = db.get(Source, source_id)
    if source is None:
        raise HTTPException(status_code=404, detail={"code": "source_not_found", "message": "来源不存在"})
    source.enabled = enabled
    db.commit()
    db.refresh(source)
    return SourceOut.model_validate(source)
