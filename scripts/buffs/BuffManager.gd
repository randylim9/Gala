class_name BuffManagerScript
extends Node

## Centralized BuffManager managing active temporary buffs, durations, eligibility, and modifiers.

signal buff_activated(buff_id: String, duration: float)
signal buff_refreshed(buff_id: String, duration: float)
signal buff_expired(buff_id: String)
signal buffs_updated()

## Maps buff_id -> remaining_time (float)
var active_buffs: Dictionary = {}
var is_paused: bool = false

func _ready() -> void:
	# Ensure clean state on startup
	clear_all_buffs()

func _process(delta: float) -> void:
	if is_gameplay_paused():
		return

	if active_buffs.is_empty():
		return

	var expired_keys: Array[String] = []
	for buff_id in active_buffs.keys():
		active_buffs[buff_id] -= delta
		if active_buffs[buff_id] <= 0.0:
			expired_keys.append(buff_id)

	for buff_id in expired_keys:
		active_buffs.erase(buff_id)
		buff_expired.emit(buff_id)

	buffs_updated.emit()

func is_gameplay_paused() -> bool:
	if is_paused:
		return true
	if is_inside_tree() and get_tree().paused:
		return true
	return false

func set_paused(p_paused: bool) -> void:
	is_paused = p_paused

func is_buff_active(buff_id: String) -> bool:
	return active_buffs.has(buff_id) and active_buffs[buff_id] > 0.0

func get_buff_remaining_time(buff_id: String) -> float:
	return active_buffs.get(buff_id, 0.0)

func get_active_buffs() -> Dictionary:
	return active_buffs.duplicate()

func activate_buff(buff_id: String, duration: float = -1.0) -> void:
	if duration <= 0.0:
		var def := BuffData.get_buff_def(buff_id)
		duration = def.get("duration", BuffData.DEFAULT_BUFF_DURATION)

	var was_active := is_buff_active(buff_id)
	# Refreshes duration without stacking multiplicatively
	active_buffs[buff_id] = duration

	if was_active:
		buff_refreshed.emit(buff_id, duration)
	else:
		buff_activated.emit(buff_id, duration)

	buffs_updated.emit()

func remove_buff(buff_id: String) -> void:
	if active_buffs.has(buff_id):
		active_buffs.erase(buff_id)
		buff_expired.emit(buff_id)
		buffs_updated.emit()

func clear_all_buffs() -> void:
	active_buffs.clear()
	buffs_updated.emit()

func get_available_buffs() -> Array[String]:
	var available: Array[String] = [
		BuffData.BUFF_DAMAGE_2X,
		BuffData.BUFF_GOLD_2X,
		BuffData.BUFF_DIAMOND_2X,
		BuffData.BUFF_GUARANTEED_CRIT
	]

	if BuffEffect.check_super_crit_eligibility():
		available.append(BuffData.BUFF_GUARANTEED_SUPER_CRIT)

	return available

func roll_random_buff() -> String:
	var pool := get_available_buffs()
	if pool.is_empty():
		return BuffData.BUFF_DAMAGE_2X
	var idx := randi() % pool.size()
	return pool[idx]

# Combat & Economy modifier helpers
func get_damage_multiplier() -> float:
	return 2.0 if is_buff_active(BuffData.BUFF_DAMAGE_2X) else 1.0

func get_gold_multiplier() -> float:
	return 2.0 if is_buff_active(BuffData.BUFF_GOLD_2X) else 1.0

func get_diamond_multiplier() -> int:
	return 2 if is_buff_active(BuffData.BUFF_DIAMOND_2X) else 1

func is_guaranteed_crit() -> bool:
	return is_buff_active(BuffData.BUFF_GUARANTEED_CRIT) or is_buff_active(BuffData.BUFF_GUARANTEED_SUPER_CRIT)

func is_guaranteed_super_crit() -> bool:
	return is_buff_active(BuffData.BUFF_GUARANTEED_SUPER_CRIT)
