class_name Starfield
extends Control

## Lightweight parallax starfield behind the battle (one draw call of small rects/circles).
## Three depth layers drift downward so the ship feels like it's flying forward.

const STAR_COUNT: int = 90
const DEFENSE_LINE_Y: float = 1320.0  # matches BattleArea / enemy breach line
const LAYER_SPEEDS: Array[float] = [18.0, 40.0, 85.0]
const LAYER_SIZES: Array[float] = [1.4, 2.0, 2.8]
const LAYER_ALPHA: Array[float] = [0.35, 0.55, 0.85]

var _stars: Array = []  # [Vector2 pos, int layer, float twinkle_phase]
var _time: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 7  # deterministic layout
	for i in STAR_COUNT:
		var layer := i % 3
		_stars.append([Vector2(rng.randf_range(0, 1080), rng.randf_range(0, 1920)), layer, rng.randf() * TAU])

func _process(delta: float) -> void:
	_time += delta
	var h := maxf(size.y, 1.0)
	for s in _stars:
		s[0].y += LAYER_SPEEDS[s[1]] * delta
		if s[0].y > h:
			s[0].y -= h
	queue_redraw()

func _draw() -> void:
	# Faint nebula wash for depth
	draw_circle(Vector2(size.x * 0.2, size.y * 0.25), size.x * 0.55, Color(0.25, 0.12, 0.45, 0.06))
	draw_circle(Vector2(size.x * 0.85, size.y * 0.6), size.x * 0.5, Color(0.05, 0.35, 0.55, 0.05))
	for s in _stars:
		var layer: int = s[1]
		var twinkle := 0.75 + 0.25 * sin(_time * 2.0 + s[2])
		var c := Color(0.75, 0.88, 1.0, LAYER_ALPHA[layer] * twinkle)
		draw_circle(s[0], LAYER_SIZES[layer], c)
	_draw_defense_line()

## Glowing dashed defense line: enemies crossing it restart the stage.
func _draw_defense_line() -> void:
	var y := DEFENSE_LINE_Y
	var pulse := 0.6 + 0.4 * sin(_time * 3.0)
	draw_rect(Rect2(0, y - 10, size.x, 20), Color(UIStyle.RED.r, UIStyle.RED.g, UIStyle.RED.b, 0.08 * pulse))
	var dash := 28.0
	var x := -fmod(_time * 40.0, dash * 2.0)
	while x < size.x:
		draw_line(Vector2(x, y), Vector2(x + dash, y), Color(UIStyle.RED.r, UIStyle.RED.g, UIStyle.RED.b, 0.75 * pulse), 3.0)
		x += dash * 2.0
