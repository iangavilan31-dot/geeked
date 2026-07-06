extends Node2D

# =============================================================================
# GEEKED · geeked_rig
# -----------------------------------------------------------------------------
# A code-driven CUTOUT RIG that replaces a GEEKED character's vanilla potato
# sprite with a unique, fully-animated multi-part body (body + two arms + two
# legs) built from the mod's assets/rigs/<key>/*.png. Pure runtime Sprites +
# procedural motion — NO .tscn/.tres authoring (robust to build without a Godot
# editor / playtest), deterministic, and easy to tune.
#
# Purely additive + FAIL-SAFE: if the char isn't GEEKED, or its part PNGs are
# missing, or anything can't load, the rig frees itself and the vanilla body is
# left 100% untouched. Installed by the player.gd extension.
#
# PARSE-SAFETY: no ModLoader global classes; only engine types (Sprite / Image /
# ImageTexture) + duck-typed access to the passed-in player. See mod_main header.
#
# All visual numbers are named constants below — after a playtest, tune here.
# =============================================================================

# ---- tuning (tweak after seeing it in-game) --------------------------------
const TARGET_BODY_H := 62.0   # on-screen body height in px (vanilla potato ~50-62)
const LEG_SPREAD := 0.20      # legs out from center  (× body width)
const LEG_DROP   := 0.40      # legs below body center (× body height)
const ARM_SPREAD := 0.46      # arms out from center  (× body width)
const ARM_RISE   := 0.00      # arms vertical offset  (× body height)
const BOB_IDLE   := 1.6       # idle body bob amplitude (px, pre-scale)
const BOB_MOVE   := 3.4       # moving body bob amplitude (px, pre-scale)
const LEG_SWING  := 12.0      # moving leg swing (degrees)
const ARM_SWAY   := 4.0       # arm idle sway (degrees)
const LEAN_MOVE  := 5.0       # forward body lean while moving (degrees)
const STILL_EPS  := 3.0       # movement threshold (px) — matches the brain idiom

var player = null
var mod_dir_path := ""
var char_key := ""

var _body = null
var _arm_f = null
var _arm_b = null
var _leg_l = null
var _leg_r = null
var _hidden := []             # vanilla nodes we hid (restored on exit)
var _t := 0.0
var _last_pos := Vector2.ZERO
var _facing := 1.0
var _bw := 40.0
var _bh := 62.0
var _base_scale := 1.0
var _ok := false
var _logged_first := false


func setup(p, dir_path: String, key: String) -> void:
	player = p
	mod_dir_path = dir_path
	char_key = key


func _gdbg(m) -> void:
	var f = File.new()
	if f.open("user://gavilan_geeked_debug.log", File.READ_WRITE) == OK:
		f.seek_end()
		f.store_line("[rig] " + str(m))
		f.close()


func _ready() -> void:
	_gdbg("rig _ready build start key=" + char_key)
	if not _build():
		_gdbg("rig _build FAILED (no body png) -> free")
		queue_free()
		return
	_ok = true
	_gdbg("rig _build OK dims=%sx%s scale=%s" % [str(_bw), str(_bh), str(_base_scale)])
	if player != null and ("global_position" in player):
		_last_pos = player.global_position


# ---- build ------------------------------------------------------------------

func _tex(rel: String):
	var img = Image.new()
	if img.load(mod_dir_path.plus_file("assets/rigs/" + char_key + "/" + rel)) != OK:
		return null
	var t = ImageTexture.new()
	t.create_from_image(img, 0)   # flags=0 -> crisp pixel art, no filtering
	return t


func _mk(tex, z: int):
	var s = Sprite.new()
	s.texture = tex
	s.z_index = z
	s.z_as_relative = true
	s.centered = true
	add_child(s)
	return s


func _build() -> bool:
	var body_t = _tex("body.png")
	if body_t == null:
		return false   # no body -> nothing to build; vanilla stays
	_bw = float(body_t.get_width())
	_bh = float(body_t.get_height())
	_base_scale = TARGET_BODY_H / max(1.0, _bh)
	self.scale = Vector2(_base_scale, _base_scale)   # uniform-scale the whole rig

	var arm_b_t = _tex("arm_back.png")
	var arm_f_t = _tex("arm_front.png")
	var leg_t = _tex("leg.png")

	# draw order (z, relative to this rig): back arm < legs < body < front arm
	if arm_b_t != null:
		_arm_b = _mk(arm_b_t, -2)
		_arm_b.position = Vector2(-_bw * ARM_SPREAD, _bh * ARM_RISE)
	if leg_t != null:
		_leg_l = _mk(leg_t, -1)
		_leg_l.position = Vector2(-_bw * LEG_SPREAD, _bh * LEG_DROP)
		_leg_r = _mk(leg_t, -1)
		_leg_r.position = Vector2(_bw * LEG_SPREAD, _bh * LEG_DROP)
		_leg_r.flip_h = true
	_body = _mk(body_t, 0)
	if arm_f_t != null:
		_arm_f = _mk(arm_f_t, 2)
		_arm_f.position = Vector2(_bw * ARM_SPREAD, _bh * ARM_RISE)

	_hide_vanilla()
	return true


func _hide_vanilla() -> void:
	# Hide the vanilla potato body + legs so only our rig shows. Keep shadow +
	# highlight (grounding + selection outline). Stored so we can restore on exit.
	if player == null:
		return
	for path in ["Animation/Sprite", "Animation/Legs"]:
		var n = player.get_node_or_null(path)
		if n != null and ("visible" in n) and n.visible:
			n.visible = false
			_hidden.push_back(n)


func _restore_vanilla() -> void:
	for n in _hidden:
		if is_instance_valid(n) and ("visible" in n):
			n.visible = true
	_hidden = []


func _exit_tree() -> void:
	_restore_vanilla()


# ---- animate ----------------------------------------------------------------

func _process(delta: float) -> void:
	if not _ok or player == null or not is_instance_valid(player):
		return
	if not _logged_first:
		_logged_first = true
		_gdbg("rig first _process ok")
	_t += delta

	var moving := false
	if "global_position" in player:
		var pos = player.global_position
		var d = pos - _last_pos
		moving = d.length() > STILL_EPS
		if abs(d.x) > 0.5:
			_facing = 1.0 if d.x >= 0.0 else -1.0
		_last_pos = pos

	# face movement direction by mirroring the whole rig on X
	self.scale.x = _base_scale * _facing

	var spd = 9.0 if moving else 3.0
	var wave = sin(_t * spd)
	var bob = wave * (BOB_MOVE if moving else BOB_IDLE)

	if _body != null:
		_body.position.y = bob

	# forward lean while moving (mirror handles left/right symmetry)
	var want_lean = LEAN_MOVE if moving else 0.0
	self.rotation_degrees = lerp(self.rotation_degrees, want_lean, 0.25)

	# legs alternate-swing while moving, settle to 0 when idle
	var swing = (wave * LEG_SWING) if moving else lerp(_leg_swing_now(), 0.0, 0.3)
	if _leg_l != null:
		_leg_l.rotation_degrees = swing
	if _leg_r != null:
		_leg_r.rotation_degrees = -swing

	# arms: gentle life; back arm counter-swings, front arm bobs opposite
	if _arm_b != null:
		_arm_b.rotation_degrees = -swing * 0.4 + wave * ARM_SWAY
	if _arm_f != null:
		_arm_f.position.y = _bh * ARM_RISE + bob * 0.5
		_arm_f.rotation_degrees = sin(_t * spd + PI) * ARM_SWAY


func _leg_swing_now() -> float:
	return _leg_l.rotation_degrees if _leg_l != null else 0.0
