extends Node

## Handles sound effects and background music with independent toggles.

var sfx_enabled: bool = true
var music_enabled: bool = true

func _ready() -> void:
	pass

func set_sfx_enabled(val: bool) -> void:
	sfx_enabled = val

func set_music_enabled(val: bool) -> void:
	music_enabled = val

func play_sfx(_sound_name: String) -> void:
	if not sfx_enabled:
		return
	# Audio playback triggers can be hooked here or to AudioStreamPlayer
