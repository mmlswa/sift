"""端到端冒烟：关键词库 → 画像 → 提示词 → 真实模型调用 → 解析 → 排序。

跑法：cd server && .venv/bin/python scripts/smoke_deepseek.py
不会写库，只打印结果与 token 消耗。
"""

from __future__ import annotations

import asyncio
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.models import Article  # noqa: E402
from app.services import discover, keywords as kw, llm, prompt, rank, recommend  # noqa: E402
from app.services.profile import ProfileVector, freshness, source_quality  # noqa: E402

SAMPLES = [
    ("固态电池量产提前，宁德时代称 2027 年装车", "宁德时代宣布固态电池中试线提前投产，能量密度 500Wh/kg，2027 年小批量装车。"),
    ("DeepSeek 发布新一代推理模型，API 价格再降一半", "官方称新模型在数学与代码基准上接近闭源一线，输入价格降至每百万 token 一元。"),
    ("存储芯片现货价连续三周上涨", "渠道数据显示 DRAM 现货价环比上涨 12%，原厂减产与 AI 服务器需求叠加。"),
    ("国足公布世预赛集训名单，三名新人入选", "主教练表示将调整中场配置，球队下周在昆明集结。"),
    ("某地开展秋季校园招聘，提供岗位两千个", "招聘会覆盖制造、教育、医疗等行业，面向应届毕业生。"),
]


def fake_article(index: int, title: str, excerpt: str) -> Article:
    return Article(
        article_id=f"demo{index}",
        source_id="demo",
        title=title,
        canonical_url=f"https://example.com/{index}",
        content_excerpt=excerpt,
        published_at=datetime.now(timezone.utc) - timedelta(hours=6 * index),
        topics=["technology"],
        reliability_level="medium",
    )


async def main() -> None:
    lib = kw.library()
    print("词库:", lib.stats()["count"], "条 /", len(lib.stats()["categories"]), "类")

    vector = ProfileVector()
    seed = kw.extract(SAMPLES[0][1], title=SAMPLES[0][0])
    vector.apply(seed, "like")
    vector.apply(seed, "save")
    profile = {
        "interests": vector.to_json(),
        "reading_preferences": {"content_depth": "medium_deep", "length": "short"},
        "avoid": [],
    }

    config = llm.default_model_config()
    if config is None:
        print("未配置默认模型 Key，跳过真实调用")
        return

    queries = await discover.plan_queries(profile, config, count=6)
    print("搜索词:", queries)

    articles = [fake_article(i, t, e) for i, (t, e) in enumerate(SAMPLES)]
    payload = recommend.candidate_payload(articles, {})
    messages = prompt.build_messages(profile, payload, limit=5)

    first = await llm.chat_ex(config, messages, temperature=0.15, json_mode=True)
    items = recommend.parse_model_output(first.text, {a.article_id: a for a in articles})
    print("模型条目:", [(i.article_id, round(i.weight, 2), i.keywords) for i in items])
    print(
        "tokens:",
        first.prompt_tokens,
        "+",
        first.completion_tokens,
        "=",
        first.prompt_tokens + first.completion_tokens,
    )

    # 成本估算：deepseek-chat 输入 2 元/百万（缓存未命中），输出 8 元/百万
    cost = first.prompt_tokens / 1e6 * 2 + first.completion_tokens / 1e6 * 8
    print(f"单次约 {cost * 100:.3f} 分钱")

    second = await llm.chat_ex(config, messages, temperature=0.15, json_mode=True)
    print("重复请求走本地缓存:", second.served_from_local_cache)

    hits = {a.article_id: kw.extract(a.content_excerpt, title=a.title) for a in articles}
    candidates = []
    for item in items:
        article = next(a for a in articles if a.article_id == item.article_id)
        match, terms = vector.match(hits[article.article_id])
        candidates.append(
            rank.Candidate(
                article_id=article.article_id,
                source_id="demo",
                category=hits[article.article_id][0].category if hits[article.article_id] else "general",
                relevance=item.weight,
                match=match,
                fresh=freshness(article.published_at),
                quality=source_quality(article.reliability_level),
                keywords=item.keywords,
            )
        )
        print(f"  {article.article_id} match={match:.2f} terms={terms}")

    print("最终顺序:")
    for c in rank.rank(candidates, limit=5, explore_ratio=0.2):
        print(f"  {c.article_id} score={c.score:.3f} explore={c.explore}")


if __name__ == "__main__":
    asyncio.run(main())
