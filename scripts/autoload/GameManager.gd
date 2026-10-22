extends Node

## Central coordinator for gameplay flags, auto modes, and lifecycle events.

signal auto_targeting_toggled(enabled: bool)
signal auto_rebirth_toggled(enabled: bool)
signal focus_battle_toggled(enabled: bool)
signal speed_up_toggled(enabled: bool)

var auto_targeting_enabled: bool = false
var auto_rebirth_enabled: bool = false
var focus_battle_enabled: bool = false
var speed_up_enabled: bool = false

## Time scale applied when speed-up is active.
## 3× makes already-cleared stages feel like a quick sweep without losing control.
const SPEED_UP_SCALE: float = 3.0

func set_auto_targeting(enabled: bool) -> void:
	if auto_targeting_enabled == enabled:
		return
	auto_targeting_enabled = enabled
	auto_targeting_toggled.emit(auto_targeting_enabled)

func toggle_auto_targeting() -> bool:
	set_auto_targeting(not auto_targeting_enabled)
	return auto_targeting_enabled

func set_auto_rebirth(enabled: bool) -> void:
	if auto_rebirth_enabled == enabled:
		return
	auto_rebirth_enabled = enabled
	auto_rebirth_toggled.emit(auto_rebirth_enabled)

func toggle_auto_rebirth() -> bool:
	set_auto_rebirth(not auto_rebirth_enabled)
	return auto_rebirth_enabled

func set_focus_battle(enabled: bool) -> void:
	if focus_battle_enabled == enabled:
		return
	focus_battle_enabled = enabled
	focus_battle_toggled.emit(focus_battle_enabled)

func toggle_focus_battle() -> bool:
	set_focus_battle(not focus_battle_enabled)
	return focus_battle_enabled

func set_speed_up(enabled: bool) -> void:
	if speed_up_enabled == enabled:
		return
	speed_up_enabled = enabled
	Engine.time_scale = SPEED_UP_SCALE if enabled else 1.0
	speed_up_toggled.emit(speed_up_enabled)

func toggle_speed_up() -> bool:
	set_speed_up(not speed_up_enabled)
	return speed_up_enabled
