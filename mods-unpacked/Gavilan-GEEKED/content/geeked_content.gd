extends Reference

# =============================================================================
# GEEKED  ·  content registry
# -----------------------------------------------------------------------------
# Builds and registers all GEEKED content into the live game singletons at boot:
#   - 4 characters  -> ItemService.characters + ProgressData.characters_unlocked
#   - 3 signature weapons + a GEEKED weapon tier -> ItemService.weapons + unlocked
#   - geek-themed items -> ItemService.add_mod_item (handles unlock for us)
#
# Design: build everything PROGRAMMATICALLY. New characters reuse the default
# potato body (empty item_appearances = safe, never invisible) and a placeholder
# icon; their identity comes from real Effect resources (so the character-select
# screen shows proper stat bonuses) plus signature starting weapons. The special
# per-character MECHANICS (HIGH meter, hunger drain, chaos rolls, couch-lock
# turret) live in the GeekedBrain — this file only handles static data.
#
# Weapons are duplicated from real base weapons (deep .duplicate(true)) and
# retuned/renamed, so they keep a guaranteed-working scene/projectile/sprite and
# read as new. upgrades_into is cleared so they never spawn weird tier chains.
#
# Every step is guarded: a failure in one entity is logged and skipped, never
# fatal, so the mod always loads (non-negotiable: every slice stays playable).
#
# PARSE-SAFETY: no ModLoaderMod / ModLoaderLog references (boot global-class
# scan); only game autoloads (ItemService / ProgressData / Keys) + load()ed
# game resources. See mod_main.gd header.
# =============================================================================

var mod_dir_path := ""
var logger = null  # the mod_main node (optional), for _dbg to the debug log

const EFFECT_SCRIPT := "res://items/global/effect.gd"
const CHAR_SCRIPT   := "res://items/characters/character_data.gd"
const ITEM_SCRIPT   := "res://items/global/item_data.gd"

# --- signature + GEEKED-tier weapon base resources (real, working weapons) ---
const W_FLAMETHROWER := "res://weapons/ranged/flamethrower/2/flamethrower_2_data.tres"  # -> Bong Rip (piercing smoke cloud)
const W_MEDICAL_GUN  := "res://weapons/ranged/medical_gun/1/medical_gun_data.tres"       # -> Munchies Launcher (heals in splash)
const W_TASER        := "res://weapons/ranged/taser/1/taser_data.tres"                    # -> Couch Lock (lock-down field)
const W_WAND         := "res://weapons/ranged/wand/1/wand_data.tres"                      # -> GEEKED Wand (Brain Fog starter)
const W_SMG          := "res://weapons/ranged/smg/1/smg_data.tres"                        # -> GEEKED SMG (brrrt)
const W_FIST         := "res://weapons/melee/fist/1/fist_data.tres"                       # -> GEEKED Fist (melee brrrt)
const W_SWORD        := "res://weapons/melee/sword/2/sword_2_data.tres"                   # -> GEEKED Sword (big hits)
const W_ROCKET       := "res://weapons/ranged/rocket_launcher/2/rocket_launcher_2_data.tres" # -> GEEKED Launcher (AoE)
const W_SHOTGUN      := "res://weapons/ranged/double_barrel_shotgun/1/double_barrel_shotgun_data.tres" # -> Fart Cannon (knockback burst)

# --- base BOSS data (real boss scenes -> working AI/attacks, we reskin + rename) ---
const BOSS_INVOKER  := "res://entities/units/enemies/boss/all/invoker_data.tres"
const BOSS_PREDATOR := "res://entities/units/enemies/boss/all/predator_data.tres"
const N_ZONES := 6   # register each GEEKED boss for zones 0..5 so it's in the pool everywhere

# --- guaranteed-in-PCK fallback icons (used if the mod PNG can't load) --------
const FB_ICON_BLAZED    := "res://items/characters/crazy/crazy_icon.png"
const FB_ICON_MUNCHIES  := "res://items/characters/glutton/glutton_icon.png"
const FB_ICON_BRAINFOG  := "res://items/characters/mage/mage_icon.png"
const FB_ICON_COUCHLOCK := "res://items/characters/golem/golem_icon.png"
const FB_ICON_ITEM_A    := "res://items/all/coffee/coffee_icon.png"
const FB_ICON_ITEM_B    := "res://items/all/lemonade/lemonade_icon.png"
const FB_ICON_ITEM_C    := "res://items/all/alien_eyes/alien_eyes_icon.png"

var _n_chars := 0
var _n_weapons := 0
var _n_items := 0
var _n_bosses := 0


func register_all() -> String:
	_log("register_all: -> weapons")
	var weapons := _register_weapons()
	_log("register_all: -> items")
	_register_items()
	_log("register_all: -> characters")
	_register_characters(weapons)
	_log("register_all: -> bosses")
	_register_bosses()
	_log("register_all: DONE")
	return "chars=%d weapons=%d items=%d bosses=%d" % [_n_chars, _n_weapons, _n_items, _n_bosses]


func _log(msg) -> void:
	print("[GEEKED-content] %s" % str(msg))
	if logger != null and logger.has_method("_dbg"):
		logger._dbg("[content] " + str(msg))


# =============================================================================
# WEAPONS
# =============================================================================

# Returns a dict: local key -> WeaponData (so characters can reference their
# signature starter). Also registers each into the shop pools.
func _register_weapons() -> Dictionary:
	var out := {}

	# --- Signature weapons (headline reskins, fully wired) -------------------
	var bong = _dup_weapon(W_FLAMETHROWER, "weapon_geeked_bong_rip", "geeked_bong_rip",
		"Bong Rip", 1, {"dmg_mult": 2.2, "crit": 1.0, "cd_mult": 0.85, "kb_add": 120, "range_add": 60})
	if bong != null:
		out["bong_rip"] = bong

	var munch = _dup_weapon(W_MEDICAL_GUN, "weapon_geeked_munchies_launcher", "geeked_munchies_launcher",
		"Munchies Launcher", 1, {"dmg_mult": 2.6, "crit": 1.0, "cd_mult": 0.9, "kb_add": 200, "lifesteal": 0.3, "healing": true})
	if munch != null:
		out["munchies_launcher"] = munch

	var couch = _dup_weapon(W_TASER, "weapon_geeked_couch_lock", "geeked_couch_lock",
		"Couch Lock", 1, {"dmg_mult": 2.4, "crit": 1.0, "cd_mult": 0.9, "kb_add": 600})
	if couch != null:
		out["couch_lock"] = couch

	var fart = _dup_weapon(W_SHOTGUN, "weapon_geeked_fart_cannon", "geeked_fart_cannon",
		"Fart Cannon", 1, {"dmg_mult": 2.3, "crit": 1.0, "cd_mult": 1.0, "kb_add": 3000})
	if fart != null:
		out["fart_cannon"] = fart

	# --- GEEKED weapon tier (hit-like-a-truck, always-crit, brrrt) -----------
	var wand = _dup_weapon(W_WAND, "weapon_geeked_wand", "geeked_wand",
		"GEEKED Wand", 2, {"dmg_mult": 3.0, "crit": 1.0, "cd_mult": 0.7, "kb_add": 150, "range_add": 80})
	if wand != null:
		out["geeked_wand"] = wand

	var smg = _dup_weapon(W_SMG, "weapon_geeked_smg", "geeked_smg",
		"GEEKED SMG", 2, {"dmg_mult": 2.8, "crit": 1.0, "cd_mult": 0.6, "kb_add": 200})
	if smg != null:
		out["geeked_smg"] = smg

	var fist = _dup_weapon(W_FIST, "weapon_geeked_fist", "geeked_fist",
		"GEEKED Fist", 2, {"dmg_mult": 3.2, "crit": 1.0, "cd_mult": 0.65, "kb_add": 1200})
	if fist != null:
		out["geeked_fist"] = fist

	var sword = _dup_weapon(W_SWORD, "weapon_geeked_sword", "geeked_sword",
		"GEEKED Sword", 2, {"dmg_mult": 3.5, "crit": 1.0, "cd_mult": 0.8, "kb_add": 900})
	if sword != null:
		out["geeked_sword"] = sword

	var rocket = _dup_weapon(W_ROCKET, "weapon_geeked_launcher", "geeked_launcher",
		"GEEKED Launcher", 2, {"dmg_mult": 3.0, "crit": 1.0, "cd_mult": 0.9, "kb_add": 400, "range_add": 60})
	if rocket != null:
		out["geeked_launcher"] = rocket

	# Register each into the shop pools (looted + unlocked).
	for key in out:
		_register_weapon(out[key])

	_log("weapons built: %s" % str(out.keys()))
	return out


# Duplicate a real base weapon, retune + rename it. `tweak` keys:
#   dmg_mult, dmg_add, crit (0..1), cd_mult, kb_add, range_add, lifesteal, healing
func _dup_weapon(base_path: String, new_id: String, weapon_id: String, disp_name: String, tier: int, tweak: Dictionary):
	var base = load(base_path)
	if base == null:
		_log("weapon base FAILED to load: %s" % base_path)
		return null
	# duplicate(FALSE): a shallow copy keeps the script + exported properties intact.
	# duplicate(TRUE) deep-duplicates the script itself and silently detaches it, so
	# my_id / weapon_id / scene all read back null (that was the weapons=1 bug).
	var w = base.duplicate(false)
	if base.stats != null:
		# Private stats copy so our damage/crit/cd tweaks never touch the base weapon.
		w.stats = base.stats.duplicate(false)
	w.my_id = new_id
	w.weapon_id = weapon_id
	w.name = disp_name
	w.tier = tier
	w.value = max(1, int(base.value))
	if "upgrades_into" in w:
		w.upgrades_into = null  # standalone: never spawn a weird upgrade chain
	if "can_be_looted" in w:
		w.can_be_looted = true

	var s = w.stats
	if s != null:
		if tweak.has("dmg_mult"):
			s.damage = int(round(s.damage * float(tweak["dmg_mult"])))
		if tweak.has("dmg_add"):
			s.damage += int(tweak["dmg_add"])
		if tweak.has("crit"):
			s.crit_chance = clamp(float(tweak["crit"]), 0.0, 1.0)
			s.crit_damage = max(s.crit_damage, 1.8)
		if tweak.has("cd_mult"):
			s.cooldown = int(max(4, round(s.cooldown * float(tweak["cd_mult"]))))
		if tweak.has("kb_add"):
			s.knockback += int(tweak["kb_add"])
		if tweak.has("range_add"):
			s.max_range += int(tweak["range_add"])
		if tweak.has("lifesteal"):
			s.lifesteal = max(s.lifesteal, float(tweak["lifesteal"]))
		if tweak.has("healing"):
			s.is_healing = bool(tweak["healing"])

	# Swap in the GEEKED weapon's own art for the shop / inventory / character-select
	# icon if it exists. Runtime load (no .import). If the PNG is missing or unreadable
	# we leave the base weapon's icon untouched, so a weapon is NEVER iconless.
	var wpng = mod_dir_path.plus_file("assets/weapons/" + new_id + ".png")
	var wimg = Image.new()
	if wimg.load(wpng) == OK:
		var wt = ImageTexture.new()
		wt.create_from_image(wimg, 0)  # flags=0 -> crisp pixel art
		w.icon = wt

	if w.has_method("_generate_hashes"):
		w._generate_hashes()
	return w


func _register_weapon(w) -> void:
	if w == null:
		return
	# Avoid double-registration if the mod re-inits.
	for existing in ItemService.weapons:
		if existing.my_id == w.my_id:
			return
	ItemService.weapons.push_back(w)
	var wid_hash = w.weapon_id_hash if ("weapon_id_hash" in w) else Keys.generate_hash(w.weapon_id)
	if not ProgressData.weapons_unlocked.has(wid_hash):
		ProgressData.weapons_unlocked.push_back(wid_hash)
	_n_weapons += 1


# =============================================================================
# ITEMS  (geek-themed, feeding the dopamine / haze / munchies / comedown synergies)
# =============================================================================

func _register_items() -> void:
	_register_item("item_geeked_dopamine_hit", "Dopamine Hit", FB_ICON_ITEM_A, 1, [
		["stat_attack_speed", 15], ["xp_gain", 25], ["stat_crit_chance", 5]])
	_register_item("item_geeked_dank_nug", "Dank Nug", FB_ICON_ITEM_A, 2, [
		["stat_percent_damage", 20], ["stat_speed", -6]])            # comedown: big dmg, slower
	_register_item("item_geeked_the_munchies", "The Munchies", FB_ICON_ITEM_B, 1, [
		["stat_lifesteal", 2], ["stat_harvesting", 12], ["stat_max_hp", 12]])
	_register_item("item_geeked_rolling_papers", "Rolling Papers", FB_ICON_ITEM_A, 1, [
		["stat_crit_chance", 8], ["stat_crit_damage", 20]])
	_register_item("item_geeked_couch_cushion", "Couch Cushion", FB_ICON_ITEM_C, 1, [
		["stat_armor", 4], ["stat_max_hp", 20], ["stat_speed", -4]]) # couch lock flavor
	_register_item("item_geeked_eye_drops", "Eye Drops", FB_ICON_ITEM_C, 1, [
		["stat_luck", 20], ["pickup_range", 40]])                    # loot vacuum
	_register_item("item_geeked_brain_haze", "Brain Haze", FB_ICON_ITEM_B, 2, [
		["stat_elemental_damage", 18], ["stat_dodge", 6]])
	# comedown set — pay later
	_register_item("item_geeked_comedown_crash", "Comedown Crash", FB_ICON_ITEM_A, 2, [
		["stat_percent_damage", 30], ["stat_max_hp", -8], ["stat_speed", -4]])
	# munchies set — feast
	_register_item("item_geeked_pizza_slice", "Pizza Slice", FB_ICON_ITEM_B, 1, [
		["stat_lifesteal", 3], ["stat_max_hp", 18], ["stat_hp_regeneration", 2]])
	# haze set — trippy
	_register_item("item_geeked_lava_lamp", "Lava Lamp", FB_ICON_ITEM_B, 2, [
		["stat_elemental_damage", 24], ["stat_luck", 20]])
	# dopamine set — go fast
	_register_item("item_geeked_energy_drink", "Energy Drink", FB_ICON_ITEM_C, 1, [
		["stat_attack_speed", 18], ["stat_speed", 8], ["stat_max_hp", -4]])
	# haze set — defense
	_register_item("item_geeked_gas_mask", "Gas Mask", FB_ICON_ITEM_C, 2, [
		["stat_armor", 5], ["stat_dodge", 8]])
	# economy set — bankroll
	_register_item("item_geeked_fat_stack", "Fat Stack", FB_ICON_ITEM_A, 2, [
		["stat_harvesting", 25], ["stat_luck", 25], ["items_price", -10]])
	_log("items registered: %d" % _n_items)


func _register_item(my_id: String, disp_name: String, fallback_icon: String, tier: int, stat_pairs: Array) -> void:
	var item_script = load(ITEM_SCRIPT)
	if item_script == null:
		_log("ITEM_SCRIPT failed to load")
		return
	# Skip if already present.
	for existing in ItemService.items:
		if existing.my_id == my_id:
			return
	var it = item_script.new()
	it.my_id = my_id
	it.name = disp_name
	it.icon = _tex("assets/items/" + my_id.replace("item_geeked_", "") + ".png", fallback_icon)
	it.tier = tier
	it.value = 1
	it.max_nb = -1
	it.unlocked_by_default = true
	if "can_be_looted" in it:
		it.can_be_looted = true
	if "is_lockable" in it:
		it.is_lockable = true
	it.tags = ["geeked"]
	if "item_appearances" in it:
		it.item_appearances = []
	it.effects = _mk_effects(stat_pairs)
	if it.has_method("_generate_hashes"):
		it._generate_hashes()
	# add_mod_item handles items_unlocked for us.
	if ItemService.has_method("add_mod_item"):
		ItemService.add_mod_item(it)
	else:
		ItemService.items.push_back(it)
	_n_items += 1


# =============================================================================
# CHARACTERS
# =============================================================================

func _register_characters(weapons: Dictionary) -> void:
	# BLAZED — power-fantasy anchor: huge dmg, always-crit, tanky, SLOW.
	# HIGH meter + MAX DOPAMINE burst are handled by the GeekedBrain.
	_register_character("character_geeked_blazed", "BLAZED", FB_ICON_BLAZED,
		[["stat_percent_damage", 60], ["stat_crit_chance", 100], ["stat_crit_damage", 30],
		 ["stat_max_hp", 40], ["stat_armor", 8], ["stat_speed", -12], ["stat_attack_speed", -10]],
		_starters(weapons, ["bong_rip", "geeked_fist"]),
		["stat_melee_damage", "stat_ranged_damage"])

	# MUNCHIES — lifesteal/healing snowball; the brain adds hunger drain + heal-on-pickup.
	_register_character("character_geeked_munchies", "MUNCHIES", FB_ICON_MUNCHIES,
		[["stat_lifesteal", 4], ["stat_max_hp", 60], ["stat_hp_regeneration", 3],
		 ["stat_harvesting", 30], ["stat_percent_damage", 15]],
		_starters(weapons, ["munchies_launcher", "geeked_sword"]),
		["lifesteal", "hp_regeneration"])

	# BRAIN FOG — high-variance glass cannon; brain rolls a random wave buff + haze aura.
	_register_character("character_geeked_brainfog", "BRAIN FOG", FB_ICON_BRAINFOG,
		[["stat_elemental_damage", 40], ["stat_percent_damage", 25], ["stat_luck", 60],
		 ["stat_crit_chance", 15], ["stat_dodge", 10], ["stat_max_hp", -15], ["stat_armor", -4]],
		_starters(weapons, ["geeked_wand", "geeked_smg"]),
		["stat_elemental_damage", "stat_luck"])

	# COUCH LOCK — turret: huge output while STILL (brain gates it on velocity), tanky.
	_register_character("character_geeked_couchlock", "COUCH LOCK", FB_ICON_COUCHLOCK,
		[["stat_max_hp", 80], ["stat_armor", 12], ["stat_percent_damage", 25],
		 ["stat_ranged_damage", 20], ["knockback", 300], ["stat_speed", -6]],
		_starters(weapons, ["couch_lock", "geeked_launcher"]),
		["stat_ranged_damage", "stat_engineering"])

	# --- THE EXTENDED ROSTER (11 more, distinct identities) ------------------

	# THE PLUG — economy king: loot vacuum, luck, harvesting, cheap shop.
	_register_character("character_geeked_the_plug", "THE PLUG", "res://items/characters/glutton/glutton_icon.png",
		[["stat_harvesting", 60], ["stat_luck", 80], ["pickup_range", 250],
		 ["items_price", -20], ["stat_percent_damage", 10]],
		_starters(weapons, ["geeked_smg", "fart_cannon"]),
		["stat_harvesting", "stat_luck"])

	# PARANOIA — twitchy dodge/speed glass cannon (haze aura via dodge).
	_register_character("character_geeked_paranoia", "PARANOIA", "res://items/characters/mage/mage_icon.png",
		[["stat_dodge", 25], ["stat_speed", 40], ["stat_attack_speed", 40],
		 ["stat_crit_chance", 15], ["stat_max_hp", -20], ["stat_armor", -6]],
		_starters(weapons, ["geeked_wand", "geeked_smg"]),
		["stat_dodge", "stat_speed"])

	# THE COMEDOWN — rages at low HP (mechanic: inverse-HP damage).
	_register_character("character_geeked_comedown", "THE COMEDOWN", "res://items/characters/crazy/crazy_icon.png",
		[["stat_max_hp", 30], ["stat_percent_damage", 15], ["stat_lifesteal", 3],
		 ["stat_armor", 6], ["stat_dodge", 8]],
		_starters(weapons, ["geeked_sword", "geeked_fist"]),
		["stat_melee_damage", "stat_lifesteal"])

	# ZOOMER — speed demon: huge damage WHILE MOVING (mechanic).
	_register_character("character_geeked_zoomer", "ZOOMER", "res://items/characters/gladiator/gladiator_icon.png",
		[["stat_speed", 80], ["pickup_range", 200], ["stat_attack_speed", 30],
		 ["stat_dodge", 12], ["stat_max_hp", -10]],
		_starters(weapons, ["geeked_fist", "geeked_smg"]),
		["stat_speed", "stat_melee_damage"])

	# LIGHTWEIGHT — extreme glass cannon (tiny HP, insane damage).
	_register_character("character_geeked_lightweight", "LIGHTWEIGHT", "res://items/characters/mage/mage_icon.png",
		[["stat_percent_damage", 90], ["stat_crit_chance", 30], ["stat_crit_damage", 60],
		 ["stat_dodge", 20], ["stat_max_hp", -40], ["stat_armor", -10]],
		_starters(weapons, ["geeked_wand", "geeked_sword"]),
		["stat_percent_damage", "stat_crit_chance"])

	# HAZE — elemental/burn specialist, hazy defense.
	_register_character("character_geeked_haze", "HAZE", "res://items/characters/lich/lich_icon.png",
		[["stat_elemental_damage", 60], ["stat_range", 60], ["stat_dodge", 12],
		 ["stat_luck", 30], ["stat_max_hp", 10]],
		_starters(weapons, ["bong_rip", "geeked_wand"]),
		["stat_elemental_damage", "stat_range"])

	# KUSH — zen monk: regen + dodge, calm and durable.
	_register_character("character_geeked_kush", "KUSH", "res://items/characters/well_rounded/well_rounded_icon.png",
		[["stat_hp_regeneration", 8], ["stat_dodge", 18], ["stat_max_hp", 50],
		 ["stat_armor", 8], ["stat_lifesteal", 2]],
		_starters(weapons, ["geeked_sword", "munchies_launcher"]),
		["hp_regeneration", "stat_dodge"])

	# SNACKWAVE — engineer: turrets and structures slap.
	_register_character("character_geeked_snackwave", "SNACKWAVE", "res://items/characters/technomage/technomage_icon.png",
		[["stat_engineering", 100], ["stat_range", 40], ["stat_max_hp", 30],
		 ["stat_luck", 30]],
		_starters(weapons, ["geeked_launcher", "geeked_smg"]),
		["stat_engineering", "stat_range"])

	# COTTONMOUTH — ranged crit sharpshooter, dry and precise.
	_register_character("character_geeked_cottonmouth", "COTTONMOUTH", "res://items/characters/soldier/soldier_icon.png",
		[["stat_ranged_damage", 50], ["stat_crit_chance", 25], ["stat_crit_damage", 40],
		 ["stat_range", 80], ["stat_attack_speed", 20], ["stat_max_hp", -10]],
		_starters(weapons, ["geeked_smg", "bong_rip"]),
		["stat_ranged_damage", "stat_crit_chance"])

	# THE MUNCHER — giant tank: enormous HP/armor, slow, huge knockback.
	_register_character("character_geeked_muncher", "THE MUNCHER", "res://items/characters/bull/bull_icon.png",
		[["stat_max_hp", 160], ["stat_armor", 20], ["knockback", 500],
		 ["stat_melee_damage", 40], ["stat_speed", -14], ["stat_attack_speed", -10]],
		_starters(weapons, ["fart_cannon", "geeked_fist"]),
		["stat_max_hp", "stat_melee_damage"])

	# DAZED — pure chaos (mechanic: random wave buff, aliased to BRAIN FOG).
	_register_character("character_geeked_dazed", "DAZED", "res://items/characters/crazy/crazy_icon.png",
		[["stat_luck", 100], ["stat_percent_damage", 20], ["stat_dodge", 10],
		 ["xp_gain", 40], ["stat_max_hp", 20]],
		_starters(weapons, ["geeked_sword", "geeked_wand"]),
		["stat_luck", "stat_percent_damage"])

	_log("characters registered: %d" % _n_chars)


# Collect the starting-weapon resources for a character (skip any that failed).
func _starters(weapons: Dictionary, keys: Array) -> Array:
	var out := []
	for k in keys:
		if weapons.has(k) and weapons[k] != null:
			out.push_back(weapons[k])
	return out


func _register_character(my_id: String, disp_name: String, fallback_icon: String, stat_pairs: Array, start_weapons: Array, wanted_tags: Array) -> void:
	var char_script = load(CHAR_SCRIPT)
	if char_script == null:
		_log("CHAR_SCRIPT failed to load -- cannot register %s" % my_id)
		return
	# Skip if already present (mod re-init safety).
	for existing in ItemService.characters:
		if existing.my_id == my_id:
			return

	var c = char_script.new()
	c.my_id = my_id
	c.name = disp_name
	c.icon = _tex("assets/characters/" + my_id.replace("character_geeked_", "") + "_icon.png", fallback_icon)
	c.tier = 0
	c.value = 1
	c.unlocked_by_default = true
	if "can_be_looted" in c:
		c.can_be_looted = true
	if "is_lockable" in c:
		c.is_lockable = true
	c.effects = _mk_effects(stat_pairs)
	c.tags = []
	if "item_appearances" in c:
		c.item_appearances = []              # default potato body -> safe, never invisible
	c.wanted_tags = wanted_tags
	c.banned_item_groups = []
	c.banned_items = []
	c.banned_upgrades = []
	c.starting_weapons = start_weapons
	c.starting_items = []

	if c.has_method("_generate_hashes"):
		c._generate_hashes()

	ItemService.characters.push_back(c)
	var idh = c.my_id_hash if ("my_id_hash" in c) else Keys.generate_hash(my_id)
	if not ProgressData.characters_unlocked.has(idh):
		ProgressData.characters_unlocked.push_back(idh)
	_n_chars += 1


# =============================================================================
# BOSSES  (real, finished, geek-themed — registered through the game's boss system)
# =============================================================================
# create_boss_wave_unit_data() resolves a boss by
# ItemService.get_element(ItemService.bosses, hash(id)).scene — so a boss registered
# here with a real base boss SCENE spawns and fights with full working AI/telegraphed
# attacks. We reuse the invoker/predator scenes (guaranteed to work), give each a
# unique id + themed name, and register it for every zone so it enters the boss pool.
# The GeekedBrain tints it green + floats its themed name; the brain also FORCES a
# GEEKED boss on boss waves during a GEEKED run (DebugService.spawn_specific_boss).
func _register_bosses() -> void:
	var invoker = load(BOSS_INVOKER)
	var predator = load(BOSS_PREDATOR)
	if predator == null:
		predator = invoker  # fall back to the confirmed-loadable base
	if invoker == null:
		_log("boss bases FAILED to load -- no GEEKED bosses registered")
		return

	_log("  boss bases: invoker=%s predator=%s" % [str(invoker != null), str(predator != null)])
	# [id, display name, base data]  — real base scenes, reskinned + renamed.
	var defs := [
		["boss_geeked_the_comedown", "THE COMEDOWN", predator],  # relentless chaser = the crash
		["boss_geeked_paranoia", "PARANOIA", invoker],           # summoner = surrounded, watched
		["boss_geeked_the_plug", "THE PLUG", invoker],           # caster = the dealer
	]
	for d in defs:
		var base = d[2]
		if base == null:
			continue
		# one entry per zone so get_bosses_from_zone() includes it everywhere.
		for zone in range(N_ZONES):
			# duplicate(FALSE): shallow copy keeps the EnemyData script + its `scene`
			# (duplicate(TRUE) detached the script, so scene/zone_id read back null).
			var b = base.duplicate(false)
			b.my_id = d[0]
			if "name" in b:
				b.name = d[1]
			if "zone_id" in b:
				b.zone_id = zone
			if "is_boss" in b:
				b.is_boss = true
			if not ("scene" in b) or b.scene == null:
				continue  # never register a boss the spawner can't instance
			if b.has_method("_generate_hashes"):
				b._generate_hashes()
			ItemService.bosses.push_back(b)
			_n_bosses += 1
	_log("bosses registered: %d entries (%d ids x %d zones)" % [_n_bosses, defs.size(), N_ZONES])


# =============================================================================
# HELPERS
# =============================================================================

# Build an Array of generic Effect resources from [["stat_key", value], ...].
func _mk_effects(stat_pairs: Array) -> Array:
	var eff_script = load(EFFECT_SCRIPT)
	var out := []
	if eff_script == null:
		_log("EFFECT_SCRIPT failed to load")
		return out
	for pair in stat_pairs:
		var e = eff_script.new()
		e.key = str(pair[0])
		e.text_key = ""
		e.value = int(pair[1])
		e.custom_key = ""
		e.storage_method = 0
		e.effect_sign = 3
		e.custom_args = []
		# Effect._init() defers _generate_hashes() (key is empty at .new() time);
		# regenerate NOW so key_hash is set deterministically before any apply().
		if e.has_method("_generate_hashes"):
			e._generate_hashes()
		out.push_back(e)
	return out


# Try the mod's own placeholder PNG at runtime; fall back to a guaranteed-in-PCK
# base texture so an entity is NEVER iconless (which can crash the inventory UI).
func _tex(png_rel: String, fallback_res: String):
	var abs_png = mod_dir_path.plus_file(png_rel)
	var img = Image.new()
	if img.load(abs_png) == OK:
		var t = ImageTexture.new()
		t.create_from_image(img, 0)  # flags=0 -> crisp pixel art, no filtering
		return t
	var fb = load(fallback_res)
	if fb != null:
		return fb
	# absolute last resort: never return null for an icon
	return load(FB_ICON_BLAZED)
