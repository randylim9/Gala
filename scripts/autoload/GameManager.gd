extends Node

## Central coordinator for gameplay flags, auto modes, and lifecycle events.

signal auto_targeting_toggled(enabled: bool)
signal auto_rebirth_toggled(enabled: bool)

var auto_targeting_enabled: bool = false
var auto_rebirth_enabled: bool = false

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
