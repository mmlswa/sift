"""主动发现：按画像词去搜索、抓取新内容，而不是只等订阅源更新。

三条路，按可用性降级：
1. 关键词搜索 RSS（Google News / Bing News / 百度新闻）——能不能用取决于网络；
2. 全量拉取已订阅源，再按画像关键词过滤——最稳，代价是流量；
3. 只用本地已有内容做重排——离线兜底。

搜索词由模型生成（一次很便宜的调用），失败就用画像里的强兴趣词兜底。

命令行：cd server && python -m app.services.discover
"""

from __future__ import annotations

import asyncio
import calendar
import hashlib
import json
import re
from dataclasses import dataclass, field
from datetime import datetime, timezone
from urllib.parse import quote

import feedparser
import httpx
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..models import Article, Source
from . import dedup, extract, keywords as kwlib, llm, prompt
from .reliability import assess

USER_AGENT = "Mozilla/5.0 (compatible; SiftBot/0.2; +https://github.com/mmlswa/sift)"

SEARCH_TEMPLATES = (
    ("google_news", "https://news.google.com/rss/search?q={q}&hl=zh-CN&gl=CN&ceid=CN:zh-Hans"),
    ("bing_news", "https://cn.bing.com/news/search?q={q}&format=RSS&setlang=zh-cn"),
    ("baidu_news", "https://news.baidu.com/ns?word={q}&tn=newsrss&sr=0&cl=2&rn=20&ct=0"),
)

# 冷启动时用的兜底搜索词：不针对个人，只保证有东西可看
COLD_QUERIES = [
    "人工智能 大模型",
    "半导体 芯片",
    "新能源汽车",
    "固态电池",
    "机器人 具身智能",
    "消费电子 新品",
]


def classify_topics(text: str, limit: int = 2) -> list[str]:
    from .collect import classify_topics as _classify

    return _classify(text, limit)


@dataclass(slots=True)
class DiscoverStats:
    queries: list[str] = field(default_factory=list)
    search_hits: int = 0
    search_created: int = 0
    feed_created: int = 0
    duplicates: int = 0
    note: str = ""


def _article_id(url: str) -> str:
    return hashlib.sha1(url.encode("utf-8")).hexdigest()[:16]


def _entry_time(entry) -> datetime | None:
    parsed = entry.get("published_parsed") or entry.get("updated_parsed")
    if not parsed:
        return None
    try:
        return datetime.fromtimestamp(calendar.timegm(parsed), tz=timezone.utc)
    except (ValueError, OverflowError):
        return None


def _entry_image(entry) -> str:
    for media in entry.get("media_content") or []:
        url = media.get("url") if isinstance(media, dict) else None
        if url:
            return url
    for link in entry.get("links") or []:
        if str(link.get("type", "")).startswith("image/"):
            return link.get("href", "")
    match = re.search(r'<img[^>]+src="([^"]+)"', entry.get("summary") or "")
    return match.group(1) if match else ""


def overview() -> dict:
    return {
        "search_endpoints": [name for name, _ in SEARCH_TEMPLATES],
        "cold_queries": len(COLD_QUERIES),
        "keyword_count": len(kwlib.library()),
    }


async def plan_queries(profile: dict, model: llm.ModelConfig | None, count: int = 8) -> list[str]:
    """生成搜索词。模型不可用时用画像词拼。"""

    if model is not None:
        try:
            result = await llm.chat_ex(
                model,
                prompt.build_discover_messages(profile, [], count),
                temperature=0.2,
                json_mode=True,
            )
            data = json.loads(result.text)
            queries = [str(q).strip() for q in data.get("queries", []) if str(q).strip()]
            if queries:
                return queries[:count]
        except (llm.LLMError, ValueError, AttributeError):
            pass

    library = kwlib.library()
    raw = profile.get("interests") or {}
    terms: list[str] = []
    if isinstance(raw.get("kw"), dict):
        terms = [k for k, v in sorted(raw["kw"].items(), key=lambda kv: -kv[1]) if v > 0.08][:count]
    pairs = []
    for term in terms:
        entry = library.lookup(term)
        if entry is None:
            continue
        peers = [e.term for e in kwlib.top_terms(entry.category, 6) if e.term != entry.term][:2]
        pairs.append(" ".join([entry.term] + peers))
    return (pairs or COLD_QUERIES)[:count]


async def _fetch_feed(client: httpx.AsyncClient, url: str) -> list:
    try:
        resp = await client.get(url, headers={"User-Agent": USER_AGENT}, follow_redirects=True)
    except httpx.HTTPError:
        return []
    if resp.status_code != 200:
        return []
    parsed = feedparser.parse(resp.content)
    return list(parsed.entries or [])


def _ingest(db: Session, source: Source, entry) -> bool | None:
    """轻量入库：只用 RSS 自带字段，不逐条抓原页（搜索场景下太贵）。"""

    link = entry.get("link") or entry.get("id") or ""
    title = (entry.get("title") or "").strip()
    if not link or not title:
        return None
    canonical = dedup.normalize_url(link)
    if not canonical:
        return None
    if db.execute(select(Article.article_id).where(Article.canonical_url == canonical)).first():
        return False

    text = extract.strip_html(entry.get("summary") or entry.get("description") or "")
    if len(text) < 40:
        text = title
    fingerprint = dedup.content_fingerprint(text)
    if db.execute(select(Article.article_id).where(Article.content_hash == fingerprint)).first():
        return False

    published = _entry_time(entry)
    reliability = assess(
        source_trust_level="medium",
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
            image_url=_entry_image(entry),
            published_at=published,
            topics=classify_topics(f"{title} {text[:800]}"),
            reliability_level=reliability.level,
            evidence_summary={**reliability.evidence, "score": round(reliability.score, 2)},
            content_hash=fingerprint,
        )
    )
    return True


def _ensure_source(db: Session, source_id: str, name: str, domain: str, feed_url: str) -> Source:
    source = db.get(Source, source_id)
    if source is None:
        source = Source(
            source_id=source_id,
            name=name,
            domain=domain,
            source_url=f"https://{domain}",
            feed_url=feed_url,
            source_type="search",
            trust_level="medium",
            trust_explanation="搜索结果聚合，需按原文核对",
        )
        db.add(source)
        db.commit()
        db.refresh(source)
    return source


async def discover(
    db: Session,
    model: llm.ModelConfig | None = None,
    *,
    profile: dict | None = None,
    budget: int = 60,
) -> DiscoverStats:
    """按画像词搜索 + 兜底拉取，返回本轮入库情况。"""

    stats = DiscoverStats()
    stats.queries = await plan_queries(profile or {}, model)
    timeout = httpx.Timeout(20.0)

    async with httpx.AsyncClient(timeout=timeout) as client:
        for name, template in SEARCH_TEMPLATES:
            for query in stats.queries:
                url = template.format(q=quote(query))
                entries = await _fetch_feed(client, url)
                stats.search_hits += len(entries)
                if not entries:
                    continue
                source = _ensure_source(
                    db, f"search_{name}", f"{name} 搜索", name.replace("_", "."), template
                )
                for entry in entries[:12]:
                    if stats.search_created >= budget:
                        break
                    created = _ingest(db, source, entry)
                    if created is True:
                        stats.search_created += 1
                    elif created is False:
                        stats.duplicates += 1
                db.commit()
            if stats.search_created:
                break  # 有一个搜索入口能用就不必都试

    if not stats.search_created:
        stats.note = "搜索入口不可达，改为拉取已订阅源"
        from . import collect  # 延迟导入，避免循环

        sources = db.execute(select(Source).where(Source.enabled.is_(True))).scalars().all()
        rss_sources = [s for s in sources if s.feed_url and s.source_type == "rss"]
        for source in rss_sources[:12]:
            try:
                result = await collect.collect_source(db, source, max_entries=6)
            except Exception as exc:  # 单个源失败不影响整体
                result = None
                stats.note += f"；{source.source_id} 失败：{type(exc).__name__}"
            if result is not None:
                stats.feed_created += result.created
                stats.duplicates += result.duplicate

    return stats


async def main() -> None:  # pragma: no cover - 手工运行入口
    from ..db import SessionLocal, ensure_schema
    from . import recommend

    ensure_schema()
    db = SessionLocal()
    try:
        config = llm.default_model_config()
        profile = recommend.profile_payload(recommend.get_or_create_profile(db))
        stats = await discover(db, config, profile=profile)
        print(json.dumps(stats.__dict__, ensure_ascii=False, indent=2))
    finally:
        db.close()


if __name__ == "__main__":  # pragma: no cover
    asyncio.run(main())
