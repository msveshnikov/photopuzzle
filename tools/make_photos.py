"""Puzzle pictures: square crops from Unsplash (the photos the old Cordova game loaded online).

    python tools/make_photos.py

Downloads any missing source (1200x1200, Unsplash's own crop) into renders/photos_src/, then writes
assets/photos/<key>.jpg (1024 px) and assets/photos/thumbs/<key>.jpg (256 px). The jpgs are imported as
"keep" (exported as is) and decoded at runtime, which keeps the game small.
Keys, albums and captions live in scripts/photos.gd; this list only maps keys to Unsplash ids.
"""
import os
import urllib.request

from PIL import Image, ImageEnhance

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "renders", "photos_src")
OUT = os.path.join(ROOT, "assets", "photos")

PHOTOS = {
    # nature
    "forest": "1441974231531-c6227db76b6e", "clouds": "1506905925346-21bda4d32df4",
    "pines": "1511497584788-876760111969", "milkyway": "1519681393784-d120267933ba",
    "aurora": "1531366936337-7c912a4589a7", "lake": "1720037574608-d3acb83d5353",
    "ridge": "1722233987129-61dc344db8b6", "fjord": "1722709993991-710c0147ab0b",
    "river": "1722809431347-24e20c2c9981", "autumn": "1507783548227-544c3b8fc065",
    "spruce": "1720725727156-f68df0468436", "dunes": "1698138819865-88d3add4838f",
    # travel
    "nyc": "1449824913935-59a10b8d2000", "paris": "1511739001486-6bfe10ce785f",
    "goldengate": "1525972024754-45abff399a29", "mumbai": "1570168007204-dfb528c6958f",
    "skyline": "1611144727915-ef30a08aaeb3", "milan": "1722159375321-048d8556dd94",
    "timber": "1722194006363-acdce533e409", "villas": "1722194006398-f9e0c1f8311c",
    "tubingen": "1722322670425-a5911a928b78", "belltower": "1722983138809-43fc1964a376",
    "cinque": "1723119356643-bdcc0d178685", "london": "1723338150317-4e9ee73bdcf9",
    "lagoon": "1506929562872-bb421503ef21", "beach": "1507525428034-b723cf961d3e",
    "palms": "1509233725247-49e657c54213",
    # animals
    "impala": "1506354259095-f4e94f2716b0", "lizard": "1527942364978-2b826fc00de6",
    "bee": "1542936221-b02434e3d36e", "dogs": "1548199973-03cce0bbc87b",
    "beefly": "1585974780732-05acf9f01c32", "lorikeet": "1698495462275-acd6e5ca2e66",
    "parrot": "1721441904834-5643438107a5", "butterfly": "1722439525792-cd0e4a9b8e62",
    "walrus": "1722695452219-3be4de0c5891", "beetle": "1723275312665-8d34cd784ad0",
    "jellyfish": "1722811888264-6d502c5616dd",
    # flowers & cozy
    "rose": "1518895949257-7621c3c786d7", "orchids": "1543529023-60a13e7b3580",
    "lotus": "1561594592-d4b0e1201a58", "asters": "1610405778999-9467099f50f6",
    "orchid": "1621270689907-71bef1d73ac3", "coffee": "1495474472287-4d71bcdd2085",
    "candle": "1723130038126-50c91c19ebe3", "colors": "1720727226811-44865cb31c23",
}

IMPORT_KEEP = '[remap]\n\nimporter="keep"\n'


def source(uid):
    path = os.path.join(SRC, f"photo-{uid}.jpg")
    if not os.path.exists(path):
        url = f"https://images.unsplash.com/photo-{uid}?fm=jpg&fit=crop&crop=entropy&w=1200&h=1200&q=88"
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
        data = urllib.request.urlopen(req, timeout=60).read()
        with open(path, "wb") as f:
            f.write(data)
    return path


def write(img, path, quality):
    img.save(path, quality=quality, optimize=True, progressive=False)
    with open(path + ".import", "w") as f:
        f.write(IMPORT_KEEP)


def main():
    os.makedirs(os.path.join(OUT, "thumbs"), exist_ok=True)
    os.makedirs(SRC, exist_ok=True)
    total = 0
    for key, uid in PHOTOS.items():
        im = Image.open(source(uid)).convert("RGB")
        s = min(im.size)
        im = im.crop(((im.width - s) // 2, (im.height - s) // 2, (im.width + s) // 2, (im.height + s) // 2))
        big = im.resize((1024, 1024), Image.LANCZOS)
        big = ImageEnhance.Sharpness(big).enhance(1.08)
        write(big, os.path.join(OUT, key + ".jpg"), 84)
        th = im.resize((256, 256), Image.LANCZOS)
        th = ImageEnhance.Sharpness(th).enhance(1.15)
        write(th, os.path.join(OUT, "thumbs", key + ".jpg"), 82)
        total += os.path.getsize(os.path.join(OUT, key + ".jpg"))
    print(f"{len(PHOTOS)} photos, {total // 1024} KB")


if __name__ == "__main__":
    main()
