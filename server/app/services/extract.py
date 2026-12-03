"""正文提取：Trafilatura 优先，失败时退化为去标签文本。"""

from __future__ import annotations

import re
from html import unescape

import trafilatura

_OG_IMAGE = re.compile(
    r'<meta[^>]+(?:property|name)=["\'](?:og:image|twitter:image)["\'][^>]+content=["\']([^"\']+)',
    re.IGNORECASE,
)
_TAG = re.compile(r"<[^>]+>")


def strip_html(fragment: str) -> str:
    text = _TAG.sub(" ", fragment or "")
    return re.sub(r"\s+", " ", unescape(text)).strip()


def image_from_html(html: str) -> str | None:
    match = _OG_IMAGE.search(html or "")
    return unescape(match.group(1)) if match else None


def extract_article(html: str, url: str) -> tuple[str, str | None]:
    """返回 (正文, 配图)。正文为空说明页面拿不到可读内容。"""

    if not html:
        return "", None

    text = ""
    try:
        text = (
            trafilatura.extract(
                html,
                url=url,
                include_comments=False,
                include_tables=False,
                favor_precision=True,
            )
            or ""
        )
    except Exception:
        # Trafilatura 在畸形页面上会抛异常，退化为简单清洗
        text = ""

    if not text:
        text = strip_html(html)[:4000]

    return text.strip(), image_from_html(html)
