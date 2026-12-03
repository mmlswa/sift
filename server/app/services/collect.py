"""RSS 采集：拉取 → 正文提取 → 去重 → 可靠性评估 → 落库。"""

from __future__ import annotations

import asyncio
import calendar
import hashlib
import re
from dataclasses import dataclass
from datetime import datetime, timezone

import feedparser
import httpx
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..models import Article, Source
from . import dedup, extract
from .reliability import assess

USER_AGENT = "SiftBot/0.1 (+https://github.com/mmlswa/sift)"
MAX_ENTRIES_PER_RUN = 25

TOPIC_KEYWORDS: dict[str, list[str]] = {
    "artificial_intelligence": [
        "ai",
        "artificial intelligence",
        "llm",
        "gpt",
        "neural",
        "machine learning",
        "人工智能",
        "大模型",
        "算法",
    ],
    "technology": [
        "chip",
        "semiconductor",
        "software",
        "startup",
        "smartphone",
        "operating system",
        "芯片",
        "半导体",
        "手机",
        "操作系统",
    ],
    "business": ["revenue", "acquisition", "company", "business", "公司", "融资", "财报", "商业"],
    "economics": ["inflation", "interest rate", "economy", "gdp", "tariff", "经济", "通胀", "利率", "关税"],
    "science": ["study", "research", "physics", "biology", "science", "科学", "研究", "论文", "实验"],
    "culture": ["book", "film", "culture", "art", "文化", "电影", "艺术"],
}

_ASCII_WORD = re.compile(r"^[a-z ]+$")


@dataclass
class CollectStats:
    source_id: str
    name: str
    fetched: int = 0
    created: int = 0
    duplicate: int = 0
    failed: int = 0
    error: str = ""

    def summary(self) -> str:
        base = f"{self.name}: 抓到 {self.fetched} 条，新增 {self.created}，重复 {self.duplicate}"
        if self.failed:
            base += f"，失败 {self.failed}"
        if self.error:
            base += f"，错误：{self.error}"
        return base


def _count_keyword(text: str, keyword: str) -> int:
    if _ASCII_WORD.match(keyword):
        return len(re.findall(rf"\b{re.escape(keyword)}\b", text))
    return text.count(keyword)


def classify_topics(text: str, limit: int = 2) -> list[str]:
    """轻量关键词归类。阶段三会换成模型语义分类。"""

    lowered = (text or "").lower()
    scores = {
        topic: sum(_count_keyword(lowered, word) for word in words)
        for topic, words in TOPIC_KEYWORDS.items()
    }
    ranked = [(topic, score) for topic, score in scores.items() if score > 0]
    if not ranked:
        return ["general"]
    ranked.sort(key=lambda item: item[1], reverse=True)
    return [topic for topic, _ in ranked[:limit]]


def _entry_image(entry) -> str:
    media = entry.get("media_content") or []
    if media and isinstance(media, list):
        url = media[0].get("url")
        if url:
            return url
    for link in entry.get("links") or []:
        if str(link.get("type", "")).startswith("image/"):
            return link.get("href", "")
    return ""


def _entry_datetime(entry) -> datetime | None:
    parsed = entry.get("published_parsed") or entry.get("updated_parsed")
    if not parsed:
        return None
    try:
        return datetime.fromtimestamp(calendar.timegm(parsed), tz=timezone.utc)
    except (ValueError, OverflowError):
        return None


def _article_id(canonical_url: str) -> str:
    return hashlib.sha1(canonical_url.encode("utf-8")).hexdigest()[:16]


async def _ingest_entry(
    db: Session,
    source: Source,
    entry,
    client: httpx.AsyncClient,
) -> bool | None:
    """返回 True=新增，False=重复，None=跳过（缺字段或抓不到正文）。"""

    link = entry.get("link") or entry.get("id") or ""
    title = (entry.get("title") or "").strip()
    if not link or not title:
        return None

    canonical = dedup.normalize_url(link)
    if not canonical:
        return None

    exists = db.execute(
        select(Article.article_id).where(Article.canonical_url == canonical)
    ).first()
    if exists:
        return False

    html = ""
    try:
        resp = await client.get(canonical)
        if resp.status_code == 200 and "html" in resp.headers.get("content-type", "").lower():
            html = resp.text
    except httpx.HTTPError:
        html = ""

    image = _entry_image(entry)
    text = ""
    if html:
        text, og_image = await asyncio.to_thread(extract.extract_article, html, canonical)
        image = image or (og_image or "")

    if not text:
        text = extract.strip_html(entry.get("summary") or entry.get("description") or "")
    if not text:
        return None

    fingerprint = dedup.content_fingerprint(text)
    duplicated = db.execute(
        select(Article.article_id).where(Article.content_hash == fingerprint)
    ).first()
    if duplicated:
        return False

    published = _entry_datetime(entry)
    reliability = assess(
        source_trust_level=source.trust_level,
        has_original_evidence=False,
        corroborating_urls=[],
        has_published_at=published is not None,
    )

    db.add(
        Article(
            article_id=_article_id(canonical),
            source_id=source.source_id,
            title=title,
            canonical_url=canonical,
            content_excerpt=text[:1200],
            image_url=image,
            published_at=published,
            topics=classify_topics(f"{title} {text[:2000]}"),
            reliability_level=reliability.level,
            evidence_summary={**reliability.evidence, "score": round(reliability.score, 2)},
            content_hash=fingerprint,
        )
    )
    db.commit()
    return True


async def collect_source(
    db: Session,
    source: Source,
    *,
    limit: int = MAX_ENTRIES_PER_RUN,
    client: httpx.AsyncClient | None = None,
) -> CollectStats:
    stats = CollectStats(source_id=source.source_id, name=source.name)
    owns_client = client is None
    if client is None:
        client = httpx.AsyncClient(
            headers={"User-Agent": USER_AGENT},
            timeout=25,
            follow_redirects=True,
        )

    try:
        resp = await client.get(source.feed_url)
        resp.raise_for_status()
        parsed = await asyncio.to_thread(feedparser.parse, resp.content)
        if getattr(parsed, "bozo", 0) and not parsed.entries:
            stats.error = "订阅源解析失败"
            return stats

        entries = parsed.entries[:limit]
        stats.fetched = len(entries)
        for entry in entries:
            try:
                result = await _ingest_entry(db, source, entry, client)
            except Exception as exc:  # 单条失败不影响整源
                db.rollback()
                stats.failed += 1
                stats.error = f"{type(exc).__name__}: {exc}"
                continue
            if result is True:
                stats.created += 1
            elif result is False:
                stats.duplicate += 1
    except httpx.HTTPError as exc:
        stats.error = f"拉取失败（{type(exc).__name__}）"
    finally:
        if owns_client:
            await client.aclose()

    return stats


async def collect_all(
    db: Session,
    *,
    source_ids: list[str] | None = None,
    limit: int = MAX_ENTRIES_PER_RUN,
) -> list[CollectStats]:
    stmt = select(Source).where(Source.enabled.is_(True))
    if source_ids:
        stmt = stmt.where(Source.source_id.in_(source_ids))
    sources = db.execute(stmt).scalars().all()

    results: list[CollectStats] = []
    async with httpx.AsyncClient(
        headers={"User-Agent": USER_AGENT},
        timeout=25,
        follow_redirects=True,
    ) as client:
        for source in sources:
            results.append(await collect_source(db, source, limit=limit, client=client))
    return results
