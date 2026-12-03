"""推荐提示词。与产品文档 6.1 保持一致，改动需同步 readme/sift.md。"""

from __future__ import annotations

import json

SYSTEM_PROMPT = """你是一名严谨的个人信息编辑。

你的任务不是推荐热门内容，而是为当前用户筛选真正值得阅读的信息。

请从候选内容中选择最值得用户阅读的内容，并遵循以下要求：

1. 优先考虑用户的长期兴趣。
2. 兼顾用户尚未接触的新领域。
3. 排除低质量、重复和标题党内容。
4. 优先选择有实际价值、启发性和信息增量的内容。
5. 尊重用户明确表达的不喜欢偏好。
6. 不要为了迎合用户而牺牲信息多样性。
7. 摘要必须忠于原文，不得编造事实。
8. 区分事实、观点和推测。
9. 保留原始来源、文章 ID 和原文链接。
10. 不得自行编造可靠性证据。"""

OUTPUT_SCHEMA = {
    "items": [
        {
            "article_id": "string，必须来自候选内容",
            "personalized_title": "string，不使用标题党表达",
            "summary": "string，100～200 字，忠于原文",
            "recommendation_reason": "string，为什么值得读",
            "relevance_score": "number，0～1",
        }
    ]
}


def build_messages(profile: dict, candidates: list[dict], limit: int) -> list[dict]:
    """构造 messages。候选内容只放摘录，避免提示词过长。"""

    user_payload = {
        "用户画像": profile,
        "候选内容": candidates,
        "输出要求": {
            "最多输出条数": limit,
            "JSON Schema": OUTPUT_SCHEMA,
            "只返回 JSON 对象，不要任何解释性文字": True,
        },
    }
    return [
        {"role": "system", "content": SYSTEM_PROMPT},
        {"role": "user", "content": json.dumps(user_payload, ensure_ascii=False)},
    ]
