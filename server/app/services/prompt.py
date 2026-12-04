"""推荐提示词。

模型在这里只做两件事：给每条候选定权重、标关键词。
标题、摘要、分类、排序、分屏都在本地算（services/compose.py、rank.py）。

省钱的做法：
- 系统提示词固定不变，放最前面，命中 prompt 缓存；
- 候选只带压缩字段，关键词候选由本地词库先抽好，模型做选择而不是从零生成；
- 明确限制输出条数与字段，不做自由发挥。
"""

from __future__ import annotations

import json

from . import keywords as kwlib

SYSTEM_PROMPT = """你是 Sift 的信息流编辑，只做筛选和标注，不写正文。

对每条候选内容给出：
- article_id：原样取自候选
- title：保留原标题事实，可去掉站点后缀，不超过 40 字，不改写成标题党
- keywords：2～5 个关键词。优先从候选自带的 kw 里挑，其次是本地词库里的原词；
  不要造新词、不要短语、不要句子。中文用原词，英文小写。
- weight：0～1，这条内容对这个用户此刻的价值

weight 校准：
0.85 以上＝直接影响他的工作、钱或正在做的决定
0.6～0.8＝他长期关注的方向上有新事实
0.4～0.55＝同领域但没有新信息
0.2 以下＝泛泛而谈、旧闻、软文、与他无关

硬性规则：
1. 不写摘要、推荐理由、评论、解释。
2. article_id 必须在候选里，不得新增或改写。
3. 不要因为标题里有热词就给高分，看有没有具体主体、动作和结果。
4. 只输出 JSON 对象：{"items":[...]}，不要代码块。"""

OUTPUT_SCHEMA = {
    "items": [
        {
            "article_id": "string",
            "title": "string",
            "keywords": ["string"],
            "weight": "number 0-1",
        }
    ]
}

DISCOVER_PROMPT = """你是新闻采集编辑。根据用户画像，给出值得去检索的查询词。

要求：
- 每个查询词是 2～6 个词的具体组合，能直接粘进新闻搜索框，例如「固态电池 量产」「DeepSeek 融资」；
- 不要写「最新消息」「新闻」这类空词，不要整句；
- 覆盖画像里的强兴趣，也补 1～2 个相邻但用户还没看过的方向；
- 不要重复、不要同义改写。

只输出 JSON：{"queries":["...","..."]}"""


def _profile_block(profile: dict) -> dict:
    """画像压缩：只给强兴趣和回避项，长尾不送进提示词。"""

    raw = profile.get("interests") or {}
    if isinstance(raw.get("kw"), dict):
        items = sorted(raw["kw"].items(), key=lambda kv: -abs(kv[1]))[:24]
        keywords = [k for k, v in items if v > 0.05]
        categories = [
            k
            for k, v in sorted((raw.get("cat") or {}).items(), key=lambda kv: -kv[1])[:6]
            if v > 0.05
        ]
    else:
        keywords = [k for k, v in sorted(raw.items(), key=lambda kv: -float(kv[1] or 0))[:24]]
        categories = []

    return {
        "强兴趣关键词": keywords,
        "关注领域": categories,
        "回避": list(profile.get("avoid") or [])[:6],
        "阅读偏好": profile.get("reading_preferences") or {},
    }


def _candidate_block(candidates: list[dict], key_limit: int) -> list[dict]:
    out = []
    for item in candidates:
        entry = {
            "article_id": item["article_id"],
            "title": item["title"],
            "source": item.get("source") or "",
            "age_h": item.get("age_hours"),
            "topic": item.get("topics") or [],
            "kw": (item.get("keywords") or [])[:5],
            "excerpt": (item.get("excerpt") or "")[:260],
        }
        out.append({k: v for k, v in entry.items() if v not in (None, "", [])})
        if len(out) >= key_limit:
            break
    return out


def build_messages(profile: dict, candidates: list[dict], limit: int) -> list[dict]:
    """系统提示词固定在前，动态内容在后，方便命中缓存。"""

    payload = {
        "画像": _profile_block(profile),
        "候选": _candidate_block(candidates, limit * 3),
        "要求": {"最多条目": limit, "schema": OUTPUT_SCHEMA},
    }
    return [
        {"role": "system", "content": SYSTEM_PROMPT},
        {"role": "user", "content": json.dumps(payload, ensure_ascii=False, separators=(",", ":"))},
    ]


def build_discover_messages(profile: dict, sources: list[str], count: int = 10) -> list[dict]:
    payload = {
        "画像": _profile_block(profile),
        "现有来源": sources[:12],
        "需要查询词数": count,
    }
    return [
        {"role": "system", "content": DISCOVER_PROMPT},
        {"role": "user", "content": json.dumps(payload, ensure_ascii=False, separators=(",", ":"))},
    ]


def library_slice(category: str | None = None, limit: int = 60) -> list[str]:
    """给模型看的词库切片，避免它自己造词。"""

    return [entry.term for entry in kwlib.top_terms(category, limit)]
