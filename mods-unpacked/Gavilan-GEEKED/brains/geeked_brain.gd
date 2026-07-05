extends Node

# =============================================================================
# GEEKED  ·  brain
# -----------------------------------------------------------------------------
# Parked at /root/ModLoader/Gavilan-GEEKED/GeekedBrain (persists across waves AND
# runs for the session). Owns:
#   - the per-character MECHANICS for the four GEEKED characters,
#   - the F10 GLOBAL AMP (opt-in juice on ANY character; state saved to disk),
#   - the green "geeked haze" overlay + the HIGH / HUNGER HUD meters,
#   - the horde perf-governor (effective_cap_mult(), read by the spawner ext),
#   - best-effort geek-themed BOSS theming.
#
# MECHANICS use the game's own systems so they're robust:
#   - conditional/temporary boosts -> TempStats.add_stat/remove_stat + LinkedStats
#     (the exact path the vanilla "while not moving" bonuses use),
#   - the persistent F10 amp -> a stamped payload on RunData effects (proven by the
#     sibling ShopAdvisor's geeked mode),
#   - hunger drain -> current_stats.health (the same field take_damage() writes),
#     floored at 1 HP so it never enters an undead state but leaves you one hit
#     from death (killable, per the "MAX DOPAMINE, not god-mode" rule).
#
# Everything is guarded (is_instance_valid / has_method / null checks) so a single
# bad frame never crashes the run.
#
# PARSE-SAFETY: references only game autoloads (RunData / Keys / TempStats /
# LinkedStats / Utils) — never ModLoaderMod / ModLoaderLog. See mod_main.gd.
# =============================================================================

const BLAZED    := "character_geeked_blazed"
const MUNCHIES  := "character_geeked_munchies"
const BRAINFOG  := "character_geeked_brainfog"
const COUCHLOCK := "character_geeked_couchlock"
const COMEDOWN  := "character_geeked_comedown"
const ZOOMER    := "character_geeked_zoomer"
const DAZED     := "character_geeked_dazed"
# All 15 GEEKED characters — being in this list enables the green haze, the horde,
# and boss theming whenever one is selected (the pure-stat chars have no bespoke
# per-frame mechanic, just their Effect-based identity).
const GEEKED_CHARS := [
	BLAZED, MUNCHIES, BRAINFOG, COUCHLOCK, COMEDOWN, ZOOMER, DAZED,
	"character_geeked_the_plug", "character_geeked_paranoia", "character_geeked_lightweight",
	"character_geeked_haze", "character_geeked_kush", "character_geeked_snackwave",
	"character_geeked_cottonmouth", "character_geeked_muncher",
]

# THE COMEDOWN — rage scales with MISSING hp (+% damage), capped.
const COMEDOWN_MAX_BONUS := 300
# ZOOMER — huge output WHILE MOVING (opposite of COUCH LOCK).
const ZOOM_PAYLOAD := {"stat_percent_damage": 140, "stat_attack_speed": 120, "stat_crit_chance": 20}

const AMP_KEY := KEY_F10                       # F9/F8 left free for the ShopAdvisor mod
const AMP_SAVE := "user://gavilan_geeked_amp.save"
const AMP_SENTINEL := "gavilan_geeked_amp_stamp"

# --- horde (the wall of bodies) ---------------------------------------------
const ENEMY_CAP_MULT := 4.5
const ABS_MAX_ENEMIES := 320
const PERF_FPS_LOW := 45.0
const PERF_FPS_HIGH := 57.0
const PERF_MIN_SCALE := 0.35
var perf_scale := 1.0
var _fps_smooth := 60.0

# --- persistent F10 amp payload (juice on any character) --------------------
const AMP_PAYLOAD := {
	"stat_percent_damage": 300, "stat_crit_chance": 100, "stat_attack_speed": 110,
	"stat_melee_damage": 40, "stat_ranged_damage": 40, "stat_elemental_damage": 40,
	"stat_range": 50, "piercing": 4, "bounce": 3, "knockback": 2200,
	"stat_engineering": 40, "stat_speed": 45,
	"stat_max_hp": 120, "stat_armor": 15, "stat_hp_regeneration": 5, "stat_lifesteal": 4,
	"stat_luck": 90, "stat_harvesting": 40, "pickup_range": 280, "xp_gain": 110,
	"number_of_enemies": 500,
}

# =============================================================================
# ENJOYMENT LAYER  ·  sensory feast + per-character signatures (2026-07-05)
# -----------------------------------------------------------------------------
# All of the below runs on PROVEN primitives already in this file — kill counting
# (on_enemy_gone), the game-native TempStats path, the tint/banner/HUD overlays,
# and the runtime WAV loader — so it stays inside the "never crash" invariant even
# with no playtest available on this box. Two opt-in toggles (CHOW / TRIPPY) plus
# a batch of always-on ambient juice tuned for a lights-off + headphones session.
# =============================================================================

const CHOW_KEY := KEY_F11          # CHOW MODE — max horde + chainsaw lifesteal
const TRIPPY_KEY := KEY_F7         # TRIPPY — fullscreen chromatic-aberration warp

# CHOW MODE — plow a screen-filling crowd and heal doing it.
const CHOW_CAP_MULT := 1.7                        # on top of the base horde mult
const CHOW_PAYLOAD := {"stat_lifesteal": 8, "stat_attack_speed": 90,
	"stat_melee_damage": 60, "knockback": 900, "stat_speed": 20}

# BASS-REACTIVE HAZE — the green haze breathes on a beat clock + spikes on kills.
const BEAT_BPM := 84.0                            # matches geeked_loop.wav
const HAZE_BASE_A := 0.05
const HAZE_PULSE_A := 0.06
const HAZE_KICK_A := 0.22                         # extra alpha from a kill "kick"
const HAZE_KICK_DECAY := 3.2

# COMBO -> SLOW-MO PEAK — a kill chain that pays off in time-dilation euphoria.
const COMBO_WINDOW := 2.4                         # a kill within this keeps the chain
const COMBO_PEAK_STEP := 25                       # a peak fires every N combo
const SLOWMO_SCALE := 0.35
const SLOWMO_MS := 260                            # WALL-CLOCK so time_scale always restores
const SLOWMO_COOLDOWN_MS := 6000                  # keep bullet-time RARE (not a stutter)

# GIGGLE FITS — random novelty popups (giggles/novelty are amplified while high).
const GIGGLE_MIN := 14.0
const GIGGLE_MAX := 30.0
const GIGGLE_LINES := ["whoa...", "duuude", "no way bro", "it's got, like, layers",
	"i can hear the colors", "wait what were we doing", "so cinematic rn", "*giggles*",
	"the potato gets it", "one with the horde", "big if true", "certified geeked",
	"who left the lights", "this song goes hard", "i'll fight in a sec"]

# MUNCHIES RAIN — food falls; catching it heals + refills hunger + pops dopamine.
const RAIN_MIN := 9.0
const RAIN_MAX := 17.0
const RAIN_HEAL := 6
const RAIN_FALL := 150.0                          # px/sec
const RAIN_CATCH := 74.0                          # px pickup radius
const RAIN_FOODS := ["items/pizza_slice.png", "items/the_munchies.png", "items/dank_nug.png"]

# Per-character SIGNATURE mechanics (self-buff + a bespoke visual/audio tell).
const HAZE_CHAR := "character_geeked_haze"
const PLUG_CHAR := "character_geeked_the_plug"
const PARANOIA_CHAR := "character_geeked_paranoia"
const KUSH_CHAR := "character_geeked_kush"
const COTTON_CHAR := "character_geeked_cottonmouth"
const MUNCHER_CHAR := "character_geeked_muncher"
const SNACK_CHAR := "character_geeked_snackwave"
const LIGHT_CHAR := "character_geeked_lightweight"

# periodic self-pulse chars: idle `every` seconds, then apply the payload for `dur`.
const PLUG_EVERY := 9.0
const PLUG_DUR := 3.5
const PLUG_PULSE := {"stat_harvesting": 90, "stat_luck": 140, "pickup_range": 220}
const PARANOIA_EVERY := 6.5
const PARANOIA_DUR := 2.2
const PARANOIA_PULSE := {"stat_dodge": 30, "stat_speed": 90, "stat_attack_speed": 70}
const HAZE_EVERY := 4.0
const HAZE_DUR := 2.4
const HAZE_PULSE := {"stat_elemental_damage": 140, "stat_range": 50}
const MUNCHER_EVERY := 5.5
const MUNCHER_DUR := 0.6
const MUNCHER_PULSE := {"knockback": 5000, "stat_melee_damage": 70}
const SNACK_EVERY := 7.0
const SNACK_DUR := 3.0
const SNACK_PULSE := {"stat_engineering": 130, "stat_range": 60}
const LIGHT_EVERY := 8.0
const LIGHT_DUR := 2.4
const LIGHT_PULSE := {"stat_percent_damage": 220, "stat_attack_speed": 140, "stat_crit_damage": 80}
# stack-while-still chars
const COTTON_STEP := {"stat_crit_chance": 6, "stat_crit_damage": 26, "stat_ranged_damage": 22}
const COTTON_MAX_STACK := 6
const COTTON_STACK_EVERY := 0.7
# gentle-heal char
const KUSH_EVERY := 2.8
const KUSH_HEAL := 3

# --- BLAZED: HIGH meter + MAX DOPAMINE burst --------------------------------
const HIGH_MAX := 100.0
const HIGH_KILL_GAIN := 4.5
const HIGH_PASSIVE_RATE := 3.0     # per second while a wave is live
const BURST_TIME := 2.6
const BURST_PAYLOAD := {"stat_attack_speed": 320, "stat_percent_damage": 260,
	"knockback": 2200, "piercing": 6, "stat_speed": 90, "stat_crit_damage": 60}

# --- MUNCHIES: hunger --------------------------------------------------------
const HUNGER_MAX := 100.0
const HUNGER_DECAY := 12.0          # empties in ~8s of not feeding (healing)
const HUNGER_FEED_FLAT := 34.0      # each heal tops you up
const STARVE_TICK := 0.5
const STARVE_DAMAGE := 4

# --- COUCH LOCK: turret while still -----------------------------------------
const STILL_EPS := 0.6              # px/frame movement below this = "still"
const STILL_ARM := 0.15             # must be still this long before the turret kicks in
const TURRET_PAYLOAD := {"stat_attack_speed": 150, "stat_percent_damage": 130,
	"stat_ranged_damage": 40, "stat_range": 40}

# --- BRAIN FOG: per-wave chaos roll -----------------------------------------
const FOG_BUFFS := [
	{"name": "OVERCLOCK", "stats": {"stat_attack_speed": 180}},
	{"name": "NUKE BRAIN", "stats": {"stat_percent_damage": 150, "stat_crit_damage": 120}},
	{"name": "ZOOMIES", "stats": {"stat_speed": 130, "pickup_range": 320, "stat_dodge": 12}},
	{"name": "ELEMENTAL", "stats": {"stat_elemental_damage": 260, "stat_range": 60}},
	{"name": "GLASS GOD", "stats": {"stat_percent_damage": 260, "stat_crit_chance": 40}},
	{"name": "RICOCHET", "stats": {"bounce": 5, "piercing": 5, "stat_range": 80}},
]

const BOSS_NAMES := ["THE COMEDOWN", "PARANOIA", "THE PLUG"]
# Real GEEKED bosses registered by geeked_content.gd. On a GEEKED run we force one
# of these onto every boss wave via DebugService.spawn_specific_boss (only affects
# the is_boss branch of the wave manager -> no effect on normal waves).
const GEEKED_BOSS_IDS := ["boss_geeked_the_comedown", "boss_geeked_paranoia", "boss_geeked_the_plug"]
var _boss_name_i := 0
var _bosses_ok := false
var mod_dir_path := ""              # set by mod_main -> lets us load boss portrait art
var _boss_art_cache := {}          # boss_id -> ImageTexture (loaded once)

const COL_ON := Color("a7f070")
const COL_OFF := Color("cbdbfc")
const BANNER_FONT := "res://resources/fonts/actual/base/font_100_outline.tres"

var enabled := false                # F10 amp
var _players := []                  # live Player nodes
var _amp_sentinel_hash := 0
var _st := {}                       # player_index -> per-char mechanic state

# overlays
var _banner_layer: CanvasLayer = null
var _banner_label: Label = null
var _banner_t := 0.0
var _tint_layer: CanvasLayer = null
var _tint_rect: ColorRect = null
var _hud_layer: CanvasLayer = null
var _meter_bg: ColorRect = null
var _meter_fill: ColorRect = null
var _meter_label: Label = null
var _boss_scan_t := 0.0

# audio (placeholder WAVs; runtime-loaded, header-sliced — no Godot import needed)
const MOD_DIR := "res://mods-unpacked/Gavilan-GEEKED"
var _music_player: AudioStreamPlayer = null
var _music_lofi: AudioStreamPlayer = null
var _sfx_burst: AudioStreamPlayer = null
var _sfx_toggle: AudioStreamPlayer = null
var _sfx_drop: AudioStreamPlayer = null
var _sfx_chomp: AudioStreamPlayer = null
var _sfx_fart: AudioStreamPlayer = null
var _sfx_level: AudioStreamPlayer = null
var _sfx_hit: AudioStreamPlayer = null

# --- enjoyment-layer runtime state ------------------------------------------
var chow_on := false                # CHOW MODE toggle (F11)
var trippy_on := false              # TRIPPY shader toggle (F7)
var _beat_t := 0.0                  # free-running beat clock for the bass haze
var _slowmo_on := false
var _slowmo_end_ms := 0             # wall-clock (OS.get_ticks_msec) end of a peak
var _last_peak_ms := -100000       # last time bullet-time actually fired
var _giggle_t := 20.0
var _rain_t := 10.0
var _hinted := false                # showed the keybind hint this session yet?
var _food := []                     # live falling MUNCHIES-RAIN sprites
var _food_tex := {}                 # path -> ImageTexture cache
var _dot_tex = null                 # soft radial dot for particle systems
var _trippy_layer: CanvasLayer = null
var _trippy_rect: ColorRect = null
var _trippy_amt := 0.0              # eased 0..1 shader strength
var _fw: CPUParticles2D = null      # dopamine fireworks (screen-space one-shot)


func _init() -> void:
	_amp_sentinel_hash = _hash(AMP_SENTINEL)


func _ready() -> void:
	set_process(true)
	set_process_input(true)
	_build_banner()
	_build_tint()
	_build_hud()
	_build_audio()
	_load_amp()
	# content registers bosses before the brain is added, so this is settled now.
	_bosses_ok = _my_boss_registered(GEEKED_BOSS_IDS[0])
	# enjoyment-layer visuals built LAST so the critical init above can never be
	# blocked by them (they're pure juice; the mechanics don't depend on them).
	_build_trippy()
	_build_fireworks()
	print("[GeekedBrain] ready -- F10 AMP / F11 CHOW / F7 TRIPPY; pick a GEEKED character to get geeked (bosses_ok=%s)" % str(_bosses_ok))


# --- state -------------------------------------------------------------------

func _state(idx: int) -> Dictionary:
	if not _st.has(idx):
		_st[idx] = {
			"high": 0.0, "burst_t": 0.0, "burst_on": false,
			"hunger": HUNGER_MAX, "starve_t": 0.0, "healed_wired": false,
			"turret_on": false, "still_t": 0.0, "last_pos": Vector2.ZERO,
			"fog_wave": -1, "fog_buff": null,
			"cd_t": 0.0, "cd_applied": 0,
			"zoom_on": false, "z_move_t": 0.0, "z_last_pos": Vector2.ZERO,
			"combo": 0, "combo_t": 0.0, "combo_best": 0, "kick": 0.0,
			"sig_on": false, "sig_left": 0.0, "sig_cd": 1.5, "sig_payload": null,
			"cotton_stack": 0, "cotton_still_t": 0.0, "cotton_last": Vector2.ZERO,
			"kush_t": 0.0,
		}
	return _st[idx]


# --- input (F10 amp) ---------------------------------------------------------

func _input(event) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.scancode:
		AMP_KEY:    toggle_amp()
		CHOW_KEY:   _toggle_chow()
		TRIPPY_KEY: _toggle_trippy()


func toggle_amp() -> void:
	enabled = not enabled
	if enabled:
		perf_scale = 1.0
		_fps_smooth = 60.0
		_amp_apply_all()
		_show_banner(">>> GEEKED AMP ON <<<", COL_ON)
	else:
		_amp_remove_all()
		_show_banner("...sobering up...", COL_OFF)
	_set_tint(_haze_wanted())
	_play_sfx(_sfx_toggle)
	_save_amp()


# --- amp apply/remove (persistent stamped payload on RunData effects) --------

func _amp_apply_all() -> void:
	if not _run_active():
		return
	for i in range(RunData.get_player_count()):
		_amp_apply_index(i)
	_refresh_live()


func _amp_remove_all() -> void:
	if not _run_active():
		return
	for i in range(RunData.get_player_count()):
		_amp_remove_index(i)
	_refresh_live()


func _amp_apply_index(i: int) -> void:
	var effects = _player_effects(i)
	if effects == null:
		return
	if int(effects.get(_amp_sentinel_hash, 0)) == 1:
		return
	for stat_name in AMP_PAYLOAD:
		var h = _hash(stat_name)
		effects[h] = int(effects.get(h, 0)) + int(AMP_PAYLOAD[stat_name])
	effects[_amp_sentinel_hash] = 1
	if Utils.has_method("reset_stat_cache"):
		Utils.reset_stat_cache(i)


func _amp_remove_index(i: int) -> void:
	var effects = _player_effects(i)
	if effects == null:
		return
	if int(effects.get(_amp_sentinel_hash, 0)) != 1:
		return
	for stat_name in AMP_PAYLOAD:
		var h = _hash(stat_name)
		if effects.has(h):
			effects[h] = int(effects[h]) - int(AMP_PAYLOAD[stat_name])
	var _e = effects.erase(_amp_sentinel_hash)
	if Utils.has_method("reset_stat_cache"):
		Utils.reset_stat_cache(i)


# --- called by the player extension each wave -------------------------------

func register_player(p) -> void:
	if p != null and not _players.has(p):
		_players.push_back(p)


func unregister_player(p) -> void:
	_players.erase(p)


func on_player_ready(p) -> void:
	if p == null:
		return
	register_player(p)
	var idx = p.player_index if ("player_index" in p) else 0
	var s = _state(idx)
	# reset transient (the player node is fresh each wave); keep HIGH meter.
	s.burst_t = 0.0
	s.burst_on = false
	s.turret_on = false
	s.still_t = 0.0
	s.starve_t = 0.0
	s.hunger = HUNGER_MAX
	s.cd_t = 0.0
	s.cd_applied = 0            # temp stats clear between waves -> re-derive fresh
	s.zoom_on = false
	s.z_move_t = 0.0
	# enjoyment-layer transient (temp stats clear between waves -> re-derive fresh)
	s.combo = 0
	s.combo_t = 0.0
	s.kick = 0.0
	s.sig_on = false
	s.sig_left = 0.0
	s.sig_cd = 1.5
	s.sig_payload = null
	s.cotton_stack = 0
	s.cotton_still_t = 0.0
	s.kush_t = 0.0
	if "global_position" in p:
		s.last_pos = p.global_position
		s.z_last_pos = p.global_position
		s.cotton_last = p.global_position
	# a peak may have been mid-slow-mo when the wave ended -> guarantee normal time.
	Engine.time_scale = 1.0
	_slowmo_on = false
	# re-apply the F10 amp if it's on (fresh effects dict each run).
	if enabled:
		_amp_apply_index(idx)
		if p.has_method("update_player_stats"):
			p.update_player_stats(false)
	# CHOW MODE persists across waves; temp stats clear each wave, so re-apply.
	if chow_on:
		_temp_add(CHOW_PAYLOAD, idx)
	# MUNCHIES: wire the heal signal so fighting = feeding. The player node is fresh
	# each wave, so guard on THIS node's connection (not a persistent flag). The
	# `healed` signal already carries player_index, so no bind is needed.
	var cid = _char_id(idx)
	if cid == MUNCHIES and p.has_signal("healed") and not p.is_connected("healed", self, "_on_player_healed"):
		var _err = p.connect("healed", self, "_on_player_healed")
	# one-time keybind hint the first time a GEEKED session actually starts.
	if not _hinted and _haze_wanted():
		_hinted = true
		_show_banner("GEEKED  //  F10 AMP   F11 CHOW   F7 TRIPPY", COL_ON)
	_set_tint(_haze_wanted())


# Kill hook, fed by the entity_spawner extension (enemy_number_updated deltas).
func on_enemy_gone(n: int = 1) -> void:
	if n <= 0:
		return
	for i in _active_indices():
		if _char_id(i) == BLAZED:
			var s = _state(i)
			s.high = min(HIGH_MAX, s.high + HIGH_KILL_GAIN * n)
	# combo + bass "kick" are session-global (tracked on player 0).
	var s0 = _state(0)
	s0.kick = min(1.0, s0.kick + 0.30 * n)
	var before = s0.combo
	s0.combo += n
	s0.combo_t = COMBO_WINDOW
	s0.combo_best = max(s0.combo_best, s0.combo)
	# crossed a multiple of COMBO_PEAK_STEP this frame -> SLOW-MO PEAK.
	if int(s0.combo / COMBO_PEAK_STEP) > int(before / COMBO_PEAK_STEP):
		_combo_peak(s0.combo)


# --- per-frame ---------------------------------------------------------------

func _process(delta: float) -> void:
	_banner_fade(delta)

	# a SLOW-MO PEAK always ends on a wall-clock timer, so time_scale never sticks.
	if _slowmo_on and OS.get_ticks_msec() >= _slowmo_end_ms:
		Engine.time_scale = 1.0
		_slowmo_on = false

	if _haze_wanted():
		_beat_t += delta
		# perf governor for the horde
		var fps = Engine.get_frames_per_second()
		if fps <= 0.0:
			fps = _fps_smooth
		_fps_smooth = lerp(_fps_smooth, float(fps), clamp(delta * 2.0, 0.0, 1.0))
		if _fps_smooth < PERF_FPS_LOW:
			perf_scale = max(PERF_MIN_SCALE, perf_scale - delta * 0.5)
		elif _fps_smooth > PERF_FPS_HIGH:
			perf_scale = min(1.0, perf_scale + delta * 0.25)

		if _tint_rect != null and _tint_rect.visible:
			_tint_rect.rect_size = _vp()

		# boss theming (best-effort, throttled)
		_boss_scan_t -= delta
		if _boss_scan_t <= 0.0:
			_boss_scan_t = 0.5
			_theme_bosses()

	# per-character mechanics
	for p in _players:
		if not is_instance_valid(p):
			continue
		var idx = p.player_index if ("player_index" in p) else 0
		var cid = _char_id(idx)
		match cid:
			BLAZED:        _update_blazed(p, idx, delta)
			MUNCHIES:      _update_munchies(p, idx, delta)
			BRAINFOG:      _update_brainfog(p, idx, delta)
			COUCHLOCK:     _update_couchlock(p, idx, delta)
			COMEDOWN:      _update_comedown(p, idx, delta)
			ZOOMER:        _update_zoomer(p, idx, delta)
			DAZED:         _update_brainfog(p, idx, delta)  # aliased chaos rolls
			HAZE_CHAR:     _update_haze_char(p, idx, delta)
			PLUG_CHAR:     _update_the_plug(p, idx, delta)
			PARANOIA_CHAR: _update_paranoia(p, idx, delta)
			KUSH_CHAR:     _update_kush(p, idx, delta)
			COTTON_CHAR:   _update_cottonmouth(p, idx, delta)
			MUNCHER_CHAR:  _update_muncher(p, idx, delta)
			SNACK_CHAR:    _update_snackwave(p, idx, delta)
			LIGHT_CHAR:    _update_lightweight(p, idx, delta)

	if _haze_wanted():
		_update_enjoyment(delta)
	_update_hud()
	_update_beat_haze(delta)
	_update_trippy(delta)
	_update_music()
	_drive_boss_spawn()


# --- BLAZED ------------------------------------------------------------------

func _update_blazed(p, idx: int, delta: float) -> void:
	var s = _state(idx)
	if s.burst_t > 0.0:
		s.burst_t -= delta
		if s.burst_t <= 0.0 and s.burst_on:
			_temp_remove(BURST_PAYLOAD, idx)
			s.burst_on = false
		return
	# fill over the wave; enemies dying pushes it faster (on_enemy_gone).
	s.high = min(HIGH_MAX, s.high + HIGH_PASSIVE_RATE * delta)
	if s.high >= HIGH_MAX:
		# MAX DOPAMINE!
		s.high = 0.0
		s.burst_t = BURST_TIME
		s.burst_on = true
		_temp_add(BURST_PAYLOAD, idx)
		_flash_green()
		_spawn_fireworks()
		_play_sfx(_sfx_burst)
		_show_banner(">>> MAX DOPAMINE <<<", COL_ON)


# --- MUNCHIES ----------------------------------------------------------------

# Matches the `healed(value, player_index)` signal signature exactly.
func _on_player_healed(_value, player_index) -> void:
	var s = _state(player_index)
	s.hunger = min(HUNGER_MAX, s.hunger + HUNGER_FEED_FLAT)


func _update_munchies(p, idx: int, delta: float) -> void:
	var s = _state(idx)
	s.hunger = max(0.0, s.hunger - HUNGER_DECAY * delta)
	if s.hunger <= 0.0:
		s.starve_t += delta
		if s.starve_t >= STARVE_TICK:
			s.starve_t = 0.0
			_starve_tick(p)
	else:
		s.starve_t = 0.0


# Drain HP the same way take_damage() does, but floored at 1 (killable, not undead).
func _starve_tick(p) -> void:
	if not ("current_stats" in p) or p.current_stats == null:
		return
	if p.get("dead"):
		return
	var hp = int(p.current_stats.health)
	if hp <= 1:
		return
	var new_hp = max(1, hp - STARVE_DAMAGE)
	p.current_stats.health = new_hp
	var maxh = int(p.max_stats.health) if ("max_stats" in p and p.max_stats != null) else new_hp
	if p.has_signal("health_updated"):
		p.emit_signal("health_updated", p, new_hp, maxh)


# --- BRAIN FOG ---------------------------------------------------------------

func _update_brainfog(p, idx: int, _delta: float) -> void:
	var s = _state(idx)
	var w = int(RunData.current_wave) if (RunData != null and "current_wave" in RunData) else 0
	if w != s.fog_wave:
		# new wave -> reroll the chaos buff (temp stats clear between waves).
		s.fog_wave = w
		var pick = FOG_BUFFS[randi() % FOG_BUFFS.size()]
		s.fog_buff = pick
		_temp_add(pick["stats"], idx)
		_show_banner("BRAIN FOG: " + str(pick["name"]), COL_ON)


# --- COUCH LOCK --------------------------------------------------------------

func _update_couchlock(p, idx: int, delta: float) -> void:
	if not ("global_position" in p):
		return
	var s = _state(idx)
	var moved = p.global_position.distance_to(s.last_pos) > STILL_EPS
	s.last_pos = p.global_position
	if moved:
		s.still_t = 0.0
		if s.turret_on:
			_temp_remove(TURRET_PAYLOAD, idx)
			s.turret_on = false
	else:
		s.still_t += delta
		if s.still_t >= STILL_ARM and not s.turret_on:
			_temp_add(TURRET_PAYLOAD, idx)
			s.turret_on = true


# --- THE COMEDOWN ------------------------------------------------------------
# Rage scales with MISSING hp: a temp +% damage that grows as you drop. Adjusted
# by delta so add/remove balance exactly; cd_applied resets each wave (temp stats
# clear between waves), so it always re-derives from live HP.
func _update_comedown(p, idx: int, delta: float) -> void:
	if not ("current_stats" in p) or p.current_stats == null:
		return
	if not ("max_stats" in p) or p.max_stats == null:
		return
	var s = _state(idx)
	s.cd_t += delta
	if s.cd_t < 0.25:
		return
	s.cd_t = 0.0
	var maxh = max(1, int(p.max_stats.health))
	var hp = int(p.current_stats.health)
	var missing = clamp(1.0 - float(hp) / float(maxh), 0.0, 1.0)
	var target = int(missing * COMEDOWN_MAX_BONUS)
	var applied = int(s.cd_applied)
	if target != applied:
		TempStats.add_stat(_hash("stat_percent_damage"), target - applied, idx)
		s.cd_applied = target
		_recalc(idx)


# --- ZOOMER ------------------------------------------------------------------
# Huge output WHILE MOVING (the inverse of COUCH LOCK).
func _update_zoomer(p, idx: int, delta: float) -> void:
	if not ("global_position" in p):
		return
	var s = _state(idx)
	var moved = p.global_position.distance_to(s.z_last_pos) > STILL_EPS
	s.z_last_pos = p.global_position
	if moved:
		s.z_move_t += delta
		if s.z_move_t >= 0.1 and not s.zoom_on:
			_temp_add(ZOOM_PAYLOAD, idx)
			s.zoom_on = true
	else:
		s.z_move_t = 0.0
		if s.zoom_on:
			_temp_remove(ZOOM_PAYLOAD, idx)
			s.zoom_on = false
	# SIGNATURE: a green speed-trail afterimage that streaks behind you while moving.
	var trail = _ensure_trail(p, "GeekedZoomTrail", Color(0.62, 1.0, 0.45, 0.85), 28, 0.42, 30.0)
	if trail != null:
		trail.emitting = moved


# --- boss theming (best-effort) ---------------------------------------------

func _theme_bosses() -> void:
	var tree = get_tree()
	if tree == null:
		return
	var nodes = tree.get_nodes_in_group("enemies")
	for e in nodes:
		if not is_instance_valid(e):
			continue
		var is_boss = false
		if "is_boss" in e:
			is_boss = bool(e.is_boss)
		elif e.is_in_group("boss") or e.is_in_group("bosses"):
			is_boss = true
		if not is_boss:
			continue
		if e.has_meta("geeked_themed"):
			continue
		e.set_meta("geeked_themed", true)
		if "modulate" in e:
			e.modulate = e.modulate.linear_interpolate(COL_ON, 0.5)
		_tag_boss_name(e)


func _tag_boss_name(e) -> void:
	# Sync the name + portrait to the boss actually forced this wave (see
	# _drive_boss_spawn), so what floats over the boss matches who it is.
	var idx = _current_boss_index()
	var lbl = Label.new()
	lbl.text = BOSS_NAMES[idx]
	_boss_name_i += 1
	lbl.add_color_override("font_color", COL_ON)
	lbl.rect_position = Vector2(-40, -90)
	var f = load(BANNER_FONT)
	if f != null:
		lbl.add_font_override("font", f)
		lbl.rect_scale = Vector2(0.35, 0.35)
	e.add_child(lbl)
	# Float the real GEEKED boss portrait above the name (additive, guarded: if the
	# art can't load we simply show the tint + name as before — never breaks).
	var tex = _boss_portrait(idx)
	if tex != null:
		var spr = Sprite.new()
		spr.texture = tex
		spr.position = Vector2(0, -150)
		spr.scale = Vector2(0.5, 0.5)
		spr.z_index = 50
		spr.modulate = Color(1, 1, 1, 0.92)
		e.add_child(spr)


# Which GEEKED boss is forced this wave (matches _drive_boss_spawn's rotation).
func _current_boss_index() -> int:
	var w = 0
	if RunData != null and "current_wave" in RunData:
		w = int(RunData.current_wave)
	return int(abs(w)) % GEEKED_BOSS_IDS.size()


# Load (and cache) a GEEKED boss portrait texture from the mod's assets. Returns
# null if the mod dir is unknown or the PNG can't be read.
func _boss_portrait(idx):
	if idx < 0 or idx >= GEEKED_BOSS_IDS.size():
		return null
	var bid = GEEKED_BOSS_IDS[idx]
	if _boss_art_cache.has(bid):
		return _boss_art_cache[bid]
	if mod_dir_path == "":
		return null
	var p = mod_dir_path.plus_file("assets/enemies/" + bid + ".png")
	var img = Image.new()
	if img.load(p) == OK:
		var t = ImageTexture.new()
		t.create_from_image(img, 0)  # flags=0 -> crisp pixel art
		_boss_art_cache[bid] = t
		return t
	_boss_art_cache[bid] = null
	return null


# Force a real GEEKED boss onto boss waves during a GEEKED run (rotating by wave).
# Accesses DebugService via its autoload path so no parse-time global is needed;
# spawn_specific_boss only fires inside the wave manager's is_boss branch, so normal
# waves are untouched. Restores base behavior when GEEKED is off.
func _drive_boss_spawn() -> void:
	if not _bosses_ok:
		return
	var dbs = get_node_or_null("/root/DebugService")
	if dbs == null or not ("spawn_specific_boss" in dbs):
		return
	if _any_geeked_active():
		var w = 0
		if RunData != null and "current_wave" in RunData:
			w = int(RunData.current_wave)
		dbs.spawn_specific_boss = GEEKED_BOSS_IDS[w % GEEKED_BOSS_IDS.size()]
	elif str(dbs.spawn_specific_boss) in GEEKED_BOSS_IDS:
		dbs.spawn_specific_boss = ""   # we set it; hand control back to the base game


func _my_boss_registered(id: String) -> bool:
	if ItemService == null or ItemService.bosses == null:
		return false
	for b in ItemService.bosses:
		if b != null and ("my_id" in b) and str(b.my_id) == id:
			return true
	return false


# --- temp-stat helpers (game-native path) -----------------------------------

func _temp_add(stats: Dictionary, idx: int) -> void:
	for k in stats:
		TempStats.add_stat(_hash(k), int(stats[k]), idx)
	_recalc(idx)


func _temp_remove(stats: Dictionary, idx: int) -> void:
	for k in stats:
		TempStats.remove_stat(_hash(k), int(stats[k]), idx)
	_recalc(idx)


func _recalc(idx: int) -> void:
	if LinkedStats != null and LinkedStats.has_method("reset_player"):
		LinkedStats.reset_player(idx)
	for p in _players:
		if is_instance_valid(p) and ("player_index" in p) and p.player_index == idx:
			if p.has_method("update_player_stats"):
				p.update_player_stats(false)
			if "current_weapons" in p:
				for w in p.current_weapons:
					if is_instance_valid(w) and w.has_method("init_stats"):
						w.init_stats()


func _refresh_live() -> void:
	for p in _players:
		if not is_instance_valid(p):
			continue
		if p.has_method("update_player_stats"):
			p.update_player_stats(false)
		if "current_weapons" in p:
			for w in p.current_weapons:
				if is_instance_valid(w) and w.has_method("init_stats"):
					w.init_stats()


# --- spawner reads this to size the swarm -----------------------------------

func effective_cap_mult() -> float:
	if enabled or chow_on or _any_geeked_active():
		var m = ENEMY_CAP_MULT * perf_scale
		if chow_on:
			m *= CHOW_CAP_MULT      # CHOW MODE cranks the wall of bodies to the ceiling
		return m
	return 1.0


func abs_max_enemies() -> int:
	return ABS_MAX_ENEMIES


# --- overlays: banner / tint / HUD ------------------------------------------

func _build_banner() -> void:
	_banner_layer = CanvasLayer.new()
	_banner_layer.layer = 128
	add_child(_banner_layer)
	_banner_label = Label.new()
	_banner_label.align = Label.ALIGN_CENTER
	_banner_label.valign = Label.VALIGN_CENTER
	var f = load(BANNER_FONT)
	if f != null:
		_banner_label.add_font_override("font", f)
	_banner_label.modulate = Color(1, 1, 1, 0)
	_banner_layer.add_child(_banner_label)


func _show_banner(text: String, color: Color) -> void:
	if _banner_label == null:
		return
	var vp = _vp()
	_banner_label.text = text
	_banner_label.add_color_override("font_color", color)
	_banner_label.rect_size = Vector2(vp.x, 140)
	_banner_label.rect_position = Vector2(0, vp.y * 0.14)
	_banner_t = 2.2


func _banner_fade(delta: float) -> void:
	if _banner_t > 0.0:
		_banner_t -= delta
		if _banner_label != null:
			var a = clamp(_banner_t / 0.6, 0.0, 1.0)
			_banner_label.modulate = Color(1, 1, 1, a)


func _build_tint() -> void:
	_tint_layer = CanvasLayer.new()
	_tint_layer.layer = 120
	add_child(_tint_layer)
	_tint_rect = ColorRect.new()
	_tint_rect.color = Color(0.45, 1.0, 0.35, 0.05)
	_tint_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint_rect.visible = false
	_tint_layer.add_child(_tint_rect)


func _set_tint(on: bool) -> void:
	if _tint_rect == null:
		return
	if on:
		_tint_rect.rect_position = Vector2.ZERO
		_tint_rect.rect_size = _vp()
	_tint_rect.visible = on


func _flash_green() -> void:
	if _tint_rect == null:
		return
	_tint_rect.color = Color(0.45, 1.0, 0.35, 0.35)
	_set_tint(true)
	# Godot 3.5 Node has no create_tween(); ease the flash back in _update_hud via a meta timer.
	_tint_rect.set_meta("flash", 0.25)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 118
	add_child(_hud_layer)
	_meter_bg = ColorRect.new()
	_meter_bg.color = Color(0, 0, 0, 0.45)
	_meter_bg.visible = false
	_hud_layer.add_child(_meter_bg)
	_meter_fill = ColorRect.new()
	_meter_fill.color = COL_ON
	_meter_fill.visible = false
	_hud_layer.add_child(_meter_fill)
	_meter_label = Label.new()
	_meter_label.visible = false
	_meter_label.add_color_override("font_color", Color(1, 1, 1, 0.9))
	_hud_layer.add_child(_meter_label)


# Show a HIGH meter for BLAZED and a HUNGER meter for MUNCHIES (player 0).
func _update_hud() -> void:
	# fade the burst flash back down
	if _tint_rect != null and _tint_rect.has_meta("flash"):
		var ft = float(_tint_rect.get_meta("flash")) - get_process_delta_time()
		if ft <= 0.0:
			_tint_rect.color = Color(0.45, 1.0, 0.35, 0.05)
			_tint_rect.remove_meta("flash")
			_set_tint(_haze_wanted())
		else:
			_tint_rect.set_meta("flash", ft)

	var idx = 0
	var cid = _char_id(idx)
	var show := false
	var frac := 0.0
	var text := ""
	var col := COL_ON
	if cid == BLAZED and _st.has(idx):
		show = true
		frac = clamp(_st[idx].high / HIGH_MAX, 0.0, 1.0)
		text = "HIGH"
		col = COL_ON if frac < 0.999 else Color("ffe066")
	elif cid == MUNCHIES and _st.has(idx):
		show = true
		frac = clamp(_st[idx].hunger / HUNGER_MAX, 0.0, 1.0)
		text = "MUNCHIES"
		col = Color("ff7043") if frac < 0.25 else COL_ON
	if _meter_bg == null:
		return
	_meter_bg.visible = show
	_meter_fill.visible = show
	_meter_label.visible = show
	if not show:
		return
	var vp = _vp()
	var w = min(360.0, vp.x * 0.32)
	var h = 16.0
	var x = (vp.x - w) / 2.0
	var y = vp.y - 64.0
	_meter_bg.rect_position = Vector2(x - 2, y - 2)
	_meter_bg.rect_size = Vector2(w + 4, h + 4)
	_meter_fill.rect_position = Vector2(x, y)
	_meter_fill.rect_size = Vector2(w * frac, h)
	_meter_fill.color = col
	_meter_label.text = text
	_meter_label.rect_position = Vector2(x, y - 26)


# --- audio (music/SFX pass) --------------------------------------------------

func _build_audio() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = -14.0
	var loop = _load_wav(_audio("geeked_loop.wav"))
	if loop != null:
		loop.loop_mode = AudioStreamSample.LOOP_FORWARD
		loop.loop_begin = 0
		loop.loop_end = int(loop.data.size() / 2)  # 16-bit mono -> 2 bytes/frame
		_music_player.stream = loop
	add_child(_music_player)
	# LOFI COUCH-LOCK: a second, quieter track we crossfade up when you go still.
	_music_lofi = AudioStreamPlayer.new()
	_music_lofi.volume_db = -60.0
	var lofi = _load_wav(_audio("geeked_lofi.wav"))
	if lofi != null:
		lofi.loop_mode = AudioStreamSample.LOOP_FORWARD
		lofi.loop_begin = 0
		lofi.loop_end = int(lofi.data.size() / 2)
		_music_lofi.stream = lofi
	add_child(_music_lofi)
	_sfx_burst = _mk_sfx("sfx_burst.wav", -6.0)
	_sfx_toggle = _mk_sfx("sfx_toggle.wav", -8.0)
	_sfx_drop = _mk_sfx("sfx_drop.wav", -3.0)
	_sfx_chomp = _mk_sfx("sfx_chomp.wav", -6.0)
	_sfx_fart = _mk_sfx("sfx_fart.wav", -9.0)
	_sfx_level = _mk_sfx("sfx_level.wav", -7.0)
	_sfx_hit = _mk_sfx("sfx_hit.wav", -12.0)


func _mk_sfx(fname: String, db: float) -> AudioStreamPlayer:
	var p = AudioStreamPlayer.new()
	p.volume_db = db
	var s = _load_wav(_audio(fname))
	if s != null:
		p.stream = s
	add_child(p)
	return p


# Load a canonical 22050 Hz / 16-bit / mono WAV by slicing the 44-byte header and
# wrapping the raw PCM in an AudioStreamSample — works with NO Godot import step.
func _load_wav(path: String):
	var f = File.new()
	if not f.file_exists(path):
		return null
	if f.open(path, File.READ) != OK:
		return null
	var bytes = f.get_buffer(f.get_len())
	f.close()
	if bytes.size() <= 44:
		return null
	var pcm = bytes.subarray(44, bytes.size() - 1)
	var s = AudioStreamSample.new()
	s.format = AudioStreamSample.FORMAT_16_BITS
	s.mix_rate = 22050
	s.stereo = false
	s.data = pcm
	return s


func _audio(fname: String) -> String:
	return MOD_DIR + "/assets/audio/" + fname


# Loop the geeked track while a GEEKED char is active or the amp is on; stop otherwise.
func _update_music() -> void:
	if _music_player == null or _music_player.stream == null:
		return
	var want = _haze_wanted()
	if want and not _music_player.playing:
		_music_player.play()
	elif not want and _music_player.playing:
		_music_player.stop()
	_update_lofi()


# COUCH LOCK only: when you go still the room "melts" into the lofi track (it fades
# up + the main loop ducks); moving ramps the main beat back. No-ops gracefully if
# geeked_lofi.wav is absent, or for any non-COUCH-LOCK run.
func _update_lofi() -> void:
	if _music_lofi == null or _music_lofi.stream == null:
		return
	var couch := false
	for i in _active_indices():
		if _char_id(i) == COUCHLOCK:
			couch = true
			break
	if not (couch and _haze_wanted()):
		if _music_lofi.playing:
			_music_lofi.stop()
		if _music_player != null:
			_music_player.volume_db = lerp(_music_player.volume_db, -14.0, 0.1)
		return
	if not _music_lofi.playing:
		_music_lofi.play()
	var still = bool(_state(0).turret_on)   # COUCH LOCK arms its turret exactly when still
	var t_lofi = -6.0 if still else -60.0
	var t_main = -34.0 if still else -14.0
	_music_lofi.volume_db = lerp(_music_lofi.volume_db, t_lofi, 0.06)
	if _music_player != null:
		_music_player.volume_db = lerp(_music_player.volume_db, t_main, 0.06)


func _play_sfx(p: AudioStreamPlayer) -> void:
	if p != null and p.stream != null:
		p.play()


# --- helpers -----------------------------------------------------------------

func _haze_wanted() -> bool:
	return enabled or chow_on or _any_geeked_active()


func _any_geeked_active() -> bool:
	if not _run_active():
		return false
	for i in range(RunData.get_player_count()):
		if _char_id(i) in GEEKED_CHARS:
			return true
	return false


func _active_indices() -> Array:
	var out := []
	if _run_active():
		for i in range(RunData.get_player_count()):
			out.push_back(i)
	return out


func _run_active() -> bool:
	return RunData != null and RunData.players_data != null and RunData.players_data.size() > 0


func _player_effects(i: int):
	if RunData != null and RunData.has_method("get_player_effects"):
		return RunData.get_player_effects(i)
	return null


func _char_id(i: int) -> String:
	if RunData == null or not RunData.has_method("get_player_character"):
		return ""
	var cd = RunData.get_player_character(i)
	if cd == null:
		return ""
	return str(cd.my_id) if ("my_id" in cd) else ""


func _vp() -> Vector2:
	var vp = get_viewport()
	if vp != null:
		return vp.get_visible_rect().size
	return Vector2(1920, 1080)


func _hash(s: String) -> int:
	return Keys.generate_hash(s)


# --- amp persistence ---------------------------------------------------------

func _save_amp() -> void:
	var f = File.new()
	if f.open(AMP_SAVE, File.WRITE) == OK:
		f.store_line("1" if enabled else "0")
		f.close()


func _load_amp() -> void:
	var f = File.new()
	if f.file_exists(AMP_SAVE) and f.open(AMP_SAVE, File.READ) == OK:
		var line = f.get_line()
		f.close()
		enabled = (line.strip_edges() == "1")
	# don't apply here (no run yet); on_player_ready re-applies if enabled.


# =============================================================================
# ENJOYMENT LAYER  ·  implementation (all on proven primitives)
# =============================================================================

# --- toggles -----------------------------------------------------------------

func _toggle_chow() -> void:
	chow_on = not chow_on
	perf_scale = 1.0
	_fps_smooth = 60.0
	for i in _active_indices():
		if chow_on:
			_temp_add(CHOW_PAYLOAD, i)
		else:
			_temp_remove(CHOW_PAYLOAD, i)
	if chow_on:
		_show_banner(">>> CHOW MODE -- EAT THE HORDE <<<", COL_ON)
		_spawn_fireworks()
		_play_sfx(_sfx_level)   # triumphant ascending arp on ignition
	else:
		_show_banner("...chow off...", COL_OFF)
		_play_sfx(_sfx_toggle)
	_set_tint(_haze_wanted())


func _toggle_trippy() -> void:
	trippy_on = not trippy_on
	_show_banner(">>> TRIPPY <<<" if trippy_on else "...un-trippy...", COL_ON if trippy_on else COL_OFF)
	_play_sfx(_sfx_toggle)


# --- TRIPPY: fullscreen chromatic-aberration + wave shader -------------------

func _build_trippy() -> void:
	_trippy_layer = CanvasLayer.new()
	_trippy_layer.layer = 122          # above the game + haze tint, below the banner
	add_child(_trippy_layer)
	_trippy_rect = ColorRect.new()
	_trippy_rect.color = Color(1, 1, 1, 1)
	_trippy_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trippy_rect.visible = false
	var src = """
shader_type canvas_item;
uniform float amount = 0.0;
uniform float t = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	uv.x += sin(uv.y * 16.0 + t * 2.0) * 0.006 * amount;
	uv.y += cos(uv.x * 14.0 - t * 1.7) * 0.004 * amount;
	float ca = 0.006 * amount;
	vec4 c;
	c.r = texture(SCREEN_TEXTURE, uv + vec2(ca, 0.0)).r;
	c.g = texture(SCREEN_TEXTURE, uv).g;
	c.b = texture(SCREEN_TEXTURE, uv - vec2(ca, 0.0)).b;
	c.a = 1.0;
	COLOR = c;
}
"""
	var sh = Shader.new()
	sh.code = src
	var mat = ShaderMaterial.new()
	mat.shader = sh
	_trippy_rect.material = mat
	_trippy_layer.add_child(_trippy_rect)


func _update_trippy(delta: float) -> void:
	if _trippy_rect == null:
		return
	var target = 1.0 if (trippy_on and _haze_wanted()) else 0.0
	_trippy_amt = lerp(_trippy_amt, target, clamp(delta * 4.0, 0.0, 1.0))
	if _trippy_amt < 0.01 and target == 0.0:
		if _trippy_rect.visible:
			_trippy_rect.visible = false
		return
	_trippy_rect.visible = true
	_trippy_rect.rect_position = Vector2.ZERO
	_trippy_rect.rect_size = _vp()
	var mat = _trippy_rect.material
	if mat != null:
		# breathe the warp with the beat so it pulses on the music.
		var beat = fmod(_beat_t * (BEAT_BPM / 60.0), 1.0)
		var pulse = 0.72 + 0.28 * pow(1.0 - beat, 2.0)
		mat.set_shader_param("amount", _trippy_amt * pulse)
		mat.set_shader_param("t", _beat_t)


# --- DOPAMINE FIREWORKS (screen-space one-shot burst) ------------------------

func _build_fireworks() -> void:
	_fw = CPUParticles2D.new()
	_fw.emitting = false
	_fw.one_shot = true
	_fw.explosiveness = 1.0
	_fw.amount = 40
	_fw.lifetime = 0.9
	_fw.direction = Vector2(0, -1)
	_fw.spread = 180.0
	_fw.gravity = Vector2(0, 520)
	_fw.initial_velocity = 430.0
	_fw.initial_velocity_random = 0.6
	_fw.scale_amount = 3.0
	_fw.scale_amount_random = 0.6
	_fw.color = COL_ON
	_fw.texture = _dot_texture()
	if _banner_layer != null:
		_banner_layer.add_child(_fw)
	else:
		add_child(_fw)


func _spawn_fireworks() -> void:
	if _fw == null:
		return
	var vp = _vp()
	_fw.position = Vector2(vp.x * 0.5, vp.y * 0.4)
	_fw.restart()
	_fw.emitting = true


# --- COMBO -> SLOW-MO PEAK ---------------------------------------------------

func _combo_peak(combo: int) -> void:
	# every milestone: a light banner + a subtle tick (cheap, never spammy).
	_show_banner("COMBO x%d" % combo, Color("ffe066"))
	_play_sfx(_sfx_hit)
	# bullet-time + fireworks + bass drop are the RARE payoff — gated so a dense
	# horde can't turn the slow-mo into a constant stutter.
	var now = OS.get_ticks_msec()
	if now - _last_peak_ms >= SLOWMO_COOLDOWN_MS:
		_last_peak_ms = now
		Engine.time_scale = SLOWMO_SCALE
		_slowmo_end_ms = now + SLOWMO_MS
		_slowmo_on = true
		_flash_green()
		_spawn_fireworks()
		_play_sfx(_sfx_drop)


# --- ambient drivers: combo decay / giggles / munchies rain ------------------

func _update_enjoyment(delta: float) -> void:
	var s0 = _state(0)
	if s0.combo > 0:
		s0.combo_t -= delta
		if s0.combo_t <= 0.0:
			s0.combo = 0
	_giggle_t -= delta
	if _giggle_t <= 0.0:
		_giggle_t = rand_range(GIGGLE_MIN, GIGGLE_MAX)
		_giggle_now()
	_rain_t -= delta
	if _rain_t <= 0.0:
		_rain_t = rand_range(RAIN_MIN, RAIN_MAX)
		_spawn_food()
	_update_food(delta)


func _giggle_now() -> void:
	var line = GIGGLE_LINES[randi() % GIGGLE_LINES.size()]
	_show_banner(line, Color("d7c6ff"))
	if randf() < 0.4:
		_play_sfx(_sfx_fart)


# --- BASS-REACTIVE HAZE ------------------------------------------------------

func _update_beat_haze(delta: float) -> void:
	if _tint_rect == null or not _tint_rect.visible:
		return
	if _tint_rect.has_meta("flash"):
		return                      # let a flash / calm-breath own the color briefly
	var s0 = _state(0)
	s0.kick = max(0.0, s0.kick - HAZE_KICK_DECAY * delta)
	var beat = fmod(_beat_t * (BEAT_BPM / 60.0), 1.0)
	var pulse = pow(1.0 - beat, 2.0)                 # a soft thump each beat
	var a = HAZE_BASE_A + HAZE_PULSE_A * pulse + HAZE_KICK_A * s0.kick
	_tint_rect.color = Color(0.45, 1.0, 0.35, clamp(a, 0.0, 0.5))


# --- MUNCHIES RAIN -----------------------------------------------------------

func _spawn_food() -> void:
	var p = _first_player()
	if p == null or not ("global_position" in p):
		return
	var world = p.get_parent()
	if world == null:
		return
	var spr = Sprite.new()
	var tex = _food_texture(RAIN_FOODS[randi() % RAIN_FOODS.size()])
	if tex != null:
		spr.texture = tex
		var tw = max(1, tex.get_width())
		var sc = 48.0 / float(tw)
		spr.scale = Vector2(sc, sc)
	spr.z_index = 40
	world.add_child(spr)
	var px = p.global_position.x + rand_range(-320.0, 320.0)
	var py = p.global_position.y - rand_range(360.0, 540.0)
	spr.global_position = Vector2(px, py)
	spr.set_meta("vy", RAIN_FALL * rand_range(0.85, 1.35))
	_food.push_back(spr)


func _update_food(delta: float) -> void:
	if _food.empty():
		return
	var p = _first_player()
	if p == null:
		for f in _food:
			if is_instance_valid(f):
				f.queue_free()
		_food.clear()
		return
	var has_pos = ("global_position" in p)
	var i = _food.size() - 1
	while i >= 0:
		var spr = _food[i]
		if not is_instance_valid(spr):
			_food.remove(i)
			i -= 1
			continue
		var vy = float(spr.get_meta("vy")) if spr.has_meta("vy") else RAIN_FALL
		var gp = spr.global_position
		gp.y += vy * delta
		spr.global_position = gp
		spr.rotation += delta * 1.6
		if has_pos:
			if gp.distance_to(p.global_position) <= RAIN_CATCH:
				_on_food_caught(p, spr)
				_food.remove(i)
				i -= 1
				continue
			if gp.y > p.global_position.y + 950.0:
				spr.queue_free()
				_food.remove(i)
				i -= 1
				continue
		i -= 1


func _on_food_caught(p, spr) -> void:
	var pos = spr.global_position
	var world = spr.get_parent()
	spr.queue_free()
	_feed(p, RAIN_HEAL)
	_play_sfx(_sfx_chomp)
	var idx = p.player_index if ("player_index" in p) else 0
	var s = _state(idx)
	s.hunger = min(HUNGER_MAX, s.hunger + HUNGER_FEED_FLAT)   # also feeds MUNCHIES
	_world_burst(pos, world, Color("ffd166"), 14)


# Heal HP the same guarded way _starve_tick drains it (floored/capped, killable).
func _feed(p, amount: int) -> void:
	if not ("current_stats" in p) or p.current_stats == null:
		return
	if p.get("dead"):
		return
	var hp = int(p.current_stats.health)
	var maxh = int(p.max_stats.health) if ("max_stats" in p and p.max_stats != null) else hp + amount
	var nh = min(maxh, hp + amount)
	p.current_stats.health = nh
	if p.has_signal("health_updated"):
		p.emit_signal("health_updated", p, nh, maxh)


# =============================================================================
# PER-CHARACTER SIGNATURES  (self-buff + a bespoke visual/audio tell)
# =============================================================================

# Idle `every` seconds, then apply `payload` for `dur`, with a banner + optional
# flash on ignition. One GEEKED character is ever active at a time, so the single
# sig_* slot on player-0 state is safe.
func _periodic_pulse(idx: int, delta: float, every: float, dur: float, payload: Dictionary, label: String, color: Color, flash: bool) -> void:
	var s = _state(idx)
	if s.sig_on:
		s.sig_left -= delta
		if s.sig_left <= 0.0:
			if s.sig_payload != null:
				_temp_remove(s.sig_payload, idx)
			s.sig_on = false
			s.sig_payload = null
			s.sig_cd = every
	else:
		s.sig_cd -= delta
		if s.sig_cd <= 0.0:
			s.sig_payload = payload
			_temp_add(payload, idx)
			s.sig_on = true
			s.sig_left = dur
			if label != "":
				_show_banner(label, color)
			if flash:
				_flash_green()


func _update_the_plug(p, idx: int, delta: float) -> void:
	_periodic_pulse(idx, delta, PLUG_EVERY, PLUG_DUR, PLUG_PULSE, "THE PLUG: RE-UP $$$", Color("ffe066"), false)


func _update_paranoia(p, idx: int, delta: float) -> void:
	_periodic_pulse(idx, delta, PARANOIA_EVERY, PARANOIA_DUR, PARANOIA_PULSE, "PARANOIA: THEY'RE WATCHING", Color("ff6b6b"), true)


func _update_snackwave(p, idx: int, delta: float) -> void:
	_periodic_pulse(idx, delta, SNACK_EVERY, SNACK_DUR, SNACK_PULSE, "SNACKWAVE: SURGE", COL_ON, false)


func _update_lightweight(p, idx: int, delta: float) -> void:
	_periodic_pulse(idx, delta, LIGHT_EVERY, LIGHT_DUR, LIGHT_PULSE, ">>> GREENED OUT <<<", Color("b5ffb0"), true)


func _update_haze_char(p, idx: int, delta: float) -> void:
	_periodic_pulse(idx, delta, HAZE_EVERY, HAZE_DUR, HAZE_PULSE, "HAZE: SMOKE 'EM", COL_ON, false)
	# SIGNATURE: a slow green smoke cloud that constantly drifts off you.
	var cloud = _ensure_trail(p, "GeekedHazeCloud", Color(0.5, 0.95, 0.4, 0.5), 22, 1.5, 44.0, 18.0, -55.0)
	if cloud != null:
		cloud.emitting = true


func _update_muncher(p, idx: int, delta: float) -> void:
	var was_on = _state(idx).sig_on
	_periodic_pulse(idx, delta, MUNCHER_EVERY, MUNCHER_DUR, MUNCHER_PULSE, "THE MUNCHER: GROUND SLAM", Color("ffd166"), true)
	var s = _state(idx)
	if s.sig_on and not was_on and is_instance_valid(p) and ("global_position" in p):
		_world_burst(p.global_position, p.get_parent(), Color("ffd166"), 26)


func _update_kush(p, idx: int, delta: float) -> void:
	var s = _state(idx)
	s.kush_t += delta
	if s.kush_t >= KUSH_EVERY:
		s.kush_t = 0.0
		_feed(p, KUSH_HEAL)
		# a soft calm-blue breath instead of the green thump.
		if _tint_rect != null:
			_tint_rect.color = Color(0.4, 0.85, 1.0, 0.16)
			_tint_rect.set_meta("flash", 0.3)
			_set_tint(true)


func _update_cottonmouth(p, idx: int, delta: float) -> void:
	if not ("global_position" in p):
		return
	var s = _state(idx)
	var moved = p.global_position.distance_to(s.cotton_last) > STILL_EPS
	s.cotton_last = p.global_position
	if moved:
		# dry-eye focus breaks -> shed every stack.
		while s.cotton_stack > 0:
			_temp_remove(COTTON_STEP, idx)
			s.cotton_stack -= 1
		s.cotton_still_t = 0.0
	else:
		s.cotton_still_t += delta
		if s.cotton_still_t >= COTTON_STACK_EVERY and s.cotton_stack < COTTON_MAX_STACK:
			s.cotton_still_t = 0.0
			s.cotton_stack += 1
			_temp_add(COTTON_STEP, idx)
			if s.cotton_stack == COTTON_MAX_STACK:
				_show_banner("COTTONMOUTH: LOCKED IN", COL_ON)


# =============================================================================
# PARTICLE / TEXTURE HELPERS
# =============================================================================

# Ensure a persistent world-space CPUParticles2D trail child on the player.
func _ensure_trail(p, node_name: String, color: Color, amount: int, lifetime: float, scale_amt: float, vel := 24.0, grav_y := 0.0) -> CPUParticles2D:
	if not is_instance_valid(p):
		return null
	var t = p.get_node_or_null(node_name)
	if t == null:
		t = CPUParticles2D.new()
		t.name = node_name
		t.local_coords = false          # leaves a trail in world space as you move
		t.amount = amount
		t.lifetime = lifetime
		t.explosiveness = 0.0
		t.direction = Vector2(0, -1)
		t.spread = 180.0
		t.initial_velocity = vel
		t.initial_velocity_random = 0.7
		t.gravity = Vector2(0, grav_y)
		t.scale_amount = scale_amt
		t.scale_amount_random = 0.5
		t.color = color
		t.texture = _dot_texture()
		t.z_index = 30
		t.emitting = false
		p.add_child(t)
	return t


# One-shot world-space burst at `pos` under `parent`, auto-freed after it finishes.
func _world_burst(pos: Vector2, parent, color: Color, amount: int) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var b = CPUParticles2D.new()
	b.emitting = false
	b.one_shot = true
	b.local_coords = false
	b.amount = amount
	b.lifetime = 0.7
	b.explosiveness = 1.0
	b.direction = Vector2(0, -1)
	b.spread = 180.0
	b.initial_velocity = 260.0
	b.initial_velocity_random = 0.6
	b.gravity = Vector2(0, 320)
	b.scale_amount = 3.0
	b.color = color
	b.texture = _dot_texture()
	b.z_index = 45
	parent.add_child(b)
	b.global_position = pos
	b.restart()
	b.emitting = true
	var tm = get_tree().create_timer(1.1)
	if tm != null:
		var _e = tm.connect("timeout", b, "queue_free")


# Cached soft radial dot so every particle system reads as a glowing mote.
func _dot_texture():
	if _dot_tex != null:
		return _dot_tex
	var sz = 16
	var img = Image.new()
	img.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.lock()
	var c = Vector2(sz * 0.5, sz * 0.5)
	for y in range(sz):
		for x in range(sz):
			var d = Vector2(x + 0.5, y + 0.5).distance_to(c) / (sz * 0.5)
			var a = clamp(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.unlock()
	var t = ImageTexture.new()
	t.create_from_image(img, Texture.FLAG_FILTER)
	_dot_tex = t
	return _dot_tex


func _first_player():
	for p in _players:
		if is_instance_valid(p):
			return p
	return null


func _food_texture(rel: String):
	if _food_tex.has(rel):
		return _food_tex[rel]
	var t = null
	if mod_dir_path != "":
		var path = mod_dir_path.plus_file("assets/" + rel)
		var img = Image.new()
		if img.load(path) == OK:
			t = ImageTexture.new()
			t.create_from_image(img, 0)
	_food_tex[rel] = t
	return t
