from app.services.rank import Candidate, rank


def _c(name, **kwargs):
    return Candidate(article_id=name, source_id=kwargs.pop("source_id", "s1"), **kwargs)


def test_rank_orders_by_blend():
    items = [
        _c("a", relevance=0.9, match=0.8, fresh=1.0),
        _c("b", relevance=0.9, match=0.1, fresh=1.0, source_id="s2"),
        _c("c", relevance=0.2, match=0.0, fresh=0.2, source_id="s3"),
    ]
    ranked = rank(items, limit=3, explore_ratio=0)
    assert ranked[0].article_id == "a"
    assert ranked[-1].article_id == "c"


def test_source_diversity_penalty():
    items = [
        _c("a1", relevance=0.9, source_id="same", category="ai"),
        _c("a2", relevance=0.88, source_id="same", category="ai"),
        _c("a3", relevance=0.7, source_id="other", category="ev"),
    ]
    ranked = rank(items, limit=3, explore_ratio=0)
    assert [c.article_id for c in ranked][:2] == ["a1", "a3"]


def test_explore_slot_keeps_one_low_match():
    items = [
        _c("a", relevance=0.9, match=0.9, fresh=0.5),
        _c("b", relevance=0.8, match=0.8, fresh=0.5),
        _c("c", relevance=0.7, match=0.7, fresh=0.5),
        _c("d", relevance=0.4, match=0.0, fresh=0.9),
    ]
    ranked = rank(items, limit=4, explore_ratio=0.25)
    assert any(c.explore for c in ranked)
    assert ranked[-1].article_id == "d"
