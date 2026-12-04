from datetime import datetime, timedelta, timezone

from app.services import keywords as kw
from app.services.profile import ProfileVector

NOW = datetime(2026, 12, 4, tzinfo=timezone.utc)


def _hits(text, title=""):
    return kw.extract(text, title=title, limit=6)


def test_like_raises_match():
    vector = ProfileVector()
    hits = _hits("固态电池量产提速，宁德时代公布新产线", "固态电池量产")
    before, _ = vector.match(hits)
    vector.apply(hits, "like", now=NOW)
    after, terms = vector.match(hits)
    assert before == 0
    assert after > 0.2
    assert "固态电池" in terms


def test_dislike_pushes_down():
    vector = ProfileVector()
    hits = _hits("国足世预赛名单公布", "国足名单")
    vector.apply(hits, "like", now=NOW)
    vector.apply(hits, "dislike", now=NOW)
    score, _ = vector.match(hits)
    assert score < 0.1


def test_decay_shrinks_old_interest():
    vector = ProfileVector()
    hits = _hits("量子计算取得突破", "量子计算")
    vector.apply(hits, "save", now=NOW)
    high = dict(vector.keywords)
    vector.decay(NOW + timedelta(days=60))
    assert all(abs(vector.keywords.get(k, 0)) < abs(v) for k, v in high.items())


def test_keyword_cap():
    vector = ProfileVector()
    for i in range(600):
        hits = kw.library().extract(f"芯片 产业 第{i}号 测试", limit=3)
        vector.apply(hits, "open", now=NOW)
    assert len(vector.keywords) <= 400
