extends Node

## Manages persistent local saving and loading to user:// directory with atomic file writing and corruption guards.

signal game_saved()
signal game_loaded()

const SAVE_PATH: String = "user://savegame.json"
const TMP_PATH: String = "user://savegame.tmp"
const CURRENT_VERSION: int = 1

var last_save_timestamp: int = 0
var auto_save_timer: float = 0.0
const AUTO_SAVE_INTERVAL: float = 20.0

func _ready() -> void:
	load_game()

func _process(delta: float) -> void:
	auto_save_timer += delta
	if auto_save_timer >= AUTO_SAVE_INTERVAL:
		auto_save_timer = 0.0
		save_game()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			save_game()

func save_game() -> bool:
	var now := int(Time.get_unix_time_from_system())
	last_save_timestamp = now

	var data: Dictionary = {
		"version": CURRENT_VERSION,
		"timestamp": now,
		"currency": {
			"gold": CurrencyManager.gold.to_dict() if CurrencyManager.gold else BigNumber.zero().to_dict(),
			"diamonds": CurrencyManager.diamonds.to_dict() if CurrencyManager.diamonds else BigNumber.zero().to_dict(),
			"rebirth_points": CurrencyManager.rebirth_points.to_dict() if CurrencyManager.rebirth_points else BigNumber.zero().to_dict()
		},
		"stage": {
			"current_stage": StageManager.current_stage,
			"highest_stage_unlocked": StageManager.highest_stage_unlocked,
			"highest_stage_cleared": StageManager.highest_stage_cleared,
			"prev_rebirth_highest_cleared": StageManager.prev_rebirth_highest_cleared,
			"cleared_stages_this_rebirth": StageManager.cleared_stages_this_rebirth.keys()
		},
		"rebirth": {
			"rebirth_count": RebirthManager.rebirth_count,
			"permanent_upgrades": RebirthManager.permanent_upgrades.duplicate()
		},
		"upgrades": {
			"standard_levels": UpgradeManager.upgrade_levels.duplicate()
		},
		"settings": {
			"auto_targeting": GameManager.auto_targeting_enabled,
			"auto_rebirth": GameManager.auto_rebirth_enabled,
			"sfx_enabled": AudioManager.sfx_enabled,
			"music_enabled": AudioManager.music_enabled,
			"haptics_enabled": AudioManager.haptics_enabled,
			"volume_master": AudioManager.master_volume,
			"volume_music": AudioManager.music_volume,
			"volume_sfx": AudioManager.sfx_volume
		},
		"ultimate": {
			"charge": UltimateManager.get_charge() if (Engine.has_singleton("UltimateManager") or is_instance_valid(UltimateManager)) else 0.0
		},
		"tutorial": TutorialManager.to_save_data()
	}

	var json_string := JSON.stringify(data, "  ")

	# Write to temporary file first (atomic safety)
	var tmp_file := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if not tmp_file:
		push_error("Failed to open temporary save file: " + TMP_PATH)
		return false

	tmp_file.store_string(json_string)
	tmp_file.close()

	# Safely replace destination save file
	var dir := DirAccess.open("user://")
	if dir:
		if dir.file_exists("savegame.json"):
			dir.remove("savegame.json")
		var err := dir.rename("savegame.tmp", "savegame.json")
		if err != OK:
			push_error("Failed to rename temporary save file: %d" % err)
			return false

	game_saved.emit()
	return true

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		last_save_timestamp = int(Time.get_unix_time_from_system())
		return false

	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file:
		push_error("Failed to open save file for reading: " + SAVE_PATH)
		return false

	var text := file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_error("Corrupted save file structure.")
		return false

	var data: Dictionary = parsed as Dictionary
	last_save_timestamp = int(data.get("timestamp", 0))

	# Restore tutorial progress first so chapters triggered while loading are filtered correctly
	var has_tutorial_data: bool = data.has("tutorial") and data["tutorial"] is Dictionary
	if has_tutorial_data:
		TutorialManager.load_save_data(data["tutorial"])

	# Restore currencies
	var curr_dict: Dictionary = data.get("currency", {})
	if curr_dict.has("gold"):
		CurrencyManager.gold = BigNumber.from_dict(curr_dict["gold"])
		CurrencyManager.gold_changed.emit(CurrencyManager.gold)
	if curr_dict.has("diamonds"):
		CurrencyManager.diamonds = BigNumber.from_dict(curr_dict["diamonds"])
		CurrencyManager.diamonds_changed.emit(CurrencyManager.diamonds)
	if curr_dict.has("rebirth_points"):
		CurrencyManager.rebirth_points = BigNumber.from_dict(curr_dict["rebirth_points"])
		CurrencyManager.rebirth_points_changed.emit(CurrencyManager.rebirth_points)

	# Restore stage progression
	var stage_dict: Dictionary = data.get("stage", {})
	if stage_dict.has("highest_stage_cleared"):
		StageManager.highest_stage_cleared = int(stage_dict["highest_stage_cleared"])
	if stage_dict.has("prev_rebirth_highest_cleared"):
		StageManager.prev_rebirth_highest_cleared = int(stage_dict["prev_rebirth_highest_cleared"])
	if stage_dict.has("cleared_stages_this_rebirth"):
		StageManager.cleared_stages_this_rebirth.clear()
		for s in stage_dict["cleared_stages_this_rebirth"]:
			StageManager.cleared_stages_this_rebirth[int(s)] = true
	if stage_dict.has("highest_stage_unlocked"):
		StageManager.highest_stage_unlocked = maxi(1, int(stage_dict["highest_stage_unlocked"]))
	if stage_dict.has("current_stage"):
		var cur_stg: int = int(stage_dict["current_stage"])
		StageManager.current_stage = clampi(cur_stg, 1, StageManager.highest_stage_unlocked)
		StageManager.start_stage(StageManager.current_stage)

	# Restore rebirth data
	var reb_dict: Dictionary = data.get("rebirth", {})
	if reb_dict.has("rebirth_count"):
		RebirthManager.rebirth_count = maxi(0, int(reb_dict["rebirth_count"]))
	if reb_dict.has("permanent_upgrades"):
		var perm_saved: Dictionary = reb_dict["permanent_upgrades"]
		if perm_saved.has("perm_crit") and not perm_saved.has("super_crit"):
			# Safely migrate legacy critical upgrade to Super Critical
			perm_saved["super_crit"] = perm_saved["perm_crit"]

		for k in RebirthManager.permanent_upgrades.keys():
			if perm_saved.has(k):
				var lvl: int = int(perm_saved[k])
				var cfg := RebirthManager.get_perm_config(k)
				var max_lvl: int = cfg.get("max_level", -1)
				if max_lvl > 0:
					lvl = clampi(lvl, 0, max_lvl)
				else:
					lvl = maxi(0, lvl)
				RebirthManager.permanent_upgrades[k] = lvl
			else:
				# Loading an older save without these fields initializes the new levels to zero
				RebirthManager.permanent_upgrades[k] = 0

	# Restore standard upgrades
	var upg_dict: Dictionary = data.get("upgrades", {})
	if upg_dict.has("standard_levels"):
		var std_saved: Dictionary = upg_dict["standard_levels"]
		for k in std_saved.keys():
			UpgradeManager.upgrade_levels[k] = int(std_saved[k])
		UpgradeManager.stats_updated.emit()

	# Restore settings
	var set_dict: Dictionary = data.get("settings", {})
	if set_dict.has("auto_targeting"):
		GameManager.set_auto_targeting(bool(set_dict["auto_targeting"]))
	if set_dict.has("auto_rebirth"):
		GameManager.set_auto_rebirth(bool(set_dict["auto_rebirth"]))
	# Legacy "focus_battle" setting is safely ignored if present
	if set_dict.has("haptics_enabled"):
		AudioManager.set_haptics_enabled(bool(set_dict["haptics_enabled"]))
	for pair in [["volume_master", "Master"], ["volume_music", "Music"], ["volume_sfx", "SFX"]]:
		if set_dict.has(pair[0]):
			AudioManager.set_volume(pair[1], float(set_dict[pair[0]]))
	if set_dict.has("volume_sfx"):
		if set_dict.has("sfx_enabled"):
			AudioManager.set_sfx_enabled(bool(set_dict["sfx_enabled"]))
		if set_dict.has("music_enabled"):
			AudioManager.set_music_enabled(bool(set_dict["music_enabled"]))
	else:
		# Older saves used SFX/Music ON-OFF buttons, now replaced by sliders (0% = mute).
		# Turn an old "OFF" into volume 0 so the player can raise it again with the slider.
		for pair in [["sfx_enabled", "SFX"], ["music_enabled", "Music"]]:
			if set_dict.has(pair[0]) and not bool(set_dict[pair[0]]):
				AudioManager.set_volume(pair[1], 0.0)
		AudioManager.set_sfx_enabled(true)
		AudioManager.set_music_enabled(true)

	# Restore ultimate ability charge
	if data.has("ultimate") and (Engine.has_singleton("UltimateManager") or is_instance_valid(UltimateManager)):
		var ult_data: Dictionary = data["ultimate"]
		var saved_charge: float = clampf(float(ult_data.get("charge", 0.0)), 0.0, 100.0)
		UltimateManager.set_charge(saved_charge)

	if not has_tutorial_data:
		TutorialManager.migrate_legacy_save()

	game_loaded.emit()
	return true

func reset_all_data() -> void:
	CurrencyManager.gold = BigNumber.zero()
	CurrencyManager.diamonds = BigNumber.zero()
	CurrencyManager.rebirth_points = BigNumber.zero()
	CurrencyManager.gold_changed.emit(CurrencyManager.gold)
	CurrencyManager.diamonds_changed.emit(CurrencyManager.diamonds)
	CurrencyManager.rebirth_points_changed.emit(CurrencyManager.rebirth_points)

	StageManager.highest_stage_cleared = 0
	StageManager.highest_stage_unlocked = 1
	StageManager.start_stage(1)

	RebirthManager.rebirth_count = 0
	for k in RebirthManager.permanent_upgrades.keys():
		RebirthManager.permanent_upgrades[k] = 0

	UpgradeManager.reset_for_rebirth()
	TutorialManager.reset_progress()
	TutorialManager.request("intro")
	save_game()
