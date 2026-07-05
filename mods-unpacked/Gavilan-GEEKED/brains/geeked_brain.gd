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
var _sfx_burst: AudioStreamPlayer = null
var _sfx_toggle: AudioStreamPlayer = null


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
	print("[GeekedBrain] ready -- F10 = GEEKED AMP; pick a GEEKED character to get geeked (bosses_ok=%s)" % str(_bosses_ok))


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
		}
	return _st[idx]


# --- input (F10 amp) ---------------------------------------------------------

func _input(event) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.scancode == AMP_KEY:
		toggle_amp()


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
	if "global_position" in p:
		s.last_pos = p.global_position
		s.z_last_pos = p.global_position
	# re-apply the F10 amp if it's on (fresh effects dict each run).
	if enabled:
		_amp_apply_index(idx)
		if p.has_method("update_player_stats"):
			p.update_player_stats(false)
	# MUNCHIES: wire the heal signal so fighting = feeding. The player node is fresh
	# each wave, so guard on THIS node's connection (not a persistent flag). The
	# `healed` signal already carries player_index, so no bind is needed.
	var cid = _char_id(idx)
	if cid == MUNCHIES and p.has_signal("healed") and not p.is_connected("healed", self, "_on_player_healed"):
		var _err = p.connect("healed", self, "_on_player_healed")
	_set_tint(_haze_wanted())


# Kill hook, fed by the entity_spawner extension (enemy_number_updated deltas).
func on_enemy_gone(n: int = 1) -> void:
	if n <= 0:
		return
	for i in _active_indices():
		if _char_id(i) == BLAZED:
			var s = _state(i)
			s.high = min(HIGH_MAX, s.high + HIGH_KILL_GAIN * n)


# --- per-frame ---------------------------------------------------------------

func _process(delta: float) -> void:
	_banner_fade(delta)

	if enabled or _any_geeked_active():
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
			BLAZED:    _update_blazed(p, idx, delta)
			MUNCHIES:  _update_munchies(p, idx, delta)
			BRAINFOG:  _update_brainfog(p, idx, delta)
			COUCHLOCK: _update_couchlock(p, idx, delta)
			COMEDOWN:  _update_comedown(p, idx, delta)
			ZOOMER:    _update_zoomer(p, idx, delta)
			DAZED:     _update_brainfog(p, idx, delta)  # aliased chaos rolls

	_update_hud()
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
	var lbl = Label.new()
	lbl.text = BOSS_NAMES[_boss_name_i % BOSS_NAMES.size()]
	_boss_name_i += 1
	lbl.add_color_override("font_color", COL_ON)
	lbl.rect_position = Vector2(-40, -90)
	var f = load(BANNER_FONT)
	if f != null:
		lbl.add_font_override("font", f)
		lbl.rect_scale = Vector2(0.35, 0.35)
	e.add_child(lbl)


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
	if enabled or _any_geeked_active():
		return ENEMY_CAP_MULT * perf_scale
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
	_sfx_burst = _mk_sfx("sfx_burst.wav", -6.0)
	_sfx_toggle = _mk_sfx("sfx_toggle.wav", -8.0)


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


func _play_sfx(p: AudioStreamPlayer) -> void:
	if p != null and p.stream != null:
		p.play()


# --- helpers -----------------------------------------------------------------

func _haze_wanted() -> bool:
	return enabled or _any_geeked_active()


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
