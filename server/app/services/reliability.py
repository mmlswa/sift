"""信息可靠性评估。

不允许模型自由判断真假，只能基于来源与证据打分（产品文档第 7 节）。
"""

from __future__ import annotations

from dataclasses import dataclass, field

SOURCE_BASELINE = {
    "high": 0.60,
    "medium": 0.42,
    "pending": 0.25,
}

# 分档门槛：高可信必须靠原始证据或交叉验证顶上去，
# 不能仅凭“知名媒体”三个字自动获得。
LEVEL_HIGH = 0.75
LEVEL_MEDIUM = 0.45


@dataclass(slots=True)
class Reliability:
    level: str
    score: float
    evidence: dict = field(default_factory=dict)

    def as_dict(self) -> dict:
        return {"level": self.level, "score": round(self.score, 2), **self.evidence}


def assess(
    *,
    source_trust_level: str,
    has_original_evidence: bool,
    corroborating_urls: list[str] | None = None,
    has_published_at: bool = True,
    source_publishes_corrections: bool = False,
) -> Reliability:
    """按维度累加证据分，得到高可信 / 中等可信 / 待核验。"""

    corroborating_urls = corroborating_urls or []
    score = SOURCE_BASELINE.get(source_trust_level, 0.25)
    basis: list[str] = [f"来源基线：{source_trust_level}"]

    if has_original_evidence:
        score += 0.15
        basis.append("存在原始文件、官方公告或当事方材料")

    if len(corroborating_urls) >= 2:
        score += 0.2
        basis.append(f"{len(corroborating_urls)} 个独立来源交叉验证")
    elif len(corroborating_urls) == 1:
        score += 0.1
        basis.append("1 个独立来源佐证，交叉验证仍不足")

    if has_published_at:
        score += 0.05
        basis.append("发布时间明确")
    else:
        score -= 0.1
        basis.append("缺少明确发布时间")

    if source_publishes_corrections:
        score += 0.05
        basis.append("来源公开纠错机制")

    score = max(0.0, min(1.0, score))
    if score >= LEVEL_HIGH:
        level = "high"
    elif score >= LEVEL_MEDIUM:
        level = "medium"
    else:
        level = "pending"

    unconfirmed = []
    if not has_original_evidence:
        unconfirmed.append("未取得原始证据，仅有转述")
    if len(corroborating_urls) < 2:
        unconfirmed.append("独立来源少于 2 个")
    if not has_published_at:
        unconfirmed.append("发布时间待确认")

    return Reliability(
        level=level,
        score=score,
        evidence={
            "basis": basis,
            "corroborating": corroborating_urls,
            "unconfirmed": unconfirmed,
        },
    )
