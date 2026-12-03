from datetime import datetime, timezone

from sqlalchemy import JSON, Boolean, DateTime, Float, ForeignKey, Integer, String, Text, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from .db import Base


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


class Source(Base):
    """信息来源。来源可信度是静态基线，与文章证据评估分开。"""

    __tablename__ = "sources"

    source_id: Mapped[str] = mapped_column(String(64), primary_key=True)
    name: Mapped[str] = mapped_column(String(200))
    domain: Mapped[str] = mapped_column(String(120), default="")
    source_url: Mapped[str] = mapped_column(String(500), default="")
    feed_url: Mapped[str] = mapped_column(String(500), default="")
    source_type: Mapped[str] = mapped_column(String(32), default="rss")
    # high / medium / pending
    trust_level: Mapped[str] = mapped_column(String(32), default="medium")
    trust_explanation: Mapped[str] = mapped_column(Text, default="")
    enabled: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)

    articles: Mapped[list["Article"]] = relationship(back_populates="source")


class Article(Base):
    __tablename__ = "articles"
    __table_args__ = (UniqueConstraint("canonical_url", name="uq_articles_canonical_url"),)

    article_id: Mapped[str] = mapped_column(String(64), primary_key=True)
    source_id: Mapped[str] = mapped_column(ForeignKey("sources.source_id"), index=True)
    title: Mapped[str] = mapped_column(String(500))
    canonical_url: Mapped[str] = mapped_column(String(1000))
    content_excerpt: Mapped[str] = mapped_column(Text, default="")
    image_url: Mapped[str] = mapped_column(String(1000), default="")
    published_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    fetched_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    topics: Mapped[list] = mapped_column(JSON, default=list)
    related_articles: Mapped[list] = mapped_column(JSON, default=list)
    # high / medium / pending
    reliability_level: Mapped[str] = mapped_column(String(32), default="pending")
    evidence_summary: Mapped[dict] = mapped_column(JSON, default=dict)
    # 去重用的正文指纹
    content_hash: Mapped[str] = mapped_column(String(64), default="", index=True)

    source: Mapped[Source] = relationship(back_populates="articles")
    digests: Mapped[list["DigestItem"]] = relationship(back_populates="article")


class Feedback(Base):
    """用户行为信号。reason 记录负反馈原因，便于后续规则屏蔽。"""

    __tablename__ = "feedback"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    article_id: Mapped[str] = mapped_column(ForeignKey("articles.article_id"), index=True)
    # like / dislike / open / save / read_later / skip_fast
    action: Mapped[str] = mapped_column(String(32))
    reason: Mapped[str] = mapped_column(String(200), default="")
    dwell_ms: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)


class UserProfile(Base):
    """本地单用户画像。第一版不注册账号，profile_id 固定为 local。"""

    __tablename__ = "profiles"

    profile_id: Mapped[str] = mapped_column(String(64), primary_key=True, default="local")
    interests: Mapped[dict] = mapped_column(JSON, default=dict)
    reading_preferences: Mapped[dict] = mapped_column(JSON, default=dict)
    avoid: Mapped[list] = mapped_column(JSON, default=list)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, onupdate=utcnow)


class DigestItem(Base):
    """个性化展示结果：一次生成的单条信息流内容。

    personalized_title / keywords 来自模型抽取，summary / recommendation_reason
    与 layout 由本地算法生成（services/compose.py）。
    """

    __tablename__ = "digest_items"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    article_id: Mapped[str] = mapped_column(ForeignKey("articles.article_id"), index=True)
    personalized_title: Mapped[str] = mapped_column(String(500))
    summary: Mapped[str] = mapped_column(Text)
    recommendation_reason: Mapped[str] = mapped_column(Text, default="")
    relevance_score: Mapped[float] = mapped_column(Float, default=0.0)
    reliability_level: Mapped[str] = mapped_column(String(32), default="pending")
    evidence_links: Mapped[list] = mapped_column(JSON, default=list)
    keywords: Mapped[list] = mapped_column(JSON, default=list)
    # full / compact，由本地排版决定
    layout: Mapped[str] = mapped_column(String(16), default="full")
    generated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, index=True)

    article: Mapped[Article] = relationship(back_populates="digests")
