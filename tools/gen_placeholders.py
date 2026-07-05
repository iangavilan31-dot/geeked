#!/usr/bin/env python
"""
GEEKED — OFFLINE placeholder art generator (PIL only, no API key).

Draws chunky, Brotato-ish pixel icons with a green hazy tint so the mod ships
with droppable placeholders immediately. Real image-gen art (see
GEEKED_ART_SPEC.md) drops into the SAME filenames to replace these with zero code
changes.

Technique: draw at low res (32x32) then nearest-neighbour upscale -> chunky
pixels, thick outline, transparent background, per-entity accent colour over a
shared geeked-green palette.

Output:
  mods-unpacked/Gavilan-GEEKED/assets/characters/<name>_icon.png   (128x128)
  mods-unpacked/Gavilan-GEEKED/assets/items/<name>.png             (128x128)
"""
import os
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "mods-unpacked", "Gavilan-GEEKED", "assets")
LO = 32
HI = 128

# shared geeked palette
GREEN = (120, 210, 90)
GREEN_D = (46, 92, 38)
HAZE = (150, 230, 110, 70)
OUTLINE = (24, 30, 22)


def new_canvas():
    return Image.new("RGBA", (LO, LO), (0, 0, 0, 0))


def haze_glow(img):
    """soft green haze behind the subject"""
    g = Image.new("RGBA", (LO, LO), (0, 0, 0, 0))
    d = ImageDraw.Draw(g)
    d.ellipse([3, 3, LO - 4, LO - 4], fill=HAZE)
    return Image.alpha_composite(g, img)


def body(d, color, shape="potato"):
    """chunky outlined body in accent color"""
    # outline pass (draw bigger dark), then fill
    if shape == "potato":
        d.ellipse([6, 5, 26, 28], fill=OUTLINE)
        d.ellipse([8, 7, 24, 26], fill=color)
    elif shape == "burger":
        d.rounded_rectangle([5, 8, 27, 24], radius=6, fill=OUTLINE)
        d.rounded_rectangle([7, 10, 25, 14], radius=4, fill=(214, 160, 84))   # bun top
        d.rectangle([7, 14, 25, 17], fill=(96, 168, 72))                       # lettuce
        d.rectangle([7, 17, 25, 20], fill=(150, 70, 46))                       # patty
        d.rounded_rectangle([7, 19, 25, 23], radius=4, fill=(214, 160, 84))    # bun bottom
    elif shape == "swirl":
        d.ellipse([6, 5, 26, 28], fill=OUTLINE)
        d.ellipse([8, 7, 24, 26], fill=color)
        d.arc([11, 10, 21, 22], 20, 300, fill=(240, 250, 220), width=2)
    elif shape == "block":
        d.rectangle([7, 8, 25, 26], fill=OUTLINE)
        d.rectangle([9, 10, 23, 24], fill=color)


def eyes(d, glow=(230, 250, 210)):
    d.rectangle([12, 14, 15, 18], fill=OUTLINE)
    d.rectangle([13, 15, 14, 17], fill=glow)
    d.rectangle([18, 14, 21, 18], fill=OUTLINE)
    d.rectangle([19, 15, 20, 17], fill=glow)


def leaf(d, x, y, color=GREEN):
    d.polygon([(x, y + 4), (x + 3, y), (x + 6, y + 4), (x + 3, y + 8)], fill=OUTLINE)
    d.polygon([(x + 1, y + 4), (x + 3, y + 1), (x + 5, y + 4), (x + 3, y + 7)], fill=color)


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img = img.resize((HI, HI), Image.NEAREST)
    img.save(path)
    print("  wrote", os.path.relpath(path, ROOT))


def char_icon(name, color, shape, with_leaf=False):
    img = new_canvas()
    d = ImageDraw.Draw(img)
    body(d, color, shape)
    if shape not in ("burger",):
        eyes(d)
    if with_leaf:
        leaf(d, 20, 3)
    img = haze_glow(img)
    save(img, os.path.join(ASSETS, "characters", name + "_icon.png"))


def item_icon(name, color, symbol):
    img = new_canvas()
    d = ImageDraw.Draw(img)
    if symbol == "pill":
        d.rounded_rectangle([8, 12, 24, 20], radius=4, fill=OUTLINE)
        d.rounded_rectangle([9, 13, 16, 19], radius=3, fill=(230, 90, 90))
        d.rounded_rectangle([16, 13, 23, 19], radius=3, fill=(240, 240, 240))
    elif symbol == "nug":
        d.ellipse([9, 9, 23, 23], fill=OUTLINE)
        d.ellipse([10, 10, 22, 22], fill=(72, 132, 56))
        leaf(d, 13, 12, (150, 220, 110))
    elif symbol == "burger":
        body(d, color, "burger")
    elif symbol == "papers":
        d.rectangle([9, 10, 23, 22], fill=OUTLINE)
        d.rectangle([10, 11, 22, 21], fill=(238, 232, 210))
        d.line([13, 11, 13, 21], fill=(120, 110, 90))
    elif symbol == "cushion":
        d.rounded_rectangle([7, 11, 25, 23], radius=5, fill=OUTLINE)
        d.rounded_rectangle([8, 12, 24, 22], radius=4, fill=(150, 96, 178))
    elif symbol == "drops":
        d.polygon([(16, 8), (22, 22), (10, 22)], fill=OUTLINE)
        d.polygon([(16, 11), (20, 21), (12, 21)], fill=(120, 210, 235))
    elif symbol == "haze":
        d.ellipse([7, 9, 25, 25], fill=OUTLINE)
        d.ellipse([8, 10, 24, 24], fill=color)
        d.arc([11, 12, 21, 22], 0, 320, fill=(235, 250, 220), width=2)
    img = haze_glow(img)
    save(img, os.path.join(ASSETS, "items", name + ".png"))


def main():
    print("characters:")
    char_icon("blazed", (196, 84, 60), "potato", with_leaf=True)      # fiery red-brown + leaf
    char_icon("munchies", (214, 160, 84), "burger")                    # snack tan
    char_icon("brainfog", (150, 110, 200), "swirl")                    # hazy purple
    char_icon("couchlock", (96, 120, 150), "block")                    # heavy slate
    print("items:")
    item_icon("dopamine_hit", GREEN, "pill")
    item_icon("dank_nug", GREEN, "nug")
    item_icon("the_munchies", (214, 160, 84), "burger")
    item_icon("rolling_papers", GREEN, "papers")
    item_icon("couch_cushion", (150, 96, 178), "cushion")
    item_icon("eye_drops", (120, 210, 235), "drops")
    item_icon("brain_haze", (150, 110, 200), "haze")
    print("done.")


if __name__ == "__main__":
    main()
