class_name BuffBorderGlow
extends Control

## Visual effect rendering an ambient glowing border around the battle area
## based on the color of active temporary buffs (Red for Dmg, Gold for Gold, Blue for Dia, White for Crit/S.Crit).

var elapsed_time: float = 0.0
var current_glow_color: Color = Color.TRANSPARENT
var target_glow_color: Color = Color.TRANSPARENT

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	visible = false

func _process(delta: float) -> void:
	elapsed_time += delta

	if not is_instance_valid(BuffManager):
		modulate.a = move_toward(modulate.a, 0.0, delta * 3.0)
		if modulate.a <= 0.0:
			visible = false
		return

	var active: Dictionary = BuffManager.get_active_buffs()
	if active.is_empty():
		modulate.a = move_toward(modulate.a, 0.0, delta * 3.0)
		if modulate.a <= 0.0:
			visible = false
		return

	visible = true
	modulate.a = move_toward(modulate.a, 1.0, delta * 4.0)

	# Determine active glow color from active buffs
	var active_ids: Array = active.keys()
	if active_ids.size() == 1:
		target_glow_color = BuffData.get_bubble_border_color(active_ids[0])
	else:
		# If multiple buffs are active, cycle smoothly between their colors
		var cycle_period: float = 2.5
		var idx: int = int(fmod(elapsed_time / cycle_period, float(active_ids.size())))
		var next_idx: int = (idx + 1) % active_ids.size()
		var t: float = fmod(elapsed_time, cycle_period) / cycle_period
		var col_a: Color = BuffData.get_bubble_border_color(active_ids[idx])
		var col_b: Color = BuffData.get_bubble_border_color(active_ids[next_idx])
		target_glow_color = col_a.lerp(col_b, t)

	current_glow_color = current_glow_color.lerp(target_glow_color, delta * 5.0)
	queue_redraw()

func _draw() -> void:
	if modulate.a <= 0.001 or current_glow_color.a <= 0.001:
		return

	var active: Dictionary = BuffManager.get_active_buffs() if is_instance_valid(BuffManager) else {}
	# Check if any buff is nearing expiration (<= 10s) to pulse with urgency
	var is_expiring: bool = false
	for time_left in active.values():
		if time_left <= 10.0:
			is_expiring = true
			break

	var pulse_speed: float = 8.0 if is_expiring else 3.5
	var pulse: float = 0.75 + 0.25 * sin(elapsed_time * pulse_speed)
	var col := current_glow_color

	var rect := Rect2(Vector2.ZERO, size)

	# Inward layered glow borders (from soft ambient inwards to crisp perimeter)
	# 1. Deep inner ambient halo (28px)
	var deep_rect := rect.grow(-14.0)
	if deep_rect.size.x > 0 and deep_rect.size.y > 0:
		draw_rect(deep_rect, Color(col.r, col.g, col.b, 0.08 * pulse), false, 28.0)

	# 2. Middle glow halo (16px)
	var mid_rect := rect.grow(-8.0)
	if mid_rect.size.x > 0 and mid_rect.size.y > 0:
		draw_rect(mid_rect, Color(col.r, col.g, col.b, 0.20 * pulse), false, 16.0)

	# 3. Soft outer glow halo (8px)
	var soft_rect := rect.grow(-4.0)
	if soft_rect.size.x > 0 and soft_rect.size.y > 0:
		draw_rect(soft_rect, Color(col.r, col.g, col.b, 0.45 * pulse), false, 8.0)

	# 4. Crisp outer perimeter border line (4px)
	draw_rect(rect, Color(col.r, col.g, col.b, 0.85 * pulse), false, 4.0)

	# 5. Sci-fi corner brackets for punchy arcade aesthetic
	var corner_len := 40.0
	var corner_thick := 5.0
	var c_col := Color(col.r, col.g, col.b, 0.95 * pulse)

	# Top-Left corner
	draw_line(Vector2(0, 0), Vector2(corner_len, 0), c_col, corner_thick)
	draw_line(Vector2(0, 0), Vector2(0, corner_len), c_col, corner_thick)

	# Top-Right corner
	draw_line(Vector2(size.x, 0), Vector2(size.x - corner_len, 0), c_col, corner_thick)
	draw_line(Vector2(size.x, 0), Vector2(size.x, corner_len), c_col, corner_thick)

	# Bottom-Left corner
	draw_line(Vector2(0, size.y), Vector2(corner_len, size.y), c_col, corner_thick)
	draw_line(Vector2(0, size.y), Vector2(0, size.y - corner_len), c_col, corner_thick)

	# Bottom-Right corner
	draw_line(Vector2(size.x, size.y), Vector2(size.x - corner_len, size.y), c_col, corner_thick)
	draw_line(Vector2(size.x, size.y), Vector2(size.x, size.y - corner_len), c_col, corner_thick)
