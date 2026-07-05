# GEEKED

A stoner/geek DLC-flavored expansion for **Brotato** (v1.1.15.4, Godot 3.5) — a
self-contained **ModLoader** mod. **15 new characters**, signature weapons, a GEEKED
weapon tier, geek-themed items, a governed wall-of-mobs, geek-themed boss theming, and a
green-haze theme with a music/SFX pass. **MAX DOPAMINE, still killable.**

> Official-DLC feel, not moddy. Base game is **100% untouched** unless you pick a GEEKED
> character or press **F10**. Decoupled from the ShopAdvisor mod and Project Sprout.

## Characters

| | Fantasy | Mechanic |
|---|---|---|
| **BLAZED** | power anchor: huge dmg, always-crit, tanky, slow | **HIGH meter** fills on kills → **MAX DOPAMINE** burst, then resets |
| **MUNCHIES** | lifesteal snowball | **hunger** drains unless fighting heals you — feast or starve (HP ticks to 1) |
| **BRAIN FOG** | high-variance glass cannon | rolls a **random strong buff each wave** + haze |
| **COUCH LOCK** | turret | huge output **while standing still**; moving cuts it |

Plus 11 more: **THE PLUG** (economy king), **PARANOIA** (dodge glass), **THE COMEDOWN**
(rages at low HP), **ZOOMER** (damage while moving), **LIGHTWEIGHT** (extreme glass),
**HAZE** (elemental/burn), **KUSH** (zen regen), **SNACKWAVE** (engineer), **COTTONMOUTH**
(ranged crit), **THE MUNCHER** (giant tank), **DAZED** (pure chaos).

## Weapons & items
- **Signature:** Bong Rip (piercing smoke), Munchies Launcher (heals in splash), Couch Lock (lock-down).
- **GEEKED tier:** SMG / Fist / Sword / Wand / Launcher — always-crit, hit-like-a-truck, brrrt.
- **Items:** Dopamine Hit, Dank Nug, The Munchies, Rolling Papers, Couch Cushion, Eye Drops, Brain Haze.

## Controls
- **F10** — toggle the global **GEEKED AMP** (juice any character; persists across runs).
- Pick a GEEKED character for its mechanic + the wall-of-bodies + green haze automatically.

## Install / test
```pwsh
pwsh ./deploy.ps1            # build dist/Gavilan-GEEKED.zip + co-load into a Workshop folder
pwsh ./deploy.ps1 -NoWorkshop   # build the zip only (for publishing)
```
Launch Brotato **via Steam** (Workshop mods only init on a Steam launch). Boot log:
`%APPDATA%\Brotato\gavilan_geeked_debug.log`.

## Layout
```
mods-unpacked/Gavilan-GEEKED/
  mod_main.gd            boot: register content, install extensions, add brain
  manifest.json
  content/geeked_content.gd   characters + weapons + items (programmatic)
  brains/geeked_brain.gd      per-character mechanics + F10 amp + haze + horde + boss theming
  extensions/…/player.gd      registers the player with the brain each wave
  extensions/…/entity_spawner.gd   wall-of-bodies cap + BLAZED kill feed
  assets/                placeholder icons (swap per GEEKED_ART_SPEC.md)
deploy.ps1 · GEEKED_ART_SPEC.md · GEEKED_BUILD_LOG.md
```

## Dev / verify
All GDScript is parse-checked headlessly (Godot 3.6 `--check-only`) — see `GEEKED_BUILD_LOG.md`
for status, the verification boundary (in-game success is Ian's loop), and the play-test
checklist. Art swap-in: `GEEKED_ART_SPEC.md`.
