"""Build the README hero and phone screenshots from real app captures.

Usage:
    python tools/build_readme_assets.py

The source captures live in ../dist; the generated files live in docs/.
Only Pillow is required.
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps


ROOT = Path(__file__).resolve().parents[1]
DIST = ROOT.parent / "dist"
DOCS = ROOT / "docs"
SHOTS = DOCS / "screenshots"

W, H = 1600, 760
INK = "#181818"
MUTED = "#6F6A61"
PAPER_TOP = (251, 248, 241)
PAPER_BOTTOM = (238, 233, 223)
ACCENT = "#5F6F57"

FONT_SERIF = "C:/Windows/Fonts/georgiab.ttf"
FONT_CN = "C:/Windows/Fonts/NotoSansSC-VF.ttf"
FONT_CN_MED = FONT_CN
FONT_CN_REG = FONT_CN


def font(path: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(path, size)


def crop_phone(path: Path) -> Image.Image:
    im = Image.open(path).convert("RGB")
    w, h = im.size
    # Drop the Android status bar and the system navigation bar.
    top = 96 if h >= 2000 else 0
    bottom = 76 if h >= 2000 else 0
    return im.crop((0, top, w, h - bottom))


def rounded(im: Image.Image, radius: int) -> Image.Image:
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, im.width - 1, im.height - 1), radius=radius, fill=255
    )
    out = im.convert("RGBA")
    out.putalpha(mask)
    return out


def phone(path: Path, height: int, angle: float = 0.0) -> Image.Image:
    im = crop_phone(path)
    width = round(im.width * height / im.height)
    im = im.resize((width, height), Image.Resampling.LANCZOS)
    im = ImageOps.expand(im, border=4, fill=(24, 24, 24))
    im = rounded(im, 26)
    if angle:
        im = im.rotate(angle, expand=True, resample=Image.Resampling.BICUBIC)
    return im


def shadowed(layer: Image.Image, blur: int = 28, opacity: int = 55) -> Image.Image:
    alpha = layer.getchannel("A").point(lambda a: a * opacity // 255)
    shadow = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    shadow.putalpha(alpha)
    return shadow.filter(ImageFilter.GaussianBlur(blur))


def paste_with_shadow(canvas: Image.Image, im: Image.Image, xy: tuple[int, int]) -> None:
    sh = shadowed(im)
    canvas.alpha_composite(sh, (xy[0] + 12, xy[1] + 22))
    canvas.alpha_composite(im, xy)


def make_hero() -> None:
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(canvas)
    for y in range(H):
        t = y / (H - 1)
        color = tuple(round(a + (b - a) * t) for a, b in zip(PAPER_TOP, PAPER_BOTTOM))
        draw.line((0, y, W, y), fill=color)

    # A quiet circle and rule keep the left side from feeling like a slide.
    draw.ellipse((-260, 510, 280, 1050), fill=(228, 223, 210, 120))
    draw.line((100, 636, 430, 636), fill=(24, 24, 24, 55), width=1)

    draw.text((102, 92), "ANDROID  ·  FLUTTER  ·  LOCAL-FIRST", font=font(FONT_CN_MED, 16), fill=MUTED)
    draw.text((92, 145), "Sift", font=font(FONT_SERIF, 156), fill=INK)
    draw.text((100, 360), "把 RSS 重新排成", font=font(FONT_CN_MED, 43), fill="#242424")
    draw.text((100, 419), "一本只属于你的杂志。", font=font(FONT_CN_MED, 43), fill="#242424")
    draw.text((102, 510), "没有账号，也没有云端内容库。", font=font(FONT_CN_REG, 21), fill=MUTED)
    draw.text((102, 547), "抓取、排序和画像都留在本机。", font=font(FONT_CN_REG, 21), fill=MUTED)
    draw.text((100, 663), "READ  LESS.  READ  BETTER.", font=font(FONT_CN_MED, 13), fill=ACCENT)

    shots = [
        ("v074_reading.png", 540, -5.5, (704, 135)),
        ("v074e_swipe.png", 590, 0.0, (986, 82)),
        ("v074_settings.png", 540, 5.5, (1262, 135)),
    ]
    for name, height, angle, xy in shots:
        im = phone(DIST / name, height, angle)
        paste_with_shadow(canvas, im, xy)

    DOCS.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(DOCS / "hero.png", optimize=True)


def make_gallery() -> None:
    SHOTS.mkdir(parents=True, exist_ok=True)
    items = [
        ("feed.png", "v074e_swipe.png"),
        ("reading.png", "v074_reading.png"),
        ("wide.png", "v073_fill_wide.png"),
        ("text.png", "v074c/v074c_15.png"),
        ("settings.png", "v074_settings.png"),
    ]
    for out_name, src_name in items:
        im = crop_phone(DIST / src_name)
        width = 560
        im = im.resize((width, round(im.height * width / im.width)), Image.Resampling.LANCZOS)
        im = rounded(im, 18)
        im.save(SHOTS / out_name, optimize=True)


if __name__ == "__main__":
    make_hero()
    make_gallery()
    print("README assets written to", DOCS)
