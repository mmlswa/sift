"""去重：URL 归一化 + 正文指纹 + 标题相似度。

同一来源转载、同一事件多源报道都靠这三层挡住（产品文档 8.1）。
"""

from __future__ import annotations

import hashlib
import re
from difflib import SequenceMatcher
from urllib.parse import parse_qsl, urlencode, urlparse, urlunparse

TRACKING_PARAMS = {
    "utm_source",
    "utm_medium",
    "utm_campaign",
    "utm_term",
    "utm_content",
    "utm_id",
    "fbclid",
    "gclid",
    "spm",
    "ref",
    "ref_src",
    "share_token",
    "from",
}


def normalize_url(url: str) -> str:
    """去掉协议差异、www、追踪参数、锚点与尾斜杠。"""

    if not url:
        return ""
    parsed = urlparse(url.strip())
    netloc = parsed.netloc.lower()
    if netloc.startswith("www."):
        netloc = netloc[4:]
    path = re.sub(r"/+$", "", parsed.path) or "/"
    query = [
        (k, v)
        for k, v in parse_qsl(parsed.query, keep_blank_values=False)
        if k.lower() not in TRACKING_PARAMS
    ]
    query.sort()
    return urlunparse((parsed.scheme or "https", netloc, path, "", urlencode(query), ""))


def content_fingerprint(text: str) -> str:
    """取正文前 2000 字的哈希，抗轻微排版差异。"""

    normalized = re.sub(r"\s+", " ", (text or "").lower()).strip()
    return hashlib.sha256(normalized[:2000].encode("utf-8")).hexdigest()


def title_similarity(left: str, right: str) -> float:
    return SequenceMatcher(None, (left or "").lower(), (right or "").lower()).ratio()


def is_similar_title(title: str, others: list[str], threshold: float = 0.9) -> bool:
    return any(title_similarity(title, other) >= threshold for other in others)
