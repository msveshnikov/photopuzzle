"""App icon: a 3x3 photo puzzle (the rainbow lorikeet) with the last tile missing and one tile half slid,
on a warm dark rounded square.

    python tools/make_icon.py

-> assets/ui/icon.png (512), icon_192.png, icon.ico, adaptive_{fg,bg,mono}_432.png, store/icon_512.png
"""
import os

import numpy as np

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UI = os.path.join(ROOT, "assets", "ui")
PHOTO = os.path.join(ROOT, "assets", "photos", "lorikeet.jpg")
S = 1024


def rounded_mask(size, r):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), radius=r, fill=255)
    return m


def background(size):
    w, h = size
    bg = Image.new("RGB", size)
    d = ImageDraw.Draw(bg)
    for y in range(h):
        t = y / h
        c = (int(52 - 30 * t), int(30 - 16 * t), int(46 - 20 * t))
        d.line((0, y, w, y), fill=c)
    glow = Image.new("RGB", size, (0, 0, 0))
    ImageDraw.Draw(glow).ellipse((w * 0.1, h * 0.05, w * 0.9, h * 0.85), fill=(120, 70, 40))
    glow = glow.filter(ImageFilter.GaussianBlur(w * 0.18))
    out = np.clip(np.asarray(bg, dtype="float32") + np.asarray(glow, dtype="float32") * 0.7, 0, 255)
    return Image.fromarray(out.astype("uint8")).convert("RGBA")


def tiles_layer(size, area, gap_frac=0.035, mono=False):
    """3x3 tiles inside `area` (x0, y0, x1, y1) of a transparent layer."""
    layer = Image.new("RGBA", size, (0, 0, 0, 0))
    shadow = Image.new("RGBA", size, (0, 0, 0, 0))
    x0, y0, x1, y1 = area
    cell = (x1 - x0) / 3
    gap = cell * gap_frac * 3
    tile = int(cell - gap)
    rad = int(tile * 0.13)
    photo = Image.open(PHOTO).convert("RGB").resize((int(cell * 3), int(cell * 3)), Image.LANCZOS)
    for i in range(9):
        cx, cy = i % 3, i // 3
        if i == 8:
            continue
        px = x0 + cx * cell + gap / 2
        py = y0 + cy * cell + gap / 2
        if i == 7:   # tile 8 half way into the hole
            px += cell * 0.42
        crop = photo.crop((int(cx * cell + gap / 2), int(cy * cell + gap / 2),
                           int(cx * cell + gap / 2) + tile, int(cy * cell + gap / 2) + tile))
        m = rounded_mask((tile, tile), rad)
        if mono:
            crop = Image.new("RGB", (tile, tile), (255, 255, 255))
        else:
            # glossy top edge
            hl = Image.new("RGBA", (tile, tile), (0, 0, 0, 0))
            hd = ImageDraw.Draw(hl)
            for k in range(int(tile * 0.06)):
                a = int(90 * (1 - k / (tile * 0.06)))
                hd.rounded_rectangle((k, k, tile - 1 - k, tile - 1 - k), radius=max(1, rad - k), outline=(255, 245, 230, a))
            crop = Image.alpha_composite(crop.convert("RGBA"), hl).convert("RGB")
        layer.paste(crop, (int(px), int(py)), m)
        sd = Image.new("RGBA", (tile, tile), (0, 0, 0, 170))
        shadow.paste(sd, (int(px + tile * 0.03), int(py + tile * 0.07)), m)
    if not mono:
        shadow = shadow.filter(ImageFilter.GaussianBlur(cell * 0.06))
        layer = Image.alpha_composite(shadow, layer)
    return layer


def main():
    os.makedirs(UI, exist_ok=True)
    bg = background((S, S))
    # the empty cell glows faintly gold
    hole = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    area = (S * 0.11, S * 0.11, S * 0.89, S * 0.89)
    cell = (area[2] - area[0]) / 3
    ImageDraw.Draw(hole).rounded_rectangle((area[0] + cell * 2 + 14, area[1] + cell * 2 + 14, area[2] - 14, area[3] - 14),
                                           radius=int(cell * 0.13), outline=(255, 200, 110, 150), width=10)
    hole = hole.filter(ImageFilter.GaussianBlur(3))
    img = Image.alpha_composite(bg, hole)
    img = Image.alpha_composite(img, tiles_layer((S, S), area))
    full = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    full.paste(img, (0, 0), rounded_mask((S, S), int(S * 0.2)))
    full.resize((512, 512), Image.LANCZOS).save(os.path.join(UI, "icon.png"))
    full.resize((192, 192), Image.LANCZOS).save(os.path.join(UI, "icon_192.png"))
    full.resize((256, 256), Image.LANCZOS).save(os.path.join(UI, "icon.ico"), sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    os.makedirs(os.path.join(ROOT, "store"), exist_ok=True)
    full.resize((512, 512), Image.LANCZOS).save(os.path.join(ROOT, "store", "icon_512.png"))
    # adaptive: the foreground must sit inside the central 66 %
    A = 432
    fa = (A * 0.265, A * 0.265, A * 0.735, A * 0.735)
    fg = tiles_layer((A, A), fa)
    hl = Image.new("RGBA", (A, A), (0, 0, 0, 0))
    c2 = (fa[2] - fa[0]) / 3
    ImageDraw.Draw(hl).rounded_rectangle((fa[0] + c2 * 2 + 6, fa[1] + c2 * 2 + 6, fa[2] - 6, fa[3] - 6),
                                         radius=int(c2 * 0.13), outline=(255, 200, 110, 150), width=4)
    fg = Image.alpha_composite(hl, fg)
    fg.save(os.path.join(UI, "adaptive_fg_432.png"))
    background((A, A)).save(os.path.join(UI, "adaptive_bg_432.png"))
    tiles_layer((A, A), fa, mono=True).save(os.path.join(UI, "adaptive_mono_432.png"))
    print("ok")


if __name__ == "__main__":
    main()
