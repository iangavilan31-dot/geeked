#!/usr/bin/env python
"""
GEEKED - RIG PART generator (OpenAI gpt-image-1).

Cutout-rig animation needs each character/boss broken into CONSISTENT individual
pixel-art PARTS (body, arms, legs, props) on transparent backgrounds, which Godot
then animates via AnimationPlayer clips (idle bob, run stride, attack swing, phases).
This is the pro / no-flicker path (frame-by-frame AI sheets jitter; rigged parts don't).

Each part shares a per-entity STYLE SEED (same palette + outline + character identity)
so the pieces read as ONE character and connect cleanly at the joints.

Writes to: mods-unpacked/Gavilan-GEEKED/assets/rigs/<entity>/<part>.png

Usage:
  python gen_parts.py blazed          # one entity's full part set
  python gen_parts.py blazed comedown # several
  python gen_parts.py                 # every defined entity

Env: OPENAI_API_KEY must be set. Modeled 1:1 on tools/gen_art.py (same API path).
"""
import os, sys, base64, time, threading
from io import BytesIO
from concurrent.futures import ThreadPoolExecutor, as_completed
import requests
from PIL import Image

KEY = os.environ.get("OPENAI_API_KEY")
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RIGS = os.path.join(ROOT, "mods-unpacked", "Gavilan-GEEKED", "assets", "rigs")
URL = "https://api.openai.com/v1/images/generations"

# Shared contract appended to every part prompt. The key words that keep parts
# consistent + riggable: ONE piece, transparent bg, no shadow, crisp pixels.
PART_STYLE = (" . Brotato video-game CHUNKY PIXEL ART, one thick dark outline (#181E16), "
    "saturated flat colors with soft cel shading, crisp hard pixels with no anti-aliasing, "
    "fully TRANSPARENT background, no text, no watermark, no ground shadow, no border, "
    "the single named piece ONLY centered in frame — nothing else, no other body parts.")

# --- per-entity rigs -----------------------------------------------------------
# LESSON (slice 1): injecting the full character identity into a LIMB prompt makes
# gpt-image-1 draw the whole character again. So `body` uses the full identity `seed`
# (torso+head reads great that way), but limbs use only `limb` = a bare material/color
# string + HARD negatives, so the model emits a clean disembodied limb that still
# color-matches the body.
#   body      = torso+head, NO limbs (limbs attach as separate sprites at the joints)
#   arm_front = weapon arm, drawn straight pointing RIGHT (rotates in-engine to aim)
#   arm_back  = trailing arm.   leg = one leg (mirrored in-engine).
LIMB_NEG = (", a DISEMBODIED limb ONLY on empty transparent space — absolutely NO body, "
    "NO torso, NO face, NO eyes, NO head, NO other limbs, just the single limb shape")

RIGS_DEF = {
 "blazed": {
   "seed": ("BLAZED, a burly blissed-out cartoon POTATO brawler: lumpy tan-brown (#C89658) "
            "potato skin, heavy-lidded red stoner eyes, a cocky grin, a single green cannabis "
            "leaf tucked behind the head, a faint warm amber (#FFE066) glow"),
   "limb": "chunky tan-brown (#C89658) cartoon potato-skin, thick dark (#181E16) outline",
   "parts": [
     ("body",      "SEED:the TORSO AND HEAD ONLY (no arms, no legs) of {seed}, front-facing, "
                   "a rounded chunky potato torso with the face on it, flat bottom so legs "
                   "attach below and rounded shoulders so arms attach at the sides"),
     ("arm_front", "LIMB:a cartoon character ARM piece, {limb}, a bent forearm ending in a "
                   "closed round fist, held out to the side as a game sprite" + LIMB_NEG),
     ("arm_back",  "LIMB:a single stubby {limb} ARM with a rounded fist, relaxed and slightly "
                   "bent hanging downward" + LIMB_NEG),
     ("leg",       "LIMB:a single short stubby {limb} LEG ending in a small sneaker, standing "
                   "upright" + LIMB_NEG),
   ],
 },
 # --- bosses ---------------------------------------------------------------
 "comedown": {
   "seed": ("THE COMEDOWN, a hulking withered grey (#787880) potato-TITAN boss, the crash "
            "after the high: drained washed-out color, heavy sagging cracked form, deep dark "
            "eye-bags, cold sickly green (#4EA054) rim-light, menacing and huge"),
   "limb": "massive heavy grey (#787880) cracked potato-skin, thick dark (#181E16) outline",
   "parts": [
     ("body",      "SEED:the TORSO AND HEAD ONLY (no arms, no legs) of {seed}, a massive cracked "
                   "sagging potato torso with a gaunt exhausted face, front-facing, flat "
                   "bottom for legs, broad shoulders for arms"),
     ("arm_front", "LIMB:a massive cartoon character ARM piece, {limb}, a heavy forearm ending "
                   "in a huge sagging closed fist, held out to the side as a game sprite" + LIMB_NEG),
     ("arm_back",  "LIMB:a single massive {limb} ARM with a huge fist, hanging low" + LIMB_NEG),
     ("leg",       "LIMB:a single thick stumpy {limb} LEG, heavy and squat" + LIMB_NEG),
   ],
 },
}

_print_lock = threading.Lock()
def _log(*a):
    with _print_lock:
        print(*a, flush=True)

def _gen(prompt, size="1024x1024", quality="low", tries=4):
    for i in range(tries):
        try:
            r = requests.post(URL,
                headers={"Authorization": f"Bearer {KEY}"},
                json={"model": "gpt-image-1", "prompt": prompt, "size": size,
                      "background": "transparent", "quality": quality, "n": 1},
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

def _trim(img):
    bb = img.getbbox()
    return img.crop(bb) if bb else img

def _save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    _log("  wrote", os.path.relpath(path, ROOT))

def job_part(entity, seed, limb, part_name, subject):
    # Prefix routes the template: SEED: uses full character identity (body/head),
    # LIMB: uses only the bare material string so the model draws a disembodied limb.
    if subject.startswith("LIMB:"):
        prompt = subject[len("LIMB:"):].format(limb=limb) + PART_STYLE
    else:
        prompt = subject[len("SEED:"):].format(seed=seed) + PART_STYLE
    img = _gen(prompt)
    if img:
        _save(_trim(img), os.path.join(RIGS, entity, part_name + ".png"))
    return "%s/%s" % (entity, part_name)

def main():
    if not KEY:
        _log("no OPENAI_API_KEY"); sys.exit(1)
    # accepts "entity" (all parts) or "entity:part1,part2" (only those parts)
    specs = [a.lower() for a in sys.argv[1:]] or list(RIGS_DEF.keys())
    jobs = []
    for spec in specs:
        ent, _, plist = spec.partition(":")
        want = set(plist.split(",")) if plist else None
        if ent not in RIGS_DEF:
            _log("unknown entity:", ent); continue
        d = RIGS_DEF[ent]
        for (pname, subj) in d["parts"]:
            if want is not None and pname not in want:
                continue
            jobs.append((ent, d["seed"], d.get("limb", ""), pname, subj))
    if not jobs:
        _log("no jobs"); sys.exit(1)
    workers = int(os.environ.get("GEN_WORKERS", "4"))
    _log(f"generating {len(jobs)} rig parts with gpt-image-1 (concurrency {workers})...")
    t0 = time.time()
    done = 0
    with ThreadPoolExecutor(max_workers=workers) as ex:
        futs = {ex.submit(job_part, e, s, lm, p, subj): (e, p) for (e, s, lm, p, subj) in jobs}
        for f in as_completed(futs):
            done += 1
            _log(f"[{done}/{len(jobs)}] {futs[f][0]}/{futs[f][1]} done")
    _log(f"ALL DONE in {int(time.time()-t0)}s")

if __name__ == "__main__":
    main()
