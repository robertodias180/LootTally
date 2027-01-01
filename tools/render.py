#!/usr/bin/env python3
"""Draws the window outside the game: runs the test mode in the stand-in client and paints it with the game's own art.

    tools/fetch_art.sh && python3 tools/render.py      -> build/preview/*.png

Positions, sizes and pictures are the real ones; the font is another, so text is a little wider or narrower in the game.
"""
import pathlib
import re
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor

from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageOps

ROOT = pathlib.Path(__file__).resolve().parent.parent
ART, OUT = ROOT / "build/art", ROOT / "build/preview"
SCALE = 2
FONT = "/System/Library/Fonts/Optima.ttc"

files = {str(p.relative_to(ART)).lower().removesuffix(".png"): p for p in ART.rglob("*") if p.suffix.lower() == ".png"}
missing = set()


def picture(name):
    path = files.get(name.replace("\\", "/").lower().removeprefix("interface/"))
    if not path:
        missing.add(name)
        return Image.new("RGBA", (64, 64), (255, 0, 255, 255))
    return Image.open(path).convert("RGBA")


def tint(image, color, alpha):
    r, g, b, a = image.split()
    channels = [c.point(lambda v, f=f: int(v * f)) for c, f in zip((r, g, b, a), (*color, alpha))]
    return Image.merge("RGBA", channels)


def draw_text(canvas, text, x, y, w, size, justify, color, alpha):
    font = ImageFont.truetype(FONT, int(size * SCALE * 1.08), index=1)
    color = tuple(int(c * 255) for c in color)
    parts, now = [], color
    for token in re.findall(r"\|c[0-9a-f]{8}|\|r|\|T.*?\|t|[^|]+", text):
        if token.startswith("|c"):
            now = tuple(int(token[i:i + 2], 16) for i in (4, 6, 8))
        elif token == "|r":
            now = color
        elif token.startswith("|T"):
            fields = token[2:-2].split(":")
            parts.append((picture(fields[0]), int(fields[1]) * SCALE))
        else:
            parts.append((token, now))
    widths = [font.getlength(p[0]) if isinstance(p[0], str) else p[1] for p in parts]
    left = {"LEFT": x, "CENTER": x + (w - sum(widths)) / 2, "RIGHT": x + w - sum(widths)}[justify]
    layer = Image.new("RGBA", canvas.size)
    pen = ImageDraw.Draw(layer)
    for (what, how), width in zip(parts, widths):
        if isinstance(what, str):
            pen.text((left + SCALE, y + SCALE), what, (0, 0, 0, 255), font)
            pen.text((left, y), what, (*how, 255), font)
        else:
            layer.alpha_composite(what.resize((how, how)), (int(left), int(y)))
        left += width
    canvas.alpha_composite(tint(layer, (1, 1, 1), alpha))


def render(path):
    canvas = Image.new("RGBA", (1366 * SCALE, 768 * SCALE), (74, 92, 70, 255))
    for line in path.read_text().splitlines():
        f = line.split("\t")
        kind, style, justify, what = f[0], f[17], f[19], f[20]
        x, y, w, h, cx, cy, cw, ch = (float(v) * SCALE for v in f[1:9])
        color, alpha = tuple(map(float, f[9:12])), float(f[12])
        layer = Image.new("RGBA", canvas.size)
        if kind == "FontString":
            draw_text(layer, what, x, y, w, float(f[18]), justify, color, alpha)
        elif what == "none" or w < 1 or h < 1:
            continue
        elif what == "solid":
            ImageDraw.Draw(layer).rectangle((x, y, x + w - 1, y + h - 1), (*(int(c * 255) for c in color), int(alpha * 255)))
        else:
            image = picture(what)
            l, r, t, b = map(float, f[13:17])
            if l > r:  # mirrored
                image, l, r = ImageOps.mirror(image), 1 - l, 1 - r
            image = image.crop((int(l * image.width), int(t * image.height), max(int(r * image.width), 1),
                                int(b * image.height))).resize((max(1, round(w)), max(1, round(h))), Image.BILINEAR)
            if style == "round":
                mask = Image.new("L", image.size)
                ImageDraw.Draw(mask).ellipse((2, 2, image.width - 3, image.height - 3), 255)
                image.putalpha(ImageChops.multiply(image.getchannel("A"), mask))
            elif style == "ADD":  # black adds nothing
                r, g, b, a = image.split()
                image.putalpha(ImageChops.multiply(a, ImageChops.lighter(ImageChops.lighter(r, g), b)))
            elif style == "gray":
                gray = image.convert("L")
                image = Image.merge("RGBA", (gray, gray, gray, image.getchannel("A")))
            layer.alpha_composite(tint(image, color, alpha), (max(0, round(x)), max(0, round(y))))
        clip = Image.new("L", canvas.size)
        ImageDraw.Draw(clip).rectangle((cx, cy, cx + cw, cy + ch), 255)
        layer.putalpha(ImageChops.multiply(layer.getchannel("A"), clip))
        canvas.alpha_composite(layer)
    target = OUT / f"{path.stem}.png"
    left = {"edit": 540, "history": 320}.get(path.stem, 920)
    right = 1040 if path.stem == "history" else 1366
    top, bottom = (110, 660) if path.stem == "history" else (150, 660)
    canvas.crop((left * SCALE, top * SCALE, right * SCALE, bottom * SCALE)).convert("RGB").save(target)
    path.unlink()
    print(target)
    return missing


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    result = subprocess.run(["luajit", "tests/run.lua", str(OUT)], cwd=ROOT, capture_output=True, text=True)
    if result.returncode:
        sys.exit(result.stdout + result.stderr)
    with ProcessPoolExecutor(3) as pool:
        for names in pool.map(render, sorted(OUT.glob("*.txt"))):
            missing |= names
    if missing:
        print("not in build/art:", ", ".join(sorted(missing)))
