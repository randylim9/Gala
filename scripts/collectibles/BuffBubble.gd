class_name BuffBubble
extends Control

## Collectible buff bubble falling from top of battle screen.
## Displays its buff effect text and a color-coded border with glowing animated energy effects.

signal collected(bubble: BuffBubble, buff_id: String)
signal expired(bubble: BuffBubble)

@export var lifetime: float = BuffData.DEFAULT_BUBBLE_LIFETIME
@export var fall_speed: float = BuffData.DEFAULT_FALL_SPEED
@export var wobble_frequency: float = 2.4
@export var wobble_amplitude: float = 24.0

var time_remaining: float = BuffData.DEFAULT_BUBBLE_LIFETIME
var elapsed_time: float = 0.0
var initial_x: float = 0.0
var is_active: bool = true
var is_collected: bool = false

var buff_id: String = ""
var border_color: Color = Color.WHITE
var label: Label = null

func _ready() -> void:
	custom_minimum_size = Vector2(108, 108)
	size = Vector2(108, 108)
	pivot_offset = size * 0.5
	mouse_filter = Control.MOUSE_FILTER_STOP
	time_remaining = lifetime
	initial_x = position.x

	if not label:
		if has_node("Label"):
			label = $Label
		else:
			label = Label.new()
			add_child(label)

	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 0.95))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if buff_id.is_empty():
		if is_instance_valid(BuffManager):
			setup_buff(BuffManager.roll_random_buff())
		else:
			setup_buff(BuffData.BUFF_DAMAGE_2X)
	else:
		_apply_buff_visuals()

func setup_buff(p_buff_id: String) -> void:
	buff_id = p_buff_id
	border_color = BuffData.get_bubble_border_color(buff_id)
	if not label and has_node("Label"):
		label = $Label
	_apply_buff_visuals()
	queue_redraw()

func _apply_buff_visuals() -> void:
	if not label:
		return
	label.text = BuffData.get_bubble_text(buff_id)
	# Label font color matches border color for high contrast and readability
	label.add_theme_color_override("font_color", border_color if border_color != Color.WHITE else Color(1.0, 1.0, 1.0))

func _gui_input(event: InputEvent) -> void:
	if not is_active or is_collected:
		return

	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) \
			or (event is InputEventScreenTouch and event.pressed):
		accept_event()
		collect()

func _process(delta: float) -> void:
	if not is_active:
		return

	if is_instance_valid(BuffManager) and BuffManager.is_gameplay_paused():
		return

	elapsed_time += delta
	time_remaining -= delta

	# Falling movement & horizontal float wobble
	position.y += fall_speed * delta
	# Clamp Y safely above the bottom menu (y = 1344.0)
	position.y = minf(position.y, 1260.0)
	position.x = clampf(initial_x + sin(elapsed_time * wobble_frequency) * wobble_amplitude, 40.0, 940.0)

	# Gentle breathing scale
	scale = Vector2.ONE * (1.0 + sin(elapsed_time * 4.5) * 0.06)

	# Smooth fade-out in final 3 seconds of 10s lifetime
	if time_remaining <= 3.0:
		modulate.a = clampf(time_remaining / 3.0, 0.0, 1.0)

	# Expiration
	if time_remaining <= 0.0:
		expire()
		return

	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	var radius := 46.0

	# 1. Outer soft glowing halo matching border color
	var halo_alpha := 0.22 + 0.10 * sin(elapsed_time * 5.0)
	var halo_color := Color(border_color.r, border_color.g, border_color.b, halo_alpha)
	draw_circle(center, radius + 10.0, halo_color)

	# 2. Translucent tinted bubble interior
	var body_color := Color(border_color.r * 0.25 + 0.05, border_color.g * 0.25 + 0.05, border_color.b * 0.25 + 0.05, 0.52)
	draw_circle(center, radius, body_color)

	# 3. Outer expanding aura pulse ring
	var pulse_rad := radius + 2.0 + 3.0 * sin(elapsed_time * 4.0)
	var pulse_color := Color(border_color.r, border_color.g, border_color.b, 0.35 + 0.15 * sin(elapsed_time * 4.0))
	draw_arc(center, pulse_rad, 0.0, TAU, 36, pulse_color, 2.0, true)

	# 4. Main border ring with effect color
	draw_arc(center, radius, 0.0, TAU, 48, border_color, 3.5, true)

	# 5. Orbiting sparkling energy particles along the colored border
	var angle1 := elapsed_time * 3.5
	var spark1 := center + Vector2(cos(angle1), sin(angle1)) * radius
	draw_circle(spark1, 4.0, border_color.lerp(Color.WHITE, 0.7))
	draw_circle(spark1, 7.5, Color(border_color.r, border_color.g, border_color.b, 0.35))

	var angle2 := angle1 + PI
	var spark2 := center + Vector2(cos(angle2), sin(angle2)) * radius
	draw_circle(spark2, 3.5, border_color.lerp(Color.WHITE, 0.6))
	draw_circle(spark2, 6.5, Color(border_color.r, border_color.g, border_color.b, 0.3))

	# 6. Specular glossy highlights (3D glass reflection)
	var highlight_pos := center + Vector2(-radius * 0.35, -radius * 0.35)
	draw_circle(highlight_pos, radius * 0.20, Color(1.0, 1.0, 1.0, 0.75))
	draw_arc(center, radius * 0.72, 0.75 * PI, 1.15 * PI, 16, Color(1.0, 1.0, 1.0, 0.45), 2.2, true)

func collect() -> void:
	if not is_active or is_collected:
		return

	is_active = false
	is_collected = true

	# Grant the specific buff assigned to this bubble
	var granted_buff: String = buff_id
	if granted_buff.is_empty():
		granted_buff = BuffManager.roll_random_buff()

	BuffManager.activate_buff(granted_buff)

	AudioManager.play_sfx("upgrade")
	AudioManager.play_haptic(45)

	collected.emit(self, granted_buff)

	# Quick pop animation
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", scale * 1.35, 0.14)
	tw.tween_property(self, "modulate:a", 0.0, 0.14)
	tw.finished.connect(queue_free)

func expire() -> void:
	if not is_active:
		return

	is_active = false
	expired.emit(self)

	# Quick pop fade
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", scale * 0.8, 0.12)
	tw.tween_property(self, "modulate:a", 0.0, 0.12)
	tw.finished.connect(queue_free)
