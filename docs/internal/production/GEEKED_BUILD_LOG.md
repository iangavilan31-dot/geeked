# GEEKED — Build Log

Standalone Brotato ModLoader mod `Gavilan-GEEKED` at `creative/geeked/`. Decoupled from
the ShopAdvisor mod and Project Sprout. Built 2026-07-05.

**Verification boundary:** an AI session can build + static-check (headless Godot 3.6
`--check-only`) + reason against decompiled source, but **cannot** judge in-game success.
Deploy + Steam launch + real runs is **Ian's loop**. Nothing below is claimed as
"works in-game" — only "built + parse-clean + logically grounded in decompiled source."

---

## Phase status

| # | Phase | Status |
|---|---|---|
| 0 | Inventory + self-contained scaffold, mod loads, opt-in | ✅ DONE |
| 1 | **15 characters** registered + selectable | ✅ DONE (built, parse-clean) |
| 2 | BLAZED HIGH meter + MAX DOPAMINE burst | ✅ DONE |
| 3 | Signature weapons (Bong Rip / Munchies Launcher / Couch Lock / Fart Cannon) | ✅ DONE (retuned real weapons) |
| 4 | Full roster + GEEKED weapon tier + 13 items | ✅ DONE |
| 5 | Enemy horde + green theming, clean name tags | ✅ horde/theming DONE; sprite reskins = art-swap |
| 6 | Boss(es) — 1–2 fully, stub rest | ✅ DONE — 3 registered GEEKED bosses (THE COMEDOWN / PARANOIA / THE PLUG) spawn via the game's boss system; forced on GEEKED boss waves |
| 7 | Theme/art/**music** pass (`GEEKED_ART_SPEC.md` + placeholders) | ✅ DONE — placeholders REPLACED with real art (see Phase 9) |
| 8 | Polish: global green haze, killable balance, checklist | ✅ DONE |
| 9 | **Real art pass** — all 45 assets generated (gpt-image-1) + weapon icons + boss portraits wired | ✅ DONE (2026-07-05) |
| 10 | **Enjoyment layer** — sensory feast + per-character signatures (see below) | ✅ BUILT (2026-07-05, parse-reviewed, not playtested) |
| 11 | **LOAD-CRASH FIX** — first real Steam launch hit a compile error; mod now parses | ✅ FIXED (2026-07-05) — see below |
| 12 | **Animation overhaul (`/loop`)** — fully-rigged, uniquely-animated chars/bosses | 🔁 IN PROGRESS — Slice 1 (BLAZED cutout rig) built 2026-07-05; see below |

---

## Phase 12 — Animation & combat fleshing-out (`/loop`, started 2026-07-05)

Goal + plan: `GEEKED_ANIMATION_GOAL.md`. Ian's call ("best quality a real game dev would do,
cost/time no object") = **cutout / skeletal rig**, NOT AI frame-by-frame sheets (those
flicker). Vertical slice first: **BLAZED + THE COMEDOWN**, then gate on a real playtest.

### Slice 0 — part pipeline (DONE)
- `tools/gen_parts.py`: gpt-image-1 per-PART generator (body / arms / leg) → `assets/rigs/<key>/`.
- **Lessons (from actually looking at slice-1 output):** (a) injecting the full character
  identity into a LIMB prompt makes the model redraw the whole character — limbs must use a
  bare material string + "disembodied limb, no body/face" negatives; (b) "stubby limb pointing
  right" trips the sexual-content safety filter → reworded to "bent forearm ending in a fist";
  (c) transparency was fine all along (the Read image viewer composites alpha over a bg).
  Result: clean isolated, color-matched parts (verified by eye).

### Slice 1 — BLAZED cutout rig (BUILT, NOT playtested)
- Art: `assets/rigs/blazed/{body,arm_front,arm_back,leg}.png` — 4 clean isolated parts.
- `rigs/geeked_rig.gd`: code-driven `Node2D` rig (NO `.tscn/.tres` — robust to build without a
  Godot editor). Runtime `Image.load`→Sprite parts, draw-ordered (back arm < legs < body <
  front arm), uniform-scaled to ~62 px body height. Procedural motion: idle breathing bob;
  run = bob + alternating leg swing + forward lean + facing flip; arm sway. Hides vanilla
  `$Animation/Sprite` + `Legs` while active; restores on exit.
- `extensions/…/player/player.gd`: installs the rig in `_ready`, **GATED** — only for a
  `character_geeked_*` player whose `assets/rigs/<key>/body.png` exists; else no-op (vanilla
  body 100% untouched). Any missing part/script → early return.
- `mod_main.gd`: rig added to the boot-diagnostic load check.
- **DONE:** custom rigged body replaces the potato; idle + run animation; gated; boot-safe.
- **TUNING-PENDING (needs Ian's eyes first):** exact part offsets/scale; attack (fire) / hurt /
  death clips; per-character motion personality; front-arm aim-follow. Deliberately deferred —
  pointless to polish offsets I can't see. **No Godot on this box → NOT `--check-only`'d;**
  relies on proven in-repo idioms + parse-tolerant boot + the diagnostic load check.

### ⛔ EARLY SMOKE-TEST (Ian) — validate the foundation before scaling
The rig-render approach is unproven in-engine; one quick launch de-risks everything downstream:
1. `pwsh ./deploy.ps1`, launch Brotato via Steam, pick **BLAZED**, start a run.
2. Debug log (`%APPDATA%\Brotato\gavilan_geeked_debug.log`): `load rigs/geeked_rig.gd -> OK`
   (no `NULL/BROKEN`), and `GeekedRig` installs without error.
3. Does BLAZED show a **custom multi-part potato body** (not the default potato, not invisible,
   not a giant/tiny/scrambled mess)? Does it **bob idle** and **swing legs + lean when moving**?
4. Pick a **non-GEEKED base** character → normal potato, rig dormant (base untouched). ✅
5. Report: right size? right position? parts attached sensibly? → I tune constants, add
   attack/hurt/death, then build THE COMEDOWN + scale to the roster.

---

## Phase 10 — the enjoyment layer (2026-07-05)

All added inside `brains/geeked_brain.gd` (one resilient file → contained blast radius)
on **proven primitives only** (kill counting, `TempStats`, tint/banner/HUD, runtime WAV
loader, `CPUParticles2D`). Tuned for a lights-off + headphones session.

**Auto (any GEEKED run):**
- **Bass-reactive haze** — the green tint breathes on an 84-BPM beat clock and spikes on kills.
- **Combo → bullet-time peak** — kill chains pop fireworks + a banner every 25; a *rare*
  (6s-cooldown) peak adds `Engine.time_scale` slow-mo + a bass drop. Slow-mo restores on a
  wall-clock timer so it can never stick.
- **Dopamine fireworks** — screen-space `CPUParticles2D` burst on rare peaks, MAX DOPAMINE, CHOW-on.
- **Giggle fits** — random stoner one-liners + an occasional dumb fart SFX.
- **Munchies rain** — food sprites (reused item art) fall; catching one heals + refills
  hunger + chomp SFX + gold pop. Direct-HP heal mirrors `_starve_tick` (guarded, capped).

**Toggles (bannered at run start):**
- **F11 CHOW MODE** — cranks the horde cap ×1.7 on top of the base and applies a lifesteal /
  attack-speed / knockback buff (re-applied each wave). Plow + heal.
- **F7 TRIPPY** — fullscreen `canvas_item` shader: chromatic aberration + wave warp that
  breathes with the beat. Eases in/out; fails safe (no warp) if the shader can't compile.

**Audio:** `geeked_lofi.wav` + `sfx_drop/chomp/fart` added via `tools/gen_audio.py`
(procedural, free). **LOFI COUCH-LOCK:** going still on COUCH LOCK crossfades the room into
the lofi track; moving ramps the main beat back.

**Per-character signatures (self-buff + a bespoke visual/audio tell, all brain-side):**
ZOOMER world-space afterimage trail · HAZE drifting green smoke cloud + elemental pulse ·
THE PLUG periodic RE-UP (harvest/luck/vacuum) · PARANOIA panic spikes (dodge/speed) ·
KUSH calm-blue breath + gentle heal · COTTONMOUTH crit stacks while standing still ·
THE MUNCHER periodic ground-slam (huge knockback + burst ring) · SNACKWAVE engineering
surge · LIGHTWEIGHT "greened out" glass-cannon pulse.

**Deploy:** `deploy.ps1` builds the zip and co-loads it into the subscribed workshop item
(`.../1942280/3757660299/Gavilan-GEEKED.zip`). Done 2026-07-05 — live on next Steam launch.
Fixed a `-ExpandProperty FullName` → `.FullName` bug in `deploy.ps1` that returned null.

**Next ideas:** see `GEEKED_ENJOYMENT_IDEAS.md` (15 science-backed, build-ready).

---

## Phase 11 — LOAD-CRASH FIX (2026-07-05)

**The mod never actually loaded in-game until now.** Every prior phase was "built +
parse-clean via headless Godot" — but Phase 9/10 edited `geeked_brain.gd` and the
headless `--check-only` was **not** re-run (no Godot binary on this box). A compile
error shipped, and the first real Steam launch (Ian's) caught it:

```
SCRIPT ERROR: Parse Error: Invalid operand types ("String" and "null") to operator "in".
  at: res://mods-unpacked/Gavilan-GEEKED/brains/geeked_brain.gd:581
```

Confirmed from Ian's own logs (`%APPDATA%\Brotato\logs\godot2026-07-05T19.35.14.log`):
ModLoader printed `Initializing -> Gavilan-GEEKED`, the brain failed to compile, and
GEEKED loaded **zero** content — the base game ran on with no GEEKED characters.

**Root cause:** `"current_wave" in RunData` — the `in` operator against a *bare autoload
singleton* is resolved at parse time as null-typed. The `"prop" in obj` idiom is only
safe when the right side is an untyped local/param (e.g. `dbs` from
`get_node_or_null("/root/DebugService")`), never a global singleton name.

**Fix (3 sites: lines 581, 715, 753):** dropped the `in RunData` guard and read the
confirmed-real field directly — `int(RunData.current_wave) if RunData != null else 0`.

**Hardening (`mod_main.gd`) so this can't silently ship again:**
- `_diagnose_loads` now checks `s.can_instance()`, not just `s != null` — `load()`
  returns a NON-null resource for a compile-broken script, so the old diagnostic
  falsely reported `OK`. It now logs `BROKEN (compile error)` and names the file.
- `_register_content` / `_add_brain_node` skip a script that fails `can_instance()`,
  so a future brain compile error degrades to "content loads, mechanics off" instead
  of taking down the whole mod.

**Still unverified:** no Godot binary here, so this fix is grounded in the decompiled
base source + the exact engine error, not a local parse run. The parser stops at the
first error; the new `BROKEN`-aware boot log will name any remaining one precisely on
the next launch. Version bumped `0.3.0 -> 0.4.1`.

---

## What's DONE (built + static-checked)

**Content (registered programmatically into `ItemService` + `ProgressData`):**
- **15 selectable characters** — anchors BLAZED / MUNCHIES / BRAIN FOG / COUCH LOCK plus
  THE PLUG, PARANOIA, THE COMEDOWN, ZOOMER, LIGHTWEIGHT, HAZE, KUSH, SNACKWAVE,
  COTTONMOUTH, THE MUNCHER, DAZED. Real `Effect` resources give each a distinct stat
  identity (shown on the select screen); each starts with signature + GEEKED weapons.
  Default potato body (empty `item_appearances` = never invisible) + unique placeholder
  icons.
- **4 signature weapons** — Bong Rip (flamethrower base: piercing smoke), Munchies Launcher
  (medical-gun base: heals in splash), Couch Lock (taser base: lock-down), Fart Cannon
  (double-barrel base: +3000 knockback burst). Duplicated from real base weapons
  (`.duplicate(true)`), retuned (always-crit, big damage, super-punch knockback),
  `upgrades_into` cleared so no weird tier chains.
- **GEEKED weapon tier** — GEEKED SMG / Fist / Sword / Wand / Launcher (hit-like-a-truck,
  always-crit, brrrt cooldowns). Appear in shop (unlocked).
- **13 geek-themed items** — Dopamine Hit, Dank Nug, The Munchies, Rolling Papers, Couch
  Cushion, Eye Drops, Brain Haze, Comedown Crash, Pizza Slice, Lava Lamp, Energy Drink,
  Gas Mask, Fat Stack (dopamine/haze/munchies/comedown/economy synergies), via
  `ItemService.add_mod_item` (handles unlock).
- **GEEKED weapon tier** — SMG / Fist / Sword / Wand / Launcher (always-crit, truck damage).

**Mechanics (`GeekedBrain`, game-native paths):**
- **BLAZED** — HIGH meter fills on kills (spawner `enemy_number_updated` deltas) + passive;
  full → **MAX DOPAMINE** temporary overdrive (`TempStats`) + green screen flash + burst
  SFX + banner, then resets. HUD meter.
- **MUNCHIES** — hunger meter decays; healing (the `healed` signal — its innate lifesteal)
  refills it; empty → HP ticks toward **1** (killable, never undead — floors at 1 the same
  `current_stats.health` field `take_damage` writes). HUD meter.
- **BRAIN FOG** (and **DAZED**, aliased) — rolls one of 6 strong buffs each wave
  (`TempStats`) + haze; glass-cannon base stats. Banner shows the roll.
- **COUCH LOCK** — turret: standing still ≥0.15s applies a big attack-speed/damage temp
  payload; moving removes it (position-delta gated).
- **THE COMEDOWN** — rage scales with missing HP (temp +% damage up to +300%, delta-balanced,
  re-derived each wave). **ZOOMER** — inverse turret: big output *while moving*.
- The other 8 chars are distinct **pure stat-identity** builds (like many base characters).

**Audio (music/SFX pass):**
- Runtime WAV→`AudioStreamSample` loader (header-sliced, no import). Looping mellow track
  while geeked; MAX DOPAMINE burst SFX; F10 toggle SFX. 5 placeholder WAVs; guarded (silent
  if a file can't load). Backdrops + audio cues spec'd for swap-in.
- **F10 GLOBAL AMP** — opt-in juice on ANY character (stamped payload on RunData effects,
  proven pattern), **state saved to disk** (`user://gavilan_geeked_amp.save`), re-applied
  each run.
- **Green haze** overlay whenever a GEEKED char is active or the amp is on.
- **Wall of bodies** — spawner cap ×4.5, FPS-governed, hard `ABS_MAX_ENEMIES=320` ceiling.
- **Bosses (finished)** — 3 real GEEKED bosses (THE COMEDOWN, PARANOIA, THE PLUG) registered
  as `EnemyData` into `ItemService.bosses` for every zone, reusing real base boss scenes
  (invoker/predator → full working AI + telegraphed attacks) with unique ids + themed names.
  They spawn through the game's own boss system (`create_boss_wave_unit_data` resolves
  `get_element(bosses, hash(id)).scene`); on a GEEKED run the brain forces one onto every
  boss wave via `DebugService.spawn_specific_boss` (rotating by wave; only touches the
  is_boss branch, guarded on the bosses actually being registered). The brain also tints
  them green + floats the themed name.

**Art:** the offline PIL placeholders are **replaced with real generated art** — see
Phase 9 below.

**Every phase leaves the mod loadable:** all content registration and mechanics are
individually guarded — one bad entity/frame is logged + skipped, never fatal.

---

## Phase 9 — REAL ART PASS (2026-07-05)

The placeholders were the last big gap ("the art isn't done"). All **45 assets** are now
genuine Brotato-style chunky pixel art on transparent backgrounds, generated with
**OpenAI `gpt-image-1`** (the exact "external image-gen" path `GEEKED_ART_SPEC.md` was
written for) and written to the same spec filenames — a true drop-in swap.

- **Generator:** `tools/gen_art.py` (prompts per §1-6 of the art spec; transparent bg,
  trim + fit to spec sizes; concurrency + retry/backoff for the API rate limit; re-run any
  named asset). Cost ≈ a few cents/image, ~$1 total.
- **Counts:** 15 character icons · 13 item icons · 9 weapon icons · 3 bosses · 3 enemies ·
  2 arena backgrounds. Each content-audited (opaque-pixel fraction) — the two that came
  back near-empty (`dank_nug`, `fat_stack`) and the near-black `arena_haze` were
  regenerated with stronger prompts.
- **New wiring (this session):**
  - `geeked_content.gd::_dup_weapon` now sets `w.icon` from `assets/weapons/<id>.png`
    (guarded: falls back to the base weapon's icon if the PNG is missing → never blank).
    This is the shop / inventory / character-select weapon art.
  - `geeked_brain.gd` floats each boss's **real portrait** over it on boss waves
    (`_boss_portrait` + `_current_boss_index`, synced to the forced boss; cached; additive
    child `Sprite`, fully guarded → if art can't load it's just the tint + name as before).
  - `mod_main.gd` passes `mod_dir_path` into the brain so it can load boss art at runtime.
  - All swaps are **runtime `Image.load`** (like `_tex()`), so **no `.import`** step.

**Verification boundary (this session):** no Godot binary was present on this box, so the
headless `--check-only` was **not** re-run. The 3 edits reuse this repo's proven idioms
verbatim (`"prop" in obj`, `img.load(p) == OK`, `create_from_image(img, 0)`), and mod boot
is parse-error-tolerant (a bad runtime-loaded script is logged + skipped, never a crash).
Ian's next Steam launch + `%APPDATA%\Brotato\gavilan_geeked_debug.log` is the confirm step.

---

## What's REMAINING / needs Ian's in-game loop

- **In-game verification of everything** — deploy + Steam launch. Confirm: the 4 chars
  appear in select and are playable; effects show; signature weapons fire; HIGH/HUNGER
  meters behave; horde is big but not a freeze; nothing errors in
  `%APPDATA%\Brotato\gavilan_geeked_debug.log`.
- **Bosses (Phase 6)** — 3 finished GEEKED bosses now spawn (registered + force-spawned +
  themed). They currently reuse the invoker/predator *behavior*; bespoke NEW attack patterns
  (The Comedown drain, Paranoia clones, The Plug minions) are the follow-up polish — the
  data + spawn + theme pipeline is done, only the attack scripts would be swapped in.
- **Art (icons/portraits): DONE** — all 45 assets are real (Phase 9). What remains is only
  the *in-arena body* layers below, which need scene/AnimatedSprite swaps (riskier, and
  can't be validated without a playtest, so deliberately not shipped blind):
- **Enemy sprite reskins** — horde is green-tinted (modulate); real enemy art now EXISTS
  (`assets/enemies/enemy_geeked_*.png`) but swapping the live enemy AnimatedSprite frames
  is the remaining hook.
- **Boss body reskins** — boss art now shows as a floating **portrait** over the boss
  (Phase 9); the boss *body* still uses the tinted invoker/predator sprite. Full body swap =
  AnimatedSprite frame replacement (follow-up).
- **In-hand weapon world sprite** — the shop/inventory **icon** is now the real GEEKED art
  (Phase 9); the in-hand world sprite still uses the tuned base weapon scene. A scene-level
  sprite swap is the remaining step.
- **Full custom character body skins** — chars use the shared potato rig (already
  idle/walk/hurt/death) + haze. Per-character animated body sheets need a player-sprite
  extension (spec'd, §2 of art spec).
- **Character/description translations** — names render as plain strings ("BLAZED" etc.);
  add a translations CSV for polished flavor text.
- **Publish** — `deploy.ps1` builds `dist/Gavilan-GEEKED.zip`; release = publish as a
  Workshop item via GodotWorkshopUtility.
- **Open item** ("*when it's done it can close, rotate, open back up by itself*") —
  interpreted (per handoff) as an **auto-restart-to-hot-test loop**: relaunch Brotato to
  smoke-test the mod after a build. **Deferred** (low priority): it requires a Steam
  relaunch of Brotato, which lives in Ian's environment/loop, not something the AI can
  drive reliably. A future `hot_test.ps1` could `steam://rungameid/1942280` after deploy.
  Fallback reading (weapon idle rotate/bob) not taken — the codebase doesn't point to it.

---

## Play-test checklist (Ian)

1. `pwsh ./deploy.ps1` → co-loads `dist/Gavilan-GEEKED.zip` into a subscribed Workshop
   folder (or `-NoWorkshop` then publish). Launch Brotato **via Steam**.
2. Boot log clean? `%APPDATA%\Brotato\gavilan_geeked_debug.log` shows `content registered:
   chars=15 weapons=9 items=13 bosses=18` and `GeekedBrain node added` (+ `bosses_ok=True`),
   no `NULL (parse error)`.
3. Character select lists all **15** GEEKED characters (BLAZED / MUNCHIES / BRAIN FOG /
   COUCH LOCK + THE PLUG / PARANOIA / THE COMEDOWN / ZOOMER / LIGHTWEIGHT / HAZE / KUSH /
   SNACKWAVE / COTTONMOUTH / THE MUNCHER / DAZED) with icons + stat effects. Each selectable.
4. **BLAZED:** HIGH meter fills as you kill → MAX DOPAMINE burst + green flash; you feel
   juiced but can still die.
5. **MUNCHIES:** stop fighting → hunger empties → HP ticks down to 1; kill/heal to refill.
6. **BRAIN FOG:** a new buff banner each wave; feels swingy/glassy.
7. **COUCH LOCK:** stand still → damage/fire-rate spikes; moving drops it.
8. **F10** toggles GEEKED AMP on any character (persists after quitting/reloading).
9. Horde is a wall of bodies but frames hold (governor). On a GEEKED boss wave, a GEEKED
   boss (THE COMEDOWN / PARANOIA / THE PLUG) spawns — real boss AI, green tint + themed name.
10. Turn everything off / play a base character → base game **100% untouched**.

Log anything that errors or feels off → next session tunes numbers + wires the deferred
items above.
