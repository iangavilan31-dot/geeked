# GEEKED — Art Spec (image-gen ready)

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

## 6. Swap procedure (zero code)

1. Generate the asset per the prompt + §0 constraints.
2. Save to the **exact path + filename** above (RGBA PNG, transparent bg).
3. Relaunch Brotato via Steam. Icons/items load at runtime (`_tex()` fallback →
   real PNG) — **no `.import` step**. For scene-referenced sprites (weapon/enemy/boss
   sheets), launch once so Godot imports them, or ship the `.import` sidecar.
4. If a PNG can't be read at runtime, the mod falls back to a base-game texture, so it
   **never crashes** — you'll just see the placeholder until the filename/size matches.
