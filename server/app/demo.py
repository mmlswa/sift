"""离线演示数据：不调用模型，把库里已采集的文章生成一批本地排版结果。

用途：没有模型 Key，或只想先看界面时，跑一遍就有内容可滑。
正文、标题、配图、链接全部来自真实采集结果，权重与关键词在本地算，
不涉及任何模型输出。

    python -m app.collect --limit 2   # 先采一批真实文章（需要网络）
    python -m app.demo                # 再生成演示信息流（不需要模型）

    python -m app.demo --reset        # 清掉这批文章的旧结果重新生成
    python -m app.demo --count 20     # 生成 20 条
"""

from __future__ import annotations

import argparse

from sqlalchemy import delete, select

from .db import SessionLocal, engine, ensure_schema
from .models import Article, DigestItem, Source, UserProfile, utcnow
from .seeds import sync_seed_sources
from .services import compose

# 主题 → 展示用关键词。模型接上后这段由模型给，这里只是离线演示的替身。
TOPIC_KEYWORDS = {
    "artificial_intelligence": ["AI", "大模型"],
    "technology": ["科技"],
    "science": ["科学"],
    "business": ["商业"],
    "general": ["综合"],
}

# 演示画像：让推荐理由看起来「有偏好」，不是随机拼的。
DEMO_INTERESTS = {"ai": 0.62, "大模型": 0.58, "科技": 0.5, "科学": 0.42}


def _keywords_for(topics: list[str]) -> list[str]:
    words: list[str] = []
    for topic in topics:
        for word in TOPIC_KEYWORDS.get(topic, []):
            if word not in words:
                words.append(word)
    return words[:3]


def _weight_for(index: int, total: int, *, has_image: bool = True) -> float:
    """越新的越靠前：0.92 起步，按位置线性递减。

    垫底的两条无图短内容压到最低，保证它们相邻、合成一屏。
    """
    span = max(total - 1, 1)
    if not has_image:
        return 0.30 if index == total - 2 else 0.28
    return round(0.92 - 0.42 * index / span, 3)


def seed_demo(*, count: int = 14, reset: bool = False) -> tuple[int, int]:
    """返回 (新生成的条数, 库里信息流总数)。重复执行不会产生重复条目。"""

    ensure_schema()
    db = SessionLocal()
    try:
        sync_seed_sources(db)

        rows = (
            db.execute(
                select(Article)
                .order_by(Article.published_at.desc().nullslast(), Article.fetched_at.desc())
                .limit(count * 3)
            )
            .scalars()
            .all()
        )
        # 有配图的排前面：整屏卡片更好看；末尾留两条无图短内容，
        # 让「一屏两条」的紧凑版面也有东西可展示。
        def _fresh(a: Article) -> float:
            return a.published_at.timestamp() if a.published_at else 0.0

        with_image = sorted([a for a in rows if a.image_url], key=_fresh, reverse=True)
        without_image = sorted([a for a in rows if not a.image_url], key=_fresh, reverse=True)
        tail = without_image[:2]
        articles = with_image[: max(count - len(tail), 0)] + tail
        if not articles:
            return 0, 0

        source_names = {s.source_id: s.name for s in db.execute(select(Source)).scalars().all()}

        if reset:
            db.execute(delete(DigestItem))
            db.flush()

        profile = db.get(UserProfile, "local")
        if profile is None:
            profile = UserProfile(profile_id="local")
            db.add(profile)
        profile.interests = dict(DEMO_INTERESTS)
        profile.reading_preferences = {
            "content_depth": "medium_deep",
            "style": "analytical",
            "length": "short",
            "preference": "insightful",
        }
        profile.avoid = []

        # 同一批共用一个时间戳：顺序完全由本地分数决定，不靠时间抢位。
        generated_at = utcnow()
        created = 0
        for index, article in enumerate(articles):
            exists = db.execute(
                select(DigestItem.id).where(DigestItem.article_id == article.article_id).limit(1)
            ).first()
            if exists is not None and not reset:
                continue

            keywords = _keywords_for(article.topics or [])
            matched_word, match = max(
                ((word, DEMO_INTERESTS.get(word.lower(), 0.0)) for word in keywords),
                key=lambda pair: pair[1],
                default=("", 0.0),
            )
            has_image = bool(article.image_url)
            weight = _weight_for(index, len(articles), has_image=has_image)
            # 无图垫底条目不给画像加成，否则会被抬到中间把两条拆开
            score = round(0.7 * weight + (0.3 * match if has_image else 0.0), 4)

            # 无图条目收紧摘要，正好落进紧凑版（一屏两条）的规则里
            summary = compose.build_summary(
                article.content_excerpt, limit=150 if article.image_url else 100
            )
            if not article.image_url and len(summary) > compose.COMPACT_SUMMARY_LIMIT:
                summary = summary[: compose.COMPACT_SUMMARY_LIMIT - 5].rstrip() + "…"

            db.add(
                DigestItem(
                    article_id=article.article_id,
                    personalized_title=article.title,
                    summary=summary,
                    recommendation_reason=compose.build_reason(
                        keywords=keywords,
                        match=match,
                        is_explore=match < 0.3,
                        source_name=source_names.get(article.source_id, article.source_id),
                        matched_term=matched_word if match > 0 else "",
                    ),
                    relevance_score=score,
                    reliability_level=article.reliability_level,
                    evidence_links=[article.canonical_url],
                    keywords=keywords,
                    layout=compose.decide_layout(
                        summary=summary, has_image=bool(article.image_url)
                    ),
                    generated_at=generated_at,
                )
            )
            created += 1

        db.commit()
        total = len(db.execute(select(DigestItem.id)).scalars().all())
        return created, total
    finally:
        db.close()


def main() -> None:
    parser = argparse.ArgumentParser(description="用已采集文章生成演示信息流，不调用模型")
    parser.add_argument("--count", type=int, default=14, help="生成多少条（默认 14）")
    parser.add_argument("--reset", action="store_true", help="先清掉这批文章的旧结果")
    args = parser.parse_args()

    created, total = seed_demo(count=args.count, reset=args.reset)
    if total == 0:
        print("库里还没有文章，先跑：python -m app.collect --limit 2")
        return
    print(f"演示数据就绪：本次新增 {created} 条，库里共 {total} 条信息流")


if __name__ == "__main__":
    main()
