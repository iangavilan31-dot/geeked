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

# --- per-entity rigs: seed = shared identity/palette; parts = (name, subject) ---
# `body` = torso+head, NO limbs (limbs attach as separate sprites at the joints).
# `arm_front` = the weapon arm, drawn straight, pointing RIGHT (it rotates to aim).
# `arm_back` = the trailing arm. `leg` = one leg (mirrored in-engine).
RIGS_DEF = {
 "blazed": {
   "seed": ("BLAZED, a burly blissed-out cartoon POTATO brawler: lumpy tan-brown (#C89658) "
            "potato skin, heavy-lidded red stoner eyes, a cocky grin, a single green cannabis "
            "leaf tucked behind the head, a faint warm amber (#FFE066) glow"),
   "parts": [
     ("body",      "the TORSO AND HEAD ONLY (no arms, no legs) of {seed}, front-facing, "
                   "a rounded chunky potato torso with the face on it, flat bottom so legs "
                   "attach below and rounded shoulders so arms attach at the sides"),
     ("arm_front", "a SINGLE chunky brawler ARM of {seed}, tan-brown, a big rounded fist at "
                   "the end, drawn STRAIGHT and HORIZONTAL pointing RIGHT (the weapon arm), "
                   "shoulder joint at the LEFT end"),
     ("arm_back",  "a SINGLE chunky brawler ARM of {seed}, tan-brown, a rounded fist, relaxed "
                   "and slightly bent hanging down, shoulder joint at the TOP end"),
     ("leg",       "a SINGLE short stubby cartoon potato LEG of {seed}, tan-brown, with a small "
                   "sneaker, hip joint at the TOP"),
   ],
 },
 # --- bosses ---------------------------------------------------------------
 "comedown": {
   "seed": ("THE COMEDOWN, a hulking withered grey (#787880) potato-TITAN boss, the crash "
            "after the high: drained washed-out color, heavy sagging cracked form, deep dark "
            "eye-bags, cold sickly green (#4EA054) rim-light, menacing and huge"),
   "parts": [
     ("body",      "the TORSO AND HEAD ONLY (no arms, no legs) of {seed}, a massive cracked "
                   "sagging potato torso with a gaunt exhausted face, front-facing, flat "
                   "bottom for legs, broad shoulders for arms"),
     ("arm_front", "a SINGLE massive heavy ARM of {seed}, grey cracked skin, a huge sagging "
                   "fist, drawn STRAIGHT pointing RIGHT, shoulder joint at the LEFT end"),
     ("arm_back",  "a SINGLE massive heavy ARM of {seed}, grey cracked skin, huge fist, "
                   "hanging low, shoulder joint at the TOP end"),
     ("leg",       "a SINGLE thick stumpy LEG of {seed}, grey cracked potato skin, heavy, "
                   "hip joint at the TOP"),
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

def job_part(entity, seed, part_name, subject):
    prompt = subject.format(seed=seed) + PART_STYLE
    img = _gen(prompt)
    if img:
        _save(_trim(img), os.path.join(RIGS, entity, part_name + ".png"))
    return "%s/%s" % (entity, part_name)

def main():
    if not KEY:
        _log("no OPENAI_API_KEY"); sys.exit(1)
    args = [a.lower() for a in sys.argv[1:]]
    entities = args if args else list(RIGS_DEF.keys())
    jobs = []
    for ent in entities:
        if ent not in RIGS_DEF:
            _log("unknown entity:", ent); continue
        d = RIGS_DEF[ent]
        for (pname, subj) in d["parts"]:
            jobs.append((ent, d["seed"], pname, subj))
    if not jobs:
        _log("no jobs"); sys.exit(1)
    workers = int(os.environ.get("GEN_WORKERS", "4"))
    _log(f"generating {len(jobs)} rig parts with gpt-image-1 (concurrency {workers})...")
    t0 = time.time()
    done = 0
    with ThreadPoolExecutor(max_workers=workers) as ex:
        futs = {ex.submit(job_part, e, s, p, subj): (e, p) for (e, s, p, subj) in jobs}
        for f in as_completed(futs):
            done += 1
            _log(f"[{done}/{len(jobs)}] {futs[f][0]}/{futs[f][1]} done")
    _log(f"ALL DONE in {int(time.time()-t0)}s")

if __name__ == "__main__":
    main()
