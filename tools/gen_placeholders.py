#!/usr/bin/env python
"""
GEEKED — OFFLINE placeholder art generator (PIL only, no API key).

Draws chunky, Brotato-ish pixel icons with a green hazy tint so the mod ships
with droppable placeholders immediately. Replacement artwork uses the same filenames. See
docs/internal/production/GEEKED_ART_SPEC.md for sizes and format requirements.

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


def arena_bg(name, base, accent):
    """A chunky, tiled, green-hazy arena backdrop (drawn low-res, upscaled big)."""
    lo = 48
    img = Image.new("RGBA", (lo, lo), base + (255,))
    d = ImageDraw.Draw(img)
    # checker floor
    for gy in range(0, lo, 6):
        for gx in range(0, lo, 6):
            if ((gx // 6) + (gy // 6)) % 2 == 0:
                c = tuple(min(255, int(base[i] * 1.12)) for i in range(3))
                d.rectangle([gx, gy, gx + 5, gy + 5], fill=c + (255,))
    # haze blobs
    for (cx, cy, r, a) in [(12, 14, 16, 60), (36, 30, 20, 50), (24, 40, 22, 40)]:
        blob = Image.new("RGBA", (lo, lo), (0, 0, 0, 0))
        ImageDraw.Draw(blob).ellipse([cx - r, cy - r, cx + r, cy + r], fill=accent + (a,))
        img = Image.alpha_composite(img, blob)
    # scattered smoke wisps
    d = ImageDraw.Draw(img)
    for (x, y) in [(8, 8), (40, 10), (30, 38), (14, 34), (42, 42)]:
        d.arc([x, y, x + 6, y + 6], 0, 300, fill=accent + (140,), width=1)
    out = os.path.join(ASSETS, "backgrounds", name + ".png")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    img.resize((768, 768), Image.NEAREST).save(out)
    print("  wrote", os.path.relpath(out, ROOT))


def main():
    print("characters:")
    # --- the anchors ---
    char_icon("blazed", (196, 84, 60), "potato", with_leaf=True)       # fiery red-brown + leaf
    char_icon("munchies", (214, 160, 84), "burger")                    # snack tan
    char_icon("brainfog", (150, 110, 200), "swirl")                    # hazy purple
    char_icon("couchlock", (96, 120, 150), "block")                    # heavy slate
    # --- the extended roster (11) ---
    char_icon("the_plug", (90, 190, 90), "potato", with_leaf=True)     # dealer green
    char_icon("paranoia", (150, 90, 200), "swirl")                     # jittery violet
    char_icon("comedown", (120, 120, 128), "potato")                   # drained grey
    char_icon("zoomer", (90, 210, 220), "potato")                      # speed cyan
    char_icon("lightweight", (220, 225, 200), "potato")               # pale, fragile
    char_icon("haze", (78, 160, 84), "swirl")                          # deep haze green
    char_icon("kush", (110, 180, 96), "potato", with_leaf=True)        # zen green + leaf
    char_icon("snackwave", (230, 150, 70), "block")                    # engineer orange
    char_icon("cottonmouth", (200, 180, 130), "potato")               # dry tan
    char_icon("muncher", (96, 176, 88), "potato")                      # big green
    char_icon("dazed", (200, 100, 190), "swirl")                       # dazed magenta
    print("items:")
    item_icon("dopamine_hit", GREEN, "pill")
    item_icon("dank_nug", GREEN, "nug")
    item_icon("the_munchies", (214, 160, 84), "burger")
    item_icon("rolling_papers", GREEN, "papers")
    item_icon("couch_cushion", (150, 96, 178), "cushion")
    item_icon("eye_drops", (120, 210, 235), "drops")
    item_icon("brain_haze", (150, 110, 200), "haze")
    item_icon("comedown_crash", (120, 120, 128), "pill")
    item_icon("pizza_slice", (214, 160, 84), "burger")
    item_icon("lava_lamp", (150, 96, 178), "haze")
    item_icon("energy_drink", (120, 210, 235), "drops")
    item_icon("gas_mask", (78, 160, 84), "nug")
    item_icon("fat_stack", (90, 190, 90), "papers")
    print("backgrounds:")
    arena_bg("arena_haze", (26, 40, 26), (120, 210, 90))
    arena_bg("arena_couch", (34, 30, 42), (150, 96, 178))
    print("done.")


if __name__ == "__main__":
    main()
