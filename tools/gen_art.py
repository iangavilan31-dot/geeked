#!/usr/bin/env python
"""
GEEKED - REAL art generator (OpenAI gpt-image-1).

Generates genuine Brotato-style chunky pixel art on transparent backgrounds for
every GEEKED asset and writes each to the EXACT spec path so it drops in with the
existing runtime `_tex()` / icon swap (zero code change for icons; weapon icons
wired in geeked_content.gd::_dup_weapon).

Replaces the offline PIL placeholders (gen_placeholders.py) 1:1 by filename.

Usage:
  python gen_art.py            # generate everything (idempotent-ish; overwrites)
  python gen_art.py chars      # only a group: chars|items|weapons|bosses|enemies|bg
  python gen_art.py blazed ... # only named assets

Env: OPENAI_API_KEY must be set.
"""
import os, sys, base64, time, threading
from io import BytesIO
from concurrent.futures import ThreadPoolExecutor, as_completed
import requests
from PIL import Image

KEY = os.environ.get("OPENAI_API_KEY")
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "mods-unpacked", "Gavilan-GEEKED", "assets")
URL = "https://api.openai.com/v1/images/generations"

# ---- shared style contract (ART_SPEC section 0) ----------------------------
STYLE = (" . Brotato video-game style CHUNKY PIXEL ART, one thick dark outline "
    "(#181E16), saturated flat colors with soft cel shading, clean readable "
    "silhouette, single subject centered and filling the frame, fully TRANSPARENT "
    "background, crisp hard pixels with no anti-aliasing haze, no text, no "
    "watermark, no ground shadow, no border. A hazy weed-green stoner glow with "
    "faint wisps of green smoke.")

WEAPON_STYLE = (" . Brotato-style weapon sprite, CHUNKY PIXEL ART, thick dark "
    "outline (#181E16), saturated flat colors with soft cel shading, weapon shown "
    "in profile pointing RIGHT, single object centered, fully TRANSPARENT "
    "background, crisp hard pixels, no text, no watermark, no hand, no shadow. "
    "Faint green stoner haze.")

BG_STYLE = (" . top-down 2D game arena floor tile, chunky pixel art, low contrast so "
    "characters read clearly on top, seamless tileable texture, no text, no "
    "characters, no watermark, no border, fills the whole frame.")

# ---- asset tables: name -> subject prompt ----------------------------------
CHARS = {
 "blazed": "a burly blissed-out cartoon potato brawler, heavy-lidded red eyes, a single green cannabis leaf tucked behind, cocky grin, faint amber (#FFE066) energy aura",
 "munchies": "a round happy cartoon potato hugging a dripping green-tinted cheeseburger, cheeks full of food, crumbs, warm tan (#D6A054) tones",
 "brainfog": "a clearly POTATO-shaped cartoon wizard with a round tan lumpy potato body (NOT an eggplant), its face is a swirling cloud of purple (#966EC8) fog with two hollow glowing eyes, wearing a small pointed wizard hat, wisps of green smoke",
 "couchlock": "a heavy slate-blue (#607896) cartoon potato sunk deep into a couch cushion, droopy half-closed eyes, immovable and mellow, tiny green haze",
 "the_plug": "a slick green (#5ABE5A) cartoon potato dealer wearing gold chains, fanning a wad of cash, sly confident grin, sunglasses",
 "paranoia": "a wide-eyed jittery violet (#966EC8) cartoon potato, darting paranoid pupils, faint motion afterimages, beads of cold sweat",
 "comedown": "a drained washed-out grey (#787880) cartoon potato, heavy dark eye-bags, slumped exhausted posture, the color crashing out of it",
 "zoomer": "a cyan (#5AD2DC) cartoon potato mid-sprint, motion streaks, wind-swept, hyper wide manic grin, tiny sneakers",
 "lightweight": "a pale almost translucent fragile tiny cartoon potato, wobbling and tipping over, dizzy, one puff too many",
 "haze": "a deep-green (#4EA054) cartoon potato wreathed in thick swirling green smoke, half-hidden, glowing eyes peering through the haze",
 "kush": "a clearly POTATO-shaped serene green (#6EB460) cartoon monk character sitting cross-legged in a lotus meditation pose, a peaceful smile with closed eyes, hands together, a glowing ring of green leaves as a halo above its head, zen calm, incense smoke",
 "snackwave": "an orange (#E69646) cartoon engineer potato with goggles and a tiny turret buddy, a bandolier of snack crumbs",
 "cottonmouth": "a dry parched tan (#C8B482) cowboy cartoon potato, squinting, chapped, holding a single ranged sidearm, a straw in its mouth",
 "muncher": "a HUGE beefy muscular green cartoon POTATO brute character with big chunky arms, tiny angry eyes, a giant wide-open mouth crammed full of food and teeth, a total intimidating tank, filling the frame",
 "dazed": "a magenta (#C864BE) cartoon potato with spiral hypnotized eyes, wobbling, little stars circling its head",
}

ITEMS = {
 "dopamine_hit": "a glowing pill capsule split red and white with a bright dopamine spark, radiating energy",
 "dank_nug": "a big fat chunky bright-green cannabis flower bud covered in frosty crystal trichomes with a small leaf on top, solid and clearly visible, filling most of the frame",
 "the_munchies": "a big dripping green-tinted cheeseburger loaded with lettuce and patty, mouth-watering",
 "rolling_papers": "a small booklet of white rolling papers with one paper sliding out, tidy",
 "couch_cushion": "a plush purple (#966EC8) square couch cushion with a button tuft in the middle, comfy",
 "eye_drops": "a small blue squeeze bottle of eye drops with one glistening droplet falling",
 "brain_haze": "a translucent brain wrapped in swirling purple-green psychedelic haze, trippy",
 "comedown_crash": "a cracked grey battery drained empty with a downward crash arrow, washed-out",
 "pizza_slice": "a single gooey pizza slice with stringy cheese and pepperoni, a faint green haze",
 "lava_lamp": "a big tall glowing lava lamp with a SOLID opaque metal base and cap, purple and green wax blobs floating inside solid glowing liquid, fully filled in with solid color, no transparency, fills the frame vertically, mellow psychedelic",
 "energy_drink": "a tall cyan energy-drink can with a lightning bolt, condensation, buzzing",
 "gas_mask": "a green military gas mask with round filter, hazy smoke curling from it",
 "fat_stack": "a big thick SOLID opaque bundle of bright green dollar bills bound with a paper band, a bold dollar sign, fully filled in with solid green color, no transparency anywhere in the cash, clearly a fat stack of money filling most of the frame",
}

WEAPONS = {
 "weapon_geeked_bong_rip": "a glass bong water-pipe reimagined as a hand cannon, bubbling green chamber, brass fittings, wide smoking muzzle",
 "weapon_geeked_munchies_launcher": "a fat food-launcher gun packed with chips, pizza and gummies, green haze curling from the barrel",
 "weapon_geeked_couch_lock": "a mellow ray-emitter pistol dripping slow green ooze, lazy glowing coils",
 "weapon_geeked_fart_cannon": "a hand cannon built in the SAME STYLE as a glass bong water-pipe weapon: a glass barrel with a bubbling green gas chamber and brass fittings, venting a green fart-gas cloud from a wide muzzle pointing right",
 "weapon_geeked_wand": "a gnarled wooden magic wand topped with a glowing green cannabis bud, sparkles",
 "weapon_geeked_smg": "a compact submachine gun wrapped in green grip-tape, small smoke wisps, punchy",
 "weapon_geeked_fist": "a chunky green-knuckled brass-knuckle fist weapon, heavy and blocky",
 "weapon_geeked_sword": "a jade-green blade katana with a hazy glowing edge and wrapped handle",
 "weapon_geeked_launcher": "a stubby green rocket tube launcher with a snack-shaped warhead loaded",
}

BOSSES = {
 "boss_geeked_the_comedown": "a hulking grey withering potato-titan boss, drained washed-out color, heavy sagging form, cold green rim-light, menacing - the crash after the high",
 "boss_geeked_paranoia": "a twitchy many-eyed green shade boss creature, jittering afterimages, dozens of darting paranoid pupils, ominous",
 "boss_geeked_the_plug": "a slick neon-green dealer-golem boss draped in glowing baggies and gold chains, imposing and rich",
}

ENEMIES = {
 "enemy_geeked_spore": "a small angry round green spore-blob monster with tiny legs, bouncing, faint smoke",
 "enemy_geeked_smoker": "a wispy translucent green smoke-ghost monster with a spooky face",
 "enemy_geeked_muncher": "a small chomping snack-monster with a big toothy mouth, tan and green",
}

BACKGROUNDS = {
 "arena_haze": "a fully painted top-down green stone arena floor completely covered edge to edge in mossy weed-green tiles, drenched in weed-green haze, faint checker pattern, drifting smoke and glowing spore motes, the whole frame is floor with no empty or black areas",
 "arena_couch": "a top-down arena floor that is a giant cozy living-room rug with couch edges, purple (#966EC8) lava-lamp glow and green haze, stoner den",
 "arena_lab": "a top-down mad-science lab floor completely covered edge to edge in green-tiled flooring with glowing circuit traces, spilled green chemical stains, faint beaker and molecule etchings, low-contrast weed-green haze, no empty areas",
 "arena_neon": "a top-down retro arcade floor completely covered edge to edge in dark tiles with a glowing green and purple neon grid, synthwave sun lines, faint green haze, low contrast, no empty areas",
 "arena_dorm": "a top-down messy stoner dorm-room floor completely covered edge to edge in wood planks and a rug, scattered snack wrappers, pizza boxes and a game controller, cozy green-lit haze, low contrast, no empty areas",
 "arena_grow": "a top-down indoor cannabis grow-room floor completely covered edge to edge in concrete tiles with rows of potted green plants at the edges, purple grow-light glow and green haze, low contrast, no empty areas",
}

_print_lock = threading.Lock()

def _log(*a):
    with _print_lock:
        print(*a, flush=True)

def _gen(prompt, size="1024x1024", quality="low", tries=4, background="transparent"):
    for i in range(tries):
        try:
            r = requests.post(URL,
                headers={"Authorization": f"Bearer {KEY}"},
                json={"model": "gpt-image-1", "prompt": prompt, "size": size,
                      "background": background, "quality": quality, "n": 1},
                timeout=240)
            if r.status_code == 200:
                b64 = r.json()["data"][0]["b64_json"]
                return Image.open(BytesIO(base64.b64decode(b64))).convert("RGBA")
            if r.status_code in (429, 500, 502, 503):
                _log(f"    retry {i+1} (HTTP {r.status_code})"); time.sleep(4 + 4*i); continue
            _log("    ERROR", r.status_code, r.text[:300]); return None
        except Exception as e:
            _log("    EXC", str(e)[:200]); time.sleep(4 + 4*i)
    return None

def _fit_icon(img, target):
    """trim to content, scale to fit, center on transparent square target."""
    bb = img.getbbox()
    if bb: img = img.crop(bb)
    w, h = img.size
    scale = min(target / w, target / h)
    nw, nh = max(1, int(w*scale)), max(1, int(h*scale))
    img = img.resize((nw, nh), Image.LANCZOS)
    canvas = Image.new("RGBA", (target, target), (0,0,0,0))
    canvas.alpha_composite(img, ((target-nw)//2, (target-nh)//2))
    return canvas

def _save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    _log("  wrote", os.path.relpath(path, ROOT))

# ---- per-asset jobs --------------------------------------------------------
def job_char(name, subj):
    img = _gen(subj + STYLE)
    if img: _save(_fit_icon(img, 128), os.path.join(ASSETS, "characters", name + "_icon.png"))
    return name

def _solidify(img):
    """Kill body translucency (self-composite) so the object reads solid, not faded,
    while keeping the fully-transparent background."""
    out = img
    for _ in range(2):
        out = Image.alpha_composite(out, out)
    return out

def job_item(name, subj):
    img = _gen(subj + STYLE)
    if img: _save(_solidify(_fit_icon(img, 128)), os.path.join(ASSETS, "items", name + ".png"))
    return name

def job_weapon(name, subj):
    img = _gen(subj + WEAPON_STYLE, size="1536x1024")
    if img:
        bb = img.getbbox()
        if bb: img = img.crop(bb)
        img.thumbnail((256, 160), Image.LANCZOS)
        _save(img, os.path.join(ASSETS, "weapons", name + ".png"))
    return name

def job_boss(name, subj):
    img = _gen(subj + STYLE)
    if img: _save(_fit_icon(img, 160), os.path.join(ASSETS, "enemies", name + ".png"))
    return name

def job_enemy(name, subj):
    img = _gen(subj + STYLE)
    if img: _save(_fit_icon(img, 96), os.path.join(ASSETS, "enemies", name + ".png"))
    return name

def job_bg(name, subj):
    # OPAQUE full-bleed floor tile (no transparency -> no near-black flatten).
    img = _gen(subj + BG_STYLE, size="1024x1024", background="opaque")
    if img:
        base = Image.new("RGBA", img.size, (22, 30, 20, 255))
        base.alpha_composite(img)
        base = base.convert("RGB").resize((768, 768), Image.LANCZOS)
        _save(base, os.path.join(ASSETS, "backgrounds", name + ".png"))
    return name

GROUPS = {
 "chars":   [(n, s, job_char)   for n, s in CHARS.items()],
 "items":   [(n, s, job_item)   for n, s in ITEMS.items()],
 "weapons": [(n, s, job_weapon) for n, s in WEAPONS.items()],
 "bosses":  [(n, s, job_boss)   for n, s in BOSSES.items()],
 "enemies": [(n, s, job_enemy)  for n, s in ENEMIES.items()],
 "bg":      [(n, s, job_bg)     for n, s in BACKGROUNDS.items()],
}

def main():
    if not KEY:
        _log("no OPENAI_API_KEY"); sys.exit(1)
    args = sys.argv[1:]
    jobs = []
    if not args:
        for g in GROUPS.values(): jobs += g
    else:
        for a in args:
            if a in GROUPS: jobs += GROUPS[a]
            else:
                for g in GROUPS.values():
                    for (n, s, fn) in g:
                        if n == a: jobs.append((n, s, fn))  # exact key only
    workers = int(os.environ.get("GEN_WORKERS", "4"))
    _log(f"generating {len(jobs)} assets with gpt-image-1 (concurrency {workers})...")
    t0 = time.time()
    done = 0
    with ThreadPoolExecutor(max_workers=workers) as ex:
        futs = {ex.submit(fn, n, s): n for (n, s, fn) in jobs}
        for f in as_completed(futs):
            done += 1
            _log(f"[{done}/{len(jobs)}] {futs[f]} done")
    _log(f"ALL DONE in {int(time.time()-t0)}s")

if __name__ == "__main__":
    main()
