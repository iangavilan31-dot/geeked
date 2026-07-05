# GEEKED — Science-Backed Enjoyment Ideas

_A design menu tuned to what actually gets amplified in an altered/"high" state. Each idea names the real perceptual phenomenon it leans on, the feature, the existing GEEKED systems it maps to (so it's build-ready), and a rough effort. Ian's favorite lever = **per-character signature mechanics**, so those are weighted heavily._

**Legend:** 🧠 science hook · 🎮 feature · 🔧 maps to · ⚙️ effort (S/M/L)

---

## ✅ Already built this pass (the 10 + signatures)
Sensory core (auto during any GEEKED run): **bass-reactive breathing haze**, **combo → rare bullet-time peak**, **dopamine fireworks**, **giggle fits**, **munchies rain**. Toggles: **CHOW MODE** (F11), **TRIPPY** shader (F7). Audio: **lofi couch-lock** crossfade. Character signatures: **ZOOMER** afterimage trail, **HAZE** drifting smoke cloud, **THE PLUG** re-up, **PARANOIA** panic spikes, **KUSH** calm-breath heals, **COTTONMOUTH** stand-still crit stacks, **THE MUNCHER** ground-slam, **SNACKWAVE** surge, **LIGHTWEIGHT** greened-out pulse.

---

## The 15 new ideas

### Sensory / systemic

**1. TIME-STRETCH DODGES**
🧠 *Time dilation* — a near-miss in an altered state feels like it stretches. 🎮 When an enemy projectile/body barely misses you (within ~40px), fire a 120ms micro bullet-time + a whoosh. 🔧 same wall-clock `Engine.time_scale` path as the combo peak; detect near-miss by scanning `enemies` group distance in `_process`. ⚙️ M

**2. GROOVE METER (the beat rewards you)**
🧠 *Music enjoyment ↑ + entrainment* — you lock onto rhythm harder. 🎮 Fire/kill *on* the beat (the existing `_beat_t` clock) and a "GROOVE" meter climbs, granting a stacking attack-speed hum; drop off-beat and it decays. 🔧 `_beat_t` + `on_enemy_gone` timing + `_temp_add`. ⚙️ M

**3. CHROMA BLOOM ON KILL**
🧠 *Color saturation ↑* — colors pop. 🎮 Each kill briefly pushes a screen color-boost (saturation/vibrance) that rides the kill "kick," separate from the green haze. 🔧 a second full-screen shader ColorRect (like TRIPPY) driven by `s0.kick`. ⚙️ S

**4. SUB-BASS FLOOR RUMBLE**
🧠 *Low-frequency embodiment* — you *feel* bass in your body. 🎮 A felt 40–60Hz sub layer that swells with on-screen enemy density, so a full arena literally hums louder. 🔧 new `gen_audio` sub loop + a third `AudioStreamPlayer` whose `volume_db` tracks live enemy count. ⚙️ S

**5. ASMR PICKUP LAYER**
🧠 *Tactile/auditory hypersensitivity* — tiny textures feel huge. 🎮 Materials/XP pickups get a soft, close-mic'd crinkle/pop stack (subtle, panned). 🔧 `gen_audio` SFX + hook pickup via the same distance-catch pattern as munchies rain. ⚙️ S

**6. FRACTAL BULLET-HELL MOMENT**
🧠 *Pattern fascination / apophenia* — symmetry mesmerizes. 🎮 On a big combo peak, spawn a purely cosmetic kaleidoscope of mirrored green motes radiating from the player for ~1s. 🔧 `CPUParticles2D` radial burst + mirrored copies via `_world_burst`. ⚙️ M

**7. "WHERE WAS I" WAVE RECAP**
🧠 *Short-term-memory looseness* — you lose the thread and it's funny. 🎮 At wave start, a deadpan one-liner recaps the last wave ("you killed 214 things. nice."). 🔧 `combo_best` + kill totals already tracked → banner. ⚙️ S

### Character signatures (Ian's favorite lever)

**8. THE PLUG → LOOT PIÑATA**
🧠 *Reward salience* — the drop hits harder. 🎮 On the RE-UP pulse, rain a short burst of bonus material pickups around you (piñata pop). 🔧 reuse the munchies-rain falling-sprite system with material icons + a gold `_world_burst`. ⚙️ S

**9. DAZED → REALITY WOBBLE**
🧠 *Vestibular/visual drift.* 🎮 While DAZED, the TRIPPY warp auto-engages at a gentle amount and slowly breathes even without the toggle — the world is permanently a little swimmy. 🔧 force `_trippy_amt` toward ~0.3 when DAZED active. ⚙️ S

**10. PARANOIA → EYES IN THE DARK**
🧠 *Heightened threat vigilance.* 🎮 During the "they're watching" spike, faint blinking eye-motes appear at screen edges + a low heartbeat; dodge is buffed because you're *wired*. 🔧 extend the existing PARANOIA pulse with edge `CPUParticles2D` + a heartbeat SFX. ⚙️ M

**11. BLAZED → COUCH-LOCK CREEP**
🧠 *Sativa-up / indica-down arc.* 🎮 The longer BLAZED's HIGH meter sits full without popping, movement speed slowly sinks (you're melting into the couch) until MAX DOPAMINE snaps you back. 🔧 taper `stat_speed` off `s.high` dwell time. ⚙️ S

**12. MUNCHIES → FEEDING FRENZY**
🧠 *Appetite drive + reward loop.* 🎮 A visible hunger bar that, when you catch enough food fast, triggers FRENZY: brief lifesteal + attack-speed gorge. 🔧 MUNCHIES already has the hunger meter + food catch; add a catch-streak counter → `_temp_add`. ⚙️ M

**13. HAZE → CONTACT HIGH**
🧠 *Social/ambient diffusion.* 🎮 The drifting smoke cloud visually thickens as enemies die inside it, and standing in your own cloud grants a small elemental ramp. 🔗 extend the existing HAZE cloud + a stand-in-cloud self-buff. ⚙️ S

**14. NEW CHARACTER — FRACTAL**
🧠 *Symmetry fixation.* 🎮 A kaleidoscope glass-cannon: max bounce/pierce/range so shots ricochet into hypnotic patterns, plus a signature radial "prism" pulse. 🔧 pure `Effect` stats in `geeked_content.gd` (like the other 15) + a brain pulse; needs one new icon on the next art pass. ⚙️ M

**15. NEW CHARACTER — THE COMEDOWN (playable)**
🧠 *The crash → second wind.* 🎮 Starts weak, but each wave survived stacks permanent power (tolerance) — a slow-burn payoff arc; already exists as a boss, promote the fantasy to a character with a between-wave stacking buff. 🔧 wave-survive counter in the brain → persistent `_temp_add`-style stack; reuse comedown art. ⚙️ M

---

## Build-order recommendation
If Ian greenlights more: **8 (Plug piñata)** and **12 (feeding frenzy)** are the cheapest wins on his favorite characters, **2 (groove meter)** best matches the headphones session, and **14 (FRACTAL)** is the natural next full character. Everything here uses systems that now exist in `geeked_brain.gd`.
