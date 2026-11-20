extends Control

## Draws animated scanline overlay for the loading screen.

var _time: float = 0.0
const LINE_SPACING: int = 6
const LINE_ALPHA: float = 0.08
const SCROLL_SPEED: float = 2.0  # pixels per second

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	var offset := fmod(_time * SCROLL_SPEED, float(LINE_SPACING))
	var y := -offset
	var color := Color(0.37, 0.90, 1.0, LINE_ALPHA)
	while y < h:
		draw_line(Vector2(0.0, y), Vector2(w, y), color, 1.0)
		y += LINE_SPACING
