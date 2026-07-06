extends Node

# =============================================================================
# Gavilan-GEEKED  ·  mod_main
# -----------------------------------------------------------------------------
# GEEKED — a stoner/geek DLC-flavored expansion for Brotato v1.1.15.4 (Godot 3.5).
# It adds four brand-new selectable characters (BLAZED / MUNCHIES / BRAIN FOG /
# COUCH LOCK), three signature weapons, a GEEKED weapon tier, geek-themed items,
# a governed wall-of-mobs, and geek-themed boss theming. It is decoupled from the
# ShopAdvisor mod and from Project Sprout's co-op netcode: single-player only.
#
# OPT-IN: the base game is 100% untouched unless you PICK a GEEKED character, or
# press the global amp key (F10 — F9/F8 are left free for the ShopAdvisor mod).
#
# IMPORTANT (why no ModLoaderMod / ModLoaderLog here): this is an *unpacked* mod,
# so Godot's boot-time global-class scan parses every loose .gd file in the mod.
# Referencing the ModLoader's global classes (ModLoaderMod / ModLoaderLog) by name
# makes that scan resolve them, which trips the ModLoader's own cyclic reference in
# api/log.gd and stops the mod from loading. So we resolve the ModLoader API at
# RUNTIME via load() and log with plain print(). Nothing global-class of the
# ModLoader is referenced at parse time. (This is the exact pattern proven by the
# sibling Gavilan-ShopAdvisor mod.)
# =============================================================================

const MOD_ID := "Gavilan-GEEKED"
const UNPACKED_DIR := "res://mods-unpacked/"
const MODLOADER_API := "res://addons/mod_loader/api/mod.gd"
const DBG_PATH := "user://gavilan_geeked_debug.log"

var mod_dir_path := ""
var extensions_dir_path := ""


func _init() -> void:
	mod_dir_path = UNPACKED_DIR.plus_file(MOD_ID)
	extensions_dir_path = mod_dir_path.plus_file("extensions")

	_dbg("=== GEEKED boot ===", true)
	_diagnose_loads()            # which of our runtime scripts parse OK?
	_install_script_extensions() # gameplay hooks (player + spawner)
	_add_brain_node()            # per-character mechanics + amp + haze + horde
	# Content registration is DEFERRED to the first frame (see _process). In
	# project.godot's autoload order ModLoader is #6 but Utils / ItemService /
	# WeaponService are #7+, so they are NOT ready while the mod is being init'd.
	# load()ing a base weapon/boss resource here runs WeaponStats._init ->
	# Utils.convert_to_hash_array() on a not-yet-ready autoload and HARD-crashes
	# the game (silent: Godot's stdout log never flushes). By the first processed
	# frame every autoload is up and load()/duplicate() are safe.

	_dbg("init done (content registration deferred to first frame)")
	print("[%s] init done" % MOD_ID)


# One-shot: register all content on the first processed frame, when every autoload
# (Utils / ItemService / ProgressData / Keys / WeaponService) is guaranteed ready.
# Defining _process auto-enables idle processing once we're in the scene tree.
var _content_registered := false
func _process(_delta: float) -> void:
	if _content_registered:
		return
	_content_registered = true
	set_process(false)
	_register_content()


func _ready() -> void:
	print("[%s] ready" % MOD_ID)


# --- content registration ---------------------------------------------------

func _register_content() -> void:
	var content_script = load(mod_dir_path.plus_file("content/geeked_content.gd"))
	if content_script == null or not content_script.can_instance():
		_dbg("content script FAILED to load/compile -- NO content registered")
		return
	var content = content_script.new()
	content.mod_dir_path = mod_dir_path
	content.logger = self
	var summary = content.register_all()
	_dbg("content registered: %s" % str(summary))


# --- script extensions ------------------------------------------------------

func _install_script_extensions() -> void:
	var mod_api = load(MODLOADER_API)
	if mod_api == null:
		_dbg("MODLOADER_API null -- cannot install script extensions")
		return
	var extensions := [
		"entities/units/player/player.gd",  # registers the player with the brain each wave
		"global/entity_spawner.gd",          # raises the on-screen enemy cap (the wall of bodies)
	]
	for ext in extensions:
		var p = extensions_dir_path.plus_file(ext)
		mod_api.install_script_extension(p)
		_dbg("installed extension %s" % ext)


# --- brain node -------------------------------------------------------------
# Persistent, scene-independent node parked at
# /root/ModLoader/Gavilan-GEEKED/GeekedBrain. The player/spawner extensions reach
# it there. It runs the per-character mechanics, the F10 global amp, the green
# haze, the horde perf-governor, and boss theming. Dormant unless a GEEKED
# character is active or the amp is toggled on.
func _add_brain_node() -> void:
	var brain_script = load(mod_dir_path.plus_file("brains/geeked_brain.gd"))
	if brain_script == null or not brain_script.can_instance():
		_dbg("GeekedBrain script FAILED to load/compile -- skipping")
		return
	var brain = brain_script.new()
	brain.name = "GeekedBrain"
	if "mod_dir_path" in brain:
		brain.mod_dir_path = mod_dir_path  # so the brain can load boss portrait art
	add_child(brain)
	_dbg("GeekedBrain node added")


# --- diagnostics / logging --------------------------------------------------

# Test-load each runtime script; load() returns null on a parse error, so this
# names the exact broken file at boot (no run needed).
func _diagnose_loads() -> void:
	for name in ["content/geeked_content.gd", "brains/geeked_brain.gd", "rigs/geeked_rig.gd", \
			"extensions/entities/units/player/player.gd", "extensions/global/entity_spawner.gd"]:
		var s = load(mod_dir_path.plus_file(name))
		# load() returns a NON-null resource even for a script with a compile error,
		# so also check can_instance() -> otherwise a broken script reads as "OK".
		var status = "OK"
		if s == null:
			status = "NULL (failed to load)"
		elif not s.can_instance():
			status = "BROKEN (compile error)"
		_dbg("load %s -> %s" % [name, status])


# Self-flushing debug log (godot.log flushes lazily, and a parse error in a
# runtime-loaded script fails silently). Writes to
# %APPDATA%/Brotato/gavilan_geeked_debug.log.
func _dbg(msg, truncate := false) -> void:
	var f = File.new()
	var mode = File.READ_WRITE
	if truncate or not f.file_exists(DBG_PATH):
		mode = File.WRITE
	if f.open(DBG_PATH, mode) == OK:
		f.seek_end()
		f.store_line(str(msg))
		f.close()
