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
| 7 | Theme/art/**music** pass (`GEEKED_ART_SPEC.md` + placeholders) | ✅ DONE (icons + backdrops + 5 WAVs, all swap-in) |
| 8 | Polish: global green haze, killable balance, checklist | ✅ DONE |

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

**Art:** 11 offline PIL placeholders (chunky pixel + green haze), 128² RGBA. Swap pipeline
+ prompts in `GEEKED_ART_SPEC.md`.

**Every phase leaves the mod loadable:** all 5 GDScript files pass headless
`--check-only` (3 plain via `check.ps1`, 2 extensions via `checkext_local.ps1`). All
content registration and mechanics are individually guarded — one bad entity/frame is
logged + skipped, never fatal.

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
- **Enemy sprite reskins** — horde is green-tinted (modulate). Real per-enemy sprite sheets
  are an art-swap (spec'd).
- **Full custom character body skins** — chars use the shared potato rig (already
  idle/walk/hurt/death) + haze. Per-character animated body sheets need a player-sprite
  extension (spec'd, §2 of art spec).
- **Character/description translations** — names render as plain strings ("BLAZED" etc.);
  add a translations CSV for polished flavor text.
- **Weapon sprite swap wiring** — `_dup_weapon` keeps the base sprite; wire `w.sprite` from
  `_tex()` once real weapon art lands.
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
