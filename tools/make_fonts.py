#!/usr/bin/env python3
"""从系统里的思源黑体裁出客户端用得到的字形子集。

用法：
    python tools/make_fonts.py app/assets/fonts

输入字符集 = pubspec 引用到的文案 + assets/demo/feed.json 里的正文。
新加界面文案后重跑一次，否则生僻字会变方块。
依赖：fonttools（pip install fonttools）。
许可证：Noto Sans CJK，SIL OFL 1.1，允许商用与再分发。
"""
import glob
import json
import os
import sys

from fontTools import subset
from fontTools.ttLib import TTCollection

WEIGHTS = {400: "Regular", 500: "Medium", 700: "Bold"}
FONT_DIR = "/usr/share/fonts/opentype/noto"

UI_TEXT = (
    "Sift 推荐 探索 设置 字号 标准 大 特大 分类 来源 阅读原文 打开原文 返回 "
    "已收藏 已加入稍后再看 这批就是全部测试内容 内置测试 条 收藏 稍后再看 "
    "不错 不喜欢 重试 加载中 暂无内容 打不开原文链接"
)


def collect_text(app_dir: str) -> str:
    chunks = [UI_TEXT]
    feed = os.path.join(app_dir, "assets/demo/feed.json")
    if os.path.exists(feed):
        chunks.append(open(feed, encoding="utf-8").read())
    for path in glob.glob(os.path.join(app_dir, "lib/**/*.dart"), recursive=True):
        chunks.append(open(path, encoding="utf-8").read())
    return "".join(chunks)


def main() -> None:
    app_dir = sys.argv[1] if len(sys.argv) > 1 else "app"
    out_dir = os.path.join(app_dir, "assets/fonts")
    os.makedirs(out_dir, exist_ok=True)

    chars = {c for c in collect_text(app_dir) if c.isprintable() or c == "\u3000"}
    print(f"charset: {len(chars)}")

    for weight, style in WEIGHTS.items():
        ttc_path = os.path.join(FONT_DIR, f"NotoSansCJK-{style}.ttc")
        collection = TTCollection(ttc_path)
        face = next(
            f for f in collection.fonts
            if "SC" in (f["name"].getDebugName(1) or "") and "Mono" not in (f["name"].getDebugName(1) or "")
        )
        tmp = f"/tmp/noto-{style}.otf"
        face.save(tmp)

        options = subset.Options()
        options.layout_features = ["*"]
        options.name_IDs = ["*"]
        options.notdef_outline = True
        options.recalc_bounds = True
        options.drop_tables += ["DSIG"]

        font = subset.load_font(tmp, options)
        subsetter = subset.Subsetter(options=options)
        subsetter.populate(text="".join(sorted(chars)))
        subsetter.subset(font)

        out = os.path.join(out_dir, f"NotoSansSC-{style}.otf")
        subset.save_font(font, out, options)
        print(style, os.path.getsize(out))


if __name__ == "__main__":
    main()
