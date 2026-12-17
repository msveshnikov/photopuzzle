"""Google Play and portal art from the game's own renders.

    godot --path . -- --store --lang=en ; godot --path . -- --store --lang=ru     # renders/store/*.png
    godot --path . -- --card --w=2048 --h=1000 --fx=0.5 --fw=0.46 ; godot --path . -- --card --w=1650 --h=929
    python tools/play_store.py

-> store/play/<lang>/screen_*.jpg (1080x1920), store/play/feature_<lang>.png (1024x500), store/play/icon_512.png,
   store/card.jpg (1100x619, the maxims.top portal card).
"""
import glob
import os
import shutil

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "store", "play")
FONT = os.path.join(ROOT, "assets", "fonts", "Rubik.ttf")
GOLD_TOP, GOLD_BOT = (255, 226, 150), (255, 150, 60)


def font(size, weight):
    f = ImageFont.truetype(FONT, size)
    try:
        f.set_variation_by_axes([weight])
    except Exception:
        pass
    return f


def gold_text(img, xy, text, f):
    """Text with a vertical gold gradient, a dark outline and a soft glow."""
    x, y = xy
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).text((x, y), text, font=f, fill=255)
    glow = Image.new("RGBA", img.size, (255, 170, 60, 0))
    glow.putalpha(mask.filter(ImageFilter.GaussianBlur(f.size * 0.12)).point(lambda v: v * 0.7))
    img.alpha_composite(glow)
    edge = mask.filter(ImageFilter.MaxFilter(2 * max(2, f.size // 28) + 1))   # outline without stroke artifacts
    img.paste(Image.new("RGBA", img.size, (30, 14, 4, 255)), (0, 0), edge)
    box = mask.getbbox() or (0, 0, 1, 1)
    grad = Image.new("RGBA", img.size)
    gd = ImageDraw.Draw(grad)
    for yy in range(box[1], box[3]):
        t = (yy - box[1]) / max(1, box[3] - box[1])
        gd.line([(box[0], yy), (box[2], yy)], fill=tuple(int(a + (b - a) * t) for a, b in zip(GOLD_TOP, GOLD_BOT)) + (255,))
    img.paste(grad, (0, 0), mask)


def feature(lang, title, tagline):
    img = Image.open(os.path.join(ROOT, "renders", "card_2048x1000.png")).convert("RGBA").resize((1024, 500), Image.LANCZOS)
    shade = Image.new("RGBA", img.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(shade)
    for x in range(560):
        sd.line([(x, 0), (x, 500)], fill=(8, 6, 14, int(150 * (1 - x / 560) ** 1.2)))
    img.alpha_composite(shade)
    d = ImageDraw.Draw(img)
    ft = font(46, 800)
    w = d.textlength(title, font=ft)
    d.text((46, 70), title, font=ft, fill=(255, 255, 255, 255), stroke_width=3, stroke_fill=(10, 6, 20, 255))
    # Pillow draws Rubik's heavy "5" with a notch (overlapping contours of the variable font): use a static black face
    f15 = ImageFont.truetype("C:/Windows/Fonts/seguibl.ttf", 200) if os.path.exists("C:/Windows/Fonts/seguibl.ttf") else font(210, 900)
    w15 = d.textlength("15", font=f15)
    gold_text(img, (46 + (w - w15) / 2, 78), "15", f15)
    fs = font(27, 600)
    lines, cur = [], ""
    for word in tagline.split():
        t = (cur + " " + word).strip()
        if d.textlength(t, font=fs) > 420 and cur:
            lines.append(cur)
            cur = word
        else:
            cur = t
    lines.append(cur)
    for i, line in enumerate(lines):
        d.text((48, 372 + i * 38), line, font=fs, fill=(250, 240, 225, 255), stroke_width=2, stroke_fill=(10, 6, 20, 255))
    img.convert("RGB").save(os.path.join(OUT, f"feature_{lang}.png"))


def main():
    os.makedirs(OUT, exist_ok=True)
    for lang in ("en", "ru"):
        dst = os.path.join(OUT, lang)
        os.makedirs(dst, exist_ok=True)
        for f in sorted(glob.glob(os.path.join(ROOT, "renders", "store", f"{lang}_*.png"))):
            im = Image.open(f).convert("RGB")
            if im.size != (1080, 1920):
                im = im.resize((1080, 1920), Image.LANCZOS)
            name = "screen_" + os.path.basename(f)[len(lang) + 1:-4] + ".jpg"
            im.save(os.path.join(dst, name), quality=92)
    feature("en", "PHOTO PUZZLE", "Slide the tiles, bring 46 beautiful photos back together")
    feature("ru", "ФОТО ПАЗЛ", "Двигай плитки и собери 46 красивых фотографий")
    shutil.copy(os.path.join(ROOT, "store", "icon_512.png"), os.path.join(OUT, "icon_512.png"))
    card = Image.open(os.path.join(ROOT, "renders", "card_1650x929.png")).convert("RGB").resize((1100, 619), Image.LANCZOS)
    card.save(os.path.join(ROOT, "store", "card.jpg"), quality=88)
    print("ok", OUT)


if __name__ == "__main__":
    main()
