extends "res://global/entity_spawner.gd"

# =============================================================================
# GEEKED  ·  entity_spawner extension
# -----------------------------------------------------------------------------
# Two additive jobs, both no-ops unless GEEKED is active (a GEEKED character is
# selected, or the F10 amp is on):
#   1. THE WALL OF BODIES — multiplies this wave's on-screen enemy cap by the
#      brain's governed multiplier, clamped to a hard ABS ceiling so the swarm is
#      huge but can never explode into an unrecoverable freeze. The WaveData is a
#      fresh .duplicate() each wave, so bumping max_enemies self-heals next wave.
#   2. THE HIGH METER — reports enemy-count DROPS (kills) to the brain via the
#      spawner's own `enemy_number_updated` signal, so BLAZED's HIGH meter fills
#      as you mow the crowd. Robust: reads the spawner's real live-enemy count,
#      no group-name guessing.
#
# effective_cap_mult() returns 1.0 when GEEKED is inactive, so job #1 is a pure
# pass-through in vanilla runs. Boot-scan rule: no ModLoader global classes here.
# =============================================================================

const BRAIN_PATH := "/root/ModLoader/Gavilan-GEEKED/GeekedBrain"

var _geeked_prev_enemies := 0


func init(zone_min_pos: Vector2, zone_max_pos: Vector2, current_wave_data: WaveData, wave_timer: Timer) -> void:
	.init(zone_min_pos, zone_max_pos, current_wave_data, wave_timer)
	_geeked_prev_enemies = 0
	_geeked_apply_cap()
	if not is_connected("enemy_number_updated", self, "_geeked_on_enemy_number"):
		var _e = connect("enemy_number_updated", self, "_geeked_on_enemy_number")


func _geeked_apply_cap() -> void:
	var brain = get_node_or_null(BRAIN_PATH)
	if brain == null or not brain.has_method("effective_cap_mult"):
		return
	var mult = brain.effective_cap_mult()
	if mult <= 1.0:
		return  # GEEKED inactive -> vanilla cap untouched
	if _current_wave_data != null:
		var ceiling = brain.abs_max_enemies() if brain.has_method("abs_max_enemies") else 320
		var capped = int(_current_wave_data.max_enemies * mult)
		_current_wave_data.max_enemies = int(min(capped, ceiling))


func _geeked_on_enemy_number(nb_of_enemies: int, _nb_of_births: int) -> void:
	# A drop in the live count == kills this frame -> feed BLAZED's HIGH meter.
	if nb_of_enemies < _geeked_prev_enemies:
		var killed = _geeked_prev_enemies - nb_of_enemies
		var brain = get_node_or_null(BRAIN_PATH)
		if brain != null and brain.has_method("on_enemy_gone"):
			brain.on_enemy_gone(killed)
	_geeked_prev_enemies = nb_of_enemies
