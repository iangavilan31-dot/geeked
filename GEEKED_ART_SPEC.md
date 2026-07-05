# GEEKED — Art Spec (image-gen ready)

> ✅ **STATUS (2026-07-05): FULFILLED.** All 45 assets have been generated for real with
> OpenAI `gpt-image-1` via `tools/gen_art.py` and written to the spec paths below. The
> PIL placeholders are gone. Re-run any asset with `python tools/gen_art.py <name>`.
> This spec is kept as the prompt/size/wiring reference and swap procedure.

Art is generated **externally** (ChatGPT / image-gen). This spec makes every asset
**droppable and swappable**: generate to the exact filename + size below and it
replaces the placeholder with **zero code changes**. Placeholders (offline PIL) already
ship so the mod is playable now.

---

## 0. Fixed constraints (apply to EVERY prompt)

> **Style:** Brotato video-game art — bold **CHUNKY pixel art**, thick dark outline
> (`#181E16`), saturated flat colors with soft cel shading, clean readable silhouette,
> centered, object fills the frame. **No text, no watermark, no ground shadow, single
> subject, fully TRANSPARENT background.** Crisp hard pixels, no anti-aliasing haze.
>
> **GEEKED theme:** a hazy **weed-green** glow, faint wisps of green smoke, glossy
> stoner-green highlights — psychedelic but still cohesive with base Brotato.

### The GEEKED palette (use these hexes so everything matches)
| Role | Hex |
|---|---|
| Haze Green (primary glow / UI "on") | `#A7F070` |
| Weed Green (bodies, smoke) | `#78D25A` |
| Deep Green (shadow) | `#2E5C26` |
| Smoke Grey-Green | `#6E8A5E` |
| Dopamine Amber (BLAZED/energy accent) | `#FFE066` |
| Munchie Tan (food) | `#D6A054` |
| Fog Purple (BRAIN FOG accent) | `#966EC8` |
| Couch Slate (COUCH LOCK accent) | `#607896` |
| Outline Ink (all outlines) | `#181E16` |

**Generation recipe:** generate a large square (e.g. 1024²) on transparent bg → trim →
**nearest-neighbour** downscale to the target dimensions below → export PNG (RGBA).

---

## 1. Character select icons  — REQUIRED, wired now

- **Folder / filename:** `mods-unpacked/Gavilan-GEEKED/assets/characters/<name>_icon.png`
- **Names:** `blazed`, `munchies`, `brainfog`, `couchlock`
- **Size:** 128×128 (placeholder). Match base-game char icons if you have them; 124–160²
  square is fine — the UI scales it.
- **Frames:** 1 (static portrait). Loaded at runtime by `geeked_content.gd::_tex()`;
  **no `.import` needed** — drop the PNG and relaunch.

| name | subject prompt (append §0 constraints) |
|---|---|
| `blazed` | a burly, blissed-out potato brawler, heavy-lidded red eyes, a single green leaf tucked behind, faint amber `#FFE066` energy aura, cocky grin |
| `munchies` | a round happy potato hugging a dripping green-tinted burger, cheeks full, crumbs, tan `#D6A054` tones |
| `brainfog` | a spaced-out potato wizard, swirling `#966EC8` fog for a face, hollow glowing eyes, wisps of green smoke |
| `couchlock` | a heavy slate-blue `#607896` potato sunk into a couch cushion, droopy eyes, immovable, tiny green haze |
| `the_plug` | a slick green potato dealer, gold chains, fanning a wad of cash, sly grin, `#5ABE5A` |
| `paranoia` | a wide-eyed jittery violet `#966EC8` potato, darting pupils, faint motion afterimages, cold sweat |
| `comedown` | a drained grey `#787880` potato, heavy eye-bags, slumped, the color washed out — post-high crash |
| `zoomer` | a cyan `#5AD2DC` potato mid-sprint, motion streaks, wind-swept, hyper wide grin |
| `lightweight` | a pale, almost translucent fragile potato, wobbly, tiny, one puff away from tipping over |
| `haze` | a deep-green `#4EA054` potato wreathed in thick swirling smoke, half-hidden, glowing eyes |
| `kush` | a serene green potato in a lotus pose, eyes closed, a single leaf halo, zen calm `#6EB460` |
| `snackwave` | an orange `#E69646` engineer potato with a tiny turret pal, goggles, snack-crumb bandolier |
| `cottonmouth` | a dry tan `#C8B482` cowboy-ish potato, parched, squinting, a single ranged sidearm |
| `muncher` | a HUGE green potato-titan, tiny angry eyes, mouth full, dwarfs the frame |
| `dazed` | a magenta `#C864BE` spiral-eyed potato, wobbling, stars circling its head |

## 2. Character body skins (OPTIONAL — advanced, not required tonight)

Characters currently use Brotato's **shared player rig** (which already has
idle/walk/hurt/death), tinted by the green haze — they are fully playable. For a custom
per-character body:

- **Appearance overlay path (simplest):** provide facial overlays like base chars do
  (`*_eyes_appearance` / `*_mouth_appearance`), 1 frame each, ~64² — these composite onto
  the potato body. Wire into the character's `item_appearances` in `geeked_content.gd`.
- **Full custom skin (hardest):** a horizontal **sprite sheet**, target body ~**48×48**
  per frame, columns × rows = **frames × 1**, frame order **idle(1) · walk(2) · hurt(1)
  · death(1)** = 5 frames. This needs a player-sprite extension to swap the AnimatedSprite
  frames when the GEEKED character is active (a follow-up task; hook noted in the build log).

## 3. Signature + GEEKED-tier weapons

Weapons are **functional now** on their retuned base sprites. Real art swaps the sprite.

- **Folder / filename:** `assets/weapons/<weapon_my_id>.png` (e.g.
  `weapon_geeked_bong_rip.png`). Match the **base weapon's sprite dimensions** so the
  hand/muzzle anchor lines up.
- **Frames:** 1 (Brotato weapons are static sprites; muzzle points **RIGHT**).
- **Swap wiring:** set the duplicated `WeaponData`'s sprite in `geeked_content.gd::_dup_weapon`
  (assign `w.sprite`/scene sprite from `_tex(...)`), once real sheets exist — TODO noted.

| my_id | base dims (px) | subject prompt |
|---|---|---|
| `weapon_geeked_bong_rip` (flamethrower) | ~150×75 | a glass bong/water-pipe hand-cannon, bubbling green chamber, brass fittings, wide smoking muzzle right |
| `weapon_geeked_munchies_launcher` (medical gun) | ~120×60 | a fat food-launcher packed with chips/pizza/gummies, green haze curling, muzzle right |
| `weapon_geeked_couch_lock` (taser) | ~110×55 | a mellow ray-emitter dripping slow green ooze, lazy coils, muzzle right |
| `weapon_geeked_wand` | ~90×40 | a gnarled wand topped with a glowing green bud |
| `weapon_geeked_smg` | ~110×50 | a compact SMG wrapped in green grip-tape, smoke wisps |
| `weapon_geeked_fist` | ~60×60 | a chunky green-knuckled brass fist |
| `weapon_geeked_sword` | ~120×40 | a jade-green blade with a hazy edge |
| `weapon_geeked_launcher` | ~140×60 | a stubby green rocket tube, snack-shaped warhead |

## 4. Enemy reskins (horde theme)

Currently themed by **green `modulate`** on the live horde (reads on-theme immediately).
Real reskins swap the enemy sprite sheet.

- **Folder / filename:** `assets/enemies/<enemy_id>.png`
- **Size / frames:** match the base enemy — typically a horizontal sheet, ~24–48² per
  frame, **walk cycle 2–4 frames**. Base-game-style name tags only (no meme names).

| theme id | subject prompt |
|---|---|
| `enemy_geeked_spore` | a small angry green spore-blob mob, bouncing, faint smoke |
| `enemy_geeked_smoker` | a wispy smoke-ghost mob, translucent green |
| `enemy_geeked_muncher` | a chomping snack-monster mob, tan+green |

## 5. Bosses — geek-themed

Ship at least 1–2; theme via green tint + buffed stats + a themed name over the boss
(implemented, best-effort). Real boss art = a large sprite sheet.

- **Folder / filename:** `assets/enemies/boss_<name>.png`
- **Size / frames:** large (~96–128²/frame), sheet: **idle(2) · attack(2) · hurt(1)**.

| name | subject prompt |
|---|---|
| `boss_the_comedown` | a hulking grey withering potato-titan, drained color, heavy sagging form, cold green rim-light — the crash after the high |
| `boss_paranoia` | a twitchy many-eyed green shade, jittering afterimages, darting pupils |
| `boss_the_plug` | a slick neon-green dealer-golem draped in glowing baggies, gold chains |

---

## 6. Backgrounds / arena backdrops

Two placeholders ship (`assets/backgrounds/arena_haze.png`, `arena_couch.png`, 768²).
They are art-only for now (live arena-background swap is a follow-up hook — set the
zone's background texture from an extension). Prompts:

| name | subject prompt |
|---|---|
| `arena_haze` | a top-down Brotato arena floor drenched in weed-green haze, faint checker tiles, drifting smoke, glowing spore motes, seamless-tileable |
| `arena_couch` | a top-down arena that's a giant living-room rug + couch edges, lava-lamp glow, purple `#966EC8` + green haze, cozy stoner den |

- **Tileable** if possible (arena scrolls). Keep contrast LOW so entities read on top.

## 7. Audio / music cues

Five placeholder WAVs ship (`assets/audio/*.wav`, 22050 Hz / 16-bit / mono) and are
runtime-loaded (header-sliced → `AudioStreamSample`, no import). Replace with same
filenames. Music plays while a GEEKED char is active or the F10 amp is on.

| file | cue | brief (for a composer / gen tool) |
|---|---|---|
| `geeked_loop.wav` | background loop | mellow lo-fi stoner hip-hop, ~84 BPM, wobbly sub-bass, lazy square-lead arpeggio, dusty hats; **seamless loop**, ~4–8 s |
| `sfx_burst.wav` | MAX DOPAMINE burst | euphoric rising sweep + airy whoosh, ~0.5 s, big and bright |
| `sfx_toggle.wav` | F10 amp on/off | short two-tone confirm blip, ~0.15 s |
| `sfx_level.wav` | level-up | happy ascending 4-note arpeggio, ~0.4 s |
| `sfx_hit.wav` | impact | soft thok/click, ~0.08 s |

## 8. UI reskin

Native-feeling GEEKED UI already in code: green haze overlay, HIGH/HUNGER HUD meters
(green→amber/red), MAX DOPAMINE + BRAIN FOG banners in the base outline font, green
`#A7F070` accents. For a deeper reskin, swap the placeholder icons above and (optional)
recolor menu accents to the palette — keep base-game tags (no meme name tags).

## 9. Swap procedure (zero code)

1. Generate the asset per the prompt + §0 constraints.
2. Save to the **exact path + filename** above (RGBA PNG, transparent bg).
3. Relaunch Brotato via Steam. Icons/items load at runtime (`_tex()` fallback →
   real PNG) — **no `.import` step**. For scene-referenced sprites (weapon/enemy/boss
   sheets), launch once so Godot imports them, or ship the `.import` sidecar.
4. If a PNG can't be read at runtime, the mod falls back to a base-game texture, so it
   **never crashes** — you'll just see the placeholder until the filename/size matches.
