from app.services import keywords as kw


def test_library_is_big_enough():
    lib = kw.library()
    assert len(lib) >= 5000
    assert "chip" in lib.stats()["categories"]


def test_longest_match_wins():
    hits = kw.extract("存储芯片价格继续下跌，芯片厂商集体减产", title="存储芯片降价")
    terms = [h.term for h in hits]
    assert "存储芯片" in terms
    assert "芯片" not in terms  # 被更长的词吃掉


def test_title_hits_score_higher():
    with_title = kw.extract("公司发布了新车型", title="比亚迪海豹改款", limit=3)
    without = kw.extract("公司发布了新车型", limit=3)
    assert with_title and any(h.in_title for h in with_title)
    assert not without


def test_english_word_boundary():
    assert kw.extract("said the company", limit=5) == []


def test_normalize_fullwidth():
    assert kw.normalize("ＡＩ　芯片") == "ai 芯片"
