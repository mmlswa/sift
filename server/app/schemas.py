from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

ReliabilityLevel = Literal["high", "medium", "pending"]


class SourceIn(BaseModel):
    source_id: str
    name: str
    domain: str = ""
    source_url: str = ""
    feed_url: str = ""
    source_type: str = "rss"
    trust_level: ReliabilityLevel = "medium"
    trust_explanation: str = ""
    enabled: bool = True


class SourceOut(SourceIn):
    model_config = ConfigDict(from_attributes=True)
    created_at: datetime | None = None


class ArticleOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    article_id: str
    source_id: str
    title: str
    canonical_url: str
    image_url: str = ""
    content_excerpt: str = ""
    published_at: datetime | None = None
    topics: list[str] = Field(default_factory=list)
    reliability_level: ReliabilityLevel = "pending"
    evidence_summary: dict = Field(default_factory=dict)


class FeedbackIn(BaseModel):
    article_id: str
    action: Literal["like", "dislike", "open", "save", "read_later", "skip_fast"]
    reason: str = ""
    dwell_ms: int = 0


class ProfileIn(BaseModel):
    interests: dict[str, float] = Field(default_factory=dict)
    reading_preferences: dict = Field(default_factory=dict)
    avoid: list[str] = Field(default_factory=list)


class ProfileOut(ProfileIn):
    updated_at: datetime | None = None


class DigestOut(BaseModel):
    """客户端渲染一条信息流卡片所需的全部字段。"""

    article_id: str
    personalized_title: str
    summary: str
    recommendation_reason: str
    relevance_score: float
    reliability_level: ReliabilityLevel
    evidence_links: list[str] = Field(default_factory=list)
    keywords: list[str] = Field(default_factory=list)
    # full=整屏一条，compact=可两屏合一的短内容
    layout: Literal["full", "compact"] = "full"
    generated_at: datetime

    # 平铺的文章信息，避免客户端二次请求
    title: str
    category: str = ""
    image_url: str = ""
    source_name: str = ""
    canonical_url: str = ""
    published_at: datetime | None = None


class FeedResponse(BaseModel):
    items: list[DigestOut]
    # 本地排版结果：每一屏放哪些 article_id
    pages: list[list[str]] = Field(default_factory=list)
    cached: bool = True
    generated_at: datetime | None = None


class ModelTestIn(BaseModel):
    base_url: str
    api_key: str
    model: str


class ModelTestOut(BaseModel):
    ok: bool
    latency_ms: int | None = None
    message: str = ""
