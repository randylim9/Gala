extends SceneTree

## Regenerates assets/ui/gala_theme.tres from UIStyle.build_theme().
## Usage (from the project folder):
##   Godot --headless --path . -s res://tools/build_theme.gd

const OUT := "res://assets/ui/gala_theme.tres"

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/ui"))
	var theme := UIStyle.build_theme()
	var err := ResourceSaver.save(theme, OUT)
	print("[build_theme] saved %s (err=%d)" % [OUT, err])
	quit(0 if err == OK else 1)
