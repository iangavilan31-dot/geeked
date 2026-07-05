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
	var brain = get_node_or_null(BRAIN_PATH)
	if brain != null and brain.has_method("on_player_ready"):
		brain.on_player_ready(self)
	if not is_connected("tree_exiting", self, "_geeked_on_exit"):
		var _e = connect("tree_exiting", self, "_geeked_on_exit")


func _geeked_on_exit() -> void:
	var brain = get_node_or_null(BRAIN_PATH)
	if brain != null and brain.has_method("unregister_player"):
		brain.unregister_player(self)
