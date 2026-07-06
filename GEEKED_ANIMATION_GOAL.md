# GEEKED — Animation & Combat Fleshing-Out · Work Order (`/loop` goal)

**Started:** 2026-07-05 · **Mode:** self-paced `/loop` · **Owner build target:** `Gavilan-GEEKED`

## Mission
Every new GEEKED **character** and **boss** becomes a fully-realized, uniquely-animated
real character — on par with or better than base-game Brotato units. **No "moving
picture"** (a single static sprite sliding around). Each one gets:
- a rigged, multi-part body (not a tinted potato / tinted invoker);
- hand-authored `AnimationPlayer` clips: **idle · run · attack (wind-up → release →
  recover) · hurt · death**;
- a **unique weapon it actually fires**, with its own projectile/behavior + the arm
  following the shot;
- for **bosses**: **multiple HP-gated phases**, each with a distinct **telegraphed**
  attack pattern and at least one unique projectile/hazard.

## Approach — cutout / skeletal rig (pro-quality, zero flicker)
Chosen by Ian: *"best quality a real game dev would do, cost/time no object."*
- **NOT** naive AI frame-by-frame sprite sheets — independently generated frames drift in
  proportion/color → jitter/flicker = the exact "moving picture" failure Ian rejects.
- Instead: AI generates **consistent individual pixel-art PARTS** (body, head, front-arm,
  back-arm, weapon-hand, legs, signature prop) per entity; Godot animates them with
  `AnimationPlayer` clips + code (bob, squash/stretch, arm-swing, lean, phase shifts).
  Smooth, deterministic, reusable — reads as a real animated character.
- **This mirrors the base game.** The vanilla player IS a cutout rig already:
  `$Animation` (AnimationPlayer) drives `$Animation/Sprite` (body) + `Legs` + `Shadow` +
  `Highlight`, with `player_idle.tres` / `player_move.tres`. We author on that exact
  structure — we don't fight the engine.

## Real architecture hooks (verified this session)
**READ-ONLY base-game decomp** (reference only — DO NOT EDIT, it's another project):
`C:\Projects with Code\creative\brotato-shop-advisor\decomp\Brotato\`
- Player rig: `entities/units/player/player.tscn` + `player.gd`
  (`$Animation/Sprite` body = `potato.png`; clips `player_idle.tres` / `player_move.tres`;
  legs = `leg_l.tscn` / `leg_r.tscn`).
- Bosses: `entities/units/enemies/boss/all/invoker_data.tres`, `predator_data.tres` +
  their scenes/scripts — **read each boss's real attack state machine before authoring phases.**

**EDIT here** (`C:\Projects with Code\creative\geeked\`):
- `mods-unpacked/Gavilan-GEEKED/content/geeked_content.gd` — char/weapon/item/boss registration.
- `mods-unpacked/Gavilan-GEEKED/extensions/entities/units/player/player.gd` — `_ready` hook;
  install the per-character rig swap here, **gated on the active GEEKED char**.
- `mods-unpacked/Gavilan-GEEKED/brains/geeked_brain.gd` — runtime mechanics + boss
  theming/force-spawn; drive boss phase logic + custom attacks here.
- NEW: `extensions/entities/units/enemies/…` boss extension(s) for rigged bodies + phases.
- NEW rig art: `mods-unpacked/Gavilan-GEEKED/assets/rigs/<entity>/*.png`.
- Art tool: extend `tools/gen_art.py` → `tools/gen_parts.py` (same gpt-image-1
  transparent-bg pipeline) to emit per-part sprites with a consistent per-entity style seed.

## Ordering — VERTICAL SLICE FIRST (prove the bar, then scale)
⛔ **HARD GATE:** build slices 1 + 2 only, commit, then **STOP and wait for Ian's Steam
playtest** before mass-producing the rest. One great character beats fifteen half-animated ones.
- **Slice 1 — BLAZED** (flagship character): full rig, all clips, unique Bong Rip fire anim.
- **Slice 2 — THE COMEDOWN** (flagship boss): rigged body + 3 HP phases + unique
  telegraphed attacks + unique projectile.
- After sign-off → replicate the identical pattern to the rest of the roster.

## Definition of DONE — character
- [ ] Custom multi-part pixel-art body (not a tinted potato), consistent style seed.
- [ ] `AnimationPlayer` clips: idle (breathing bob) · run (stride + lean) · attack
      (wind-up → release → recover) · hurt (flinch) · death (collapse).
- [ ] Unique idle/move personality (ZOOMER jitters+leans, COUCH LOCK slouches, MUNCHER lumbers…).
- [ ] Signature weapon fires with its own visible behavior/projectile + arm follows the shot.
- [ ] Installed via the `player.gd` extension, **GATED to that char only**; every other
      char + the base game untouched.
- [ ] Boot-safe: guarded, additive, parse-safe; mod still loads if any part PNG is missing
      (fallback = current potato body).
- [ ] Committed; `GEEKED_BUILD_LOG.md` + Steam playtest checklist entry written.

## Definition of DONE — boss
- [ ] Rigged custom body (not tinted invoker/predator), consistent style, bigger/scarier silhouette.
- [ ] ≥3 HP-gated phases, each a distinct TELEGRAPHED attack (visible wind-up tell → attack).
- [ ] ≥1 unique projectile/hazard per identity (Comedown = drain, Paranoia = clones, Plug = minions).
- [ ] Phase transitions animated (roar / shift / color break).
- [ ] Spawns via the existing boss system + brain force-spawn; base bosses untouched.
- [ ] Boot-safe + guarded + committed + logged + checklist entry.

## Invariants (never break)
1. **Stay in the geeked project only.** Base-game decomp is READ-ONLY reference. Never
   touch other projects (ShopAdvisor / Sprout).
2. **Every slice keeps the mod BOOTABLE.** Additive, guarded, fail-safe — a missing part or
   bad load falls back to current behavior, never crashes. (Non-negotiable for this mod.)
3. **Parse-safety:** no `ModLoaderMod` / `ModLoaderLog` at parse time; runtime `load()`;
   plain `print()`. (See `mod_main.gd` header.)
4. **No Godot binary on this box** → can't run `--check-only` or playtest. Reuse proven
   in-repo idioms; keep edits small + guarded; each slice ends at a Steam-playtest checkpoint.
5. **Base game 100% untouched** unless a GEEKED char is picked / F10 amp is on.
6. **Commit per slice** with a clear message; append a dated entry + playtest checklist to
   `GEEKED_BUILD_LOG.md`; tick the tracker below.

## Progress tracker
- [x] **Slice 0** — `gen_parts.py` per-part pipeline + code-driven rig installer (`rigs/geeked_rig.gd` + player.gd hook)
- [x] **Slice 1** — BLAZED cutout rig BUILT (idle+run, gated, boot-safe); tuning/attack/hurt/death pending
- [ ] ⛔ **EARLY SMOKE-GATE** — Ian launches BLAZED: rig renders (right size/pos, not invisible), idle bob + run swing work, base chars untouched. Report back → resume.
- [ ] **Slice 1 polish** — tune offsets/scale from smoke test + attack(fire)/hurt/death clips + arm aim-follow + BLAZED motion personality
- [ ] **Slice 2** — THE COMEDOWN boss (rigged body + 3 phases) — parts already generated; build after smoke-gate passes
- [ ] ⛔ **GATE** — Ian Steam playtest of slices 1+2 → sign-off before scaling
- [ ] Chars: MUNCHIES · BRAIN FOG · COUCH LOCK · THE PLUG · PARANOIA · ZOOMER · LIGHTWEIGHT · HAZE · KUSH · SNACKWAVE · COTTONMOUTH · THE MUNCHER · DAZED
- [ ] Bosses: PARANOIA · THE PLUG
- [ ] Final: `deploy.ps1` repackage + workshop co-load + full-roster playtest
