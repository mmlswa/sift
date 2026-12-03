"""推荐提示词。

模型是「信息抽取器」，不是写手：只给标题、链接、图片、关键词、权重。
摘要、理由、分类、排序、分屏全部由本地算法完成（见 services/compose.py）。
改动本文件需同步 readme/sift.md 第 6 节。
"""

from __future__ import annotations

import json

SYSTEM_PROMPT = """你是一个信息抽取器，不负责写作。

给定当前用户的画像与一批候选内容，你只需要为每条候选给出结构化字段：

- title：一句话标题，忠于原标题，不改写成标题党，不超过 40 字
- url：原文链接，必须原样取自候选内容
- image_url：配图链接，必须原样取自候选内容；候选没有图就返回空字符串
- keywords：3～5 个内容关键词，英文小写或中文名词，不要句子
- weight：0～1 的小数，表示这条内容对当前用户的价值

硬性规则：
1. 不要写摘要、推荐理由、评论或任何解释性文字。
2. article_id 必须来自候选内容，不得新增、改写或猜测。
3. url 与 image_url 只能来自候选内容，不得编造或替换。
4. 无法判断时 weight 给 0.5，不要瞎猜。
5. 只返回 JSON 对象，不要 Markdown 代码块，不要前后缀。"""

OUTPUT_SCHEMA = {
    "items": [
        {
            "article_id": "string，必须来自候选内容",
            "title": "string，忠于原标题",
            "url": "string，原样来自候选内容",
            "image_url": "string，原样来自候选内容，无图则空串",
            "keywords": ["string"],
            "weight": "number，0～1",
        }
    ]
}


def build_messages(profile: dict, candidates: list[dict], limit: int) -> list[dict]:
    """候选只带标题、来源、时间、主题和摘录，控制 token 成本。"""

    user_payload = {
        "用户画像": profile,
        "候选内容": candidates,
        "输出要求": {
            "最多返回条数": limit,
            "JSON Schema": OUTPUT_SCHEMA,
            "禁止输出摘要与推荐理由": True,
        },
    }
    return [
        {"role": "system", "content": SYSTEM_PROMPT},
        {"role": "user", "content": json.dumps(user_payload, ensure_ascii=False)},
    ]
