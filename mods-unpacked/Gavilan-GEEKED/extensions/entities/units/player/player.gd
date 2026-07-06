extends "res://entities/units/player/player.gd"

# =============================================================================
# GEEKED  ·  player extension
# -----------------------------------------------------------------------------
# Purely additive: registers the live player with the GeekedBrain each wave so the
# brain can run the per-character mechanics (and re-apply the F10 amp if it's on).
# When no GEEKED character is active and the amp is off, this is a no-op beyond a
# cheap register/unregister — vanilla behaviour untouched.
#
# Boot-scan rule (see mod_main.gd): no ModLoader global classes referenced here.
# =============================================================================

const BRAIN_PATH := "/root/ModLoader/Gavilan-GEEKED/GeekedBrain"


func _ready() -> void:
	._ready()
	_gdbg("player _ready begin")
	var brain = get_node_or_null(BRAIN_PATH)
	if brain != null and brain.has_method("on_player_ready"):
		brain.on_player_ready(self)
	if not is_connected("tree_exiting", self, "_geeked_on_exit"):
		var _e = connect("tree_exiting", self, "_geeked_on_exit")
	_geeked_try_rig(brain)
	_gdbg("player _ready end")


# Self-flushing breadcrumb into the GEEKED debug log — survives a hard crash/freeze
# (opens, appends, closes each line), so the next launch shows exactly where a run dies.
func _gdbg(m) -> void:
	var f = File.new()
	if f.open("user://gavilan_geeked_debug.log", File.READ_WRITE) == OK:
		f.seek_end()
		f.store_line("[player] " + str(m))
		f.close()


# Install the custom cutout-rig body for a GEEKED character that ships rig art.
# Fully guarded + additive: any missing piece -> return early, vanilla body stays.
func _geeked_try_rig(brain) -> void:
	if get_node_or_null("GeekedRig") != null:
		return  # already installed (re-ready safety)
	if brain == null or not ("mod_dir_path" in brain):
		_gdbg("try_rig: no brain/mod_dir_path"); return
	var dir_path = str(brain.mod_dir_path)
	if dir_path == "":
		return
	# which character is this player?
	var cid := ""
	if RunData != null and RunData.has_method("get_player_character"):
		var idx = player_index if ("player_index" in self) else 0
		var cd = RunData.get_player_character(idx)
		if cd != null and ("my_id" in cd):
			cid = str(cd.my_id)
	_gdbg("try_rig cid=" + cid)
	if not cid.begins_with("character_geeked_"):
		return
	var key = cid.replace("character_geeked_", "")
	# only build if this char actually ships a rig body
	var f = File.new()
	if not f.file_exists(dir_path.plus_file("assets/rigs/" + key + "/body.png")):
		_gdbg("try_rig: no rig art for " + key + " -> vanilla body"); return
	var rig_script = load(dir_path.plus_file("rigs/geeked_rig.gd"))
	if rig_script == null or not rig_script.can_instance():
		_gdbg("try_rig: rig script load FAILED"); return
	var rig = rig_script.new()
	rig.name = "GeekedRig"
	if rig.has_method("setup"):
		rig.setup(self, dir_path, key)
	add_child(rig)
	_gdbg("try_rig: rig INSTALLED for " + key)


func _geeked_on_exit() -> void:
	var brain = get_node_or_null(BRAIN_PATH)
	if brain != null and brain.has_method("unregister_player"):
		brain.unregister_player(self)
