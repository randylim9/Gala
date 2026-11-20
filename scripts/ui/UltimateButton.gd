class_name UltimateButton
extends Control

## Circular responsive button positioned between Gold and Diamond status displays.
## Automatically sizes to 25% of viewport width and manages Charging, Ready, and Active states.

@onready var action_button: Button = $ActionButton
@onready var title_label: Label = $VBox/TitleLabel
@onready var icon_rect: TextureRect = $VBox/IconRect
var icon_label: Label = null
@onready var state_label: Label = $VBox/StateLabel

var pulse_phase: float = 0.0
var anim_active_phase: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	action_button.pressed.connect(_on_action_pressed)

	if Engine.has_singleton("UltimateManager") or is_instance_valid(UltimateManager):
		UltimateManager.charge_changed.connect(_on_charge_changed)
		UltimateManager.ultimate_ready.connect(_on_ultimate_ready)
		UltimateManager.ultimate_activated.connect(_on_ultimate_activated)
		UltimateManager.ultimate_finished.connect(_on_ultimate_finished)

	_update_dimensions()
	update_visuals()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_ENTER_TREE:
		_update_dimensions()

func _update_dimensions() -> void:
	var vp_w: float = get_viewport_rect().size.x
	if vp_w < 100.0:
		vp_w = 1080.0
	var diameter: float = vp_w * BalanceConfig.ULTIMATE_BUTTON_DIAMETER_RATIO
	custom_minimum_size = Vector2(diameter, diameter)
	size = Vector2(diameter, diameter)

func _process(delta: float) -> void:
	if not is_instance_valid(UltimateManager):
		return

	if UltimateManager.is_ready():
		pulse_phase += delta * 5.0
		queue_redraw()
	elif UltimateManager.is_ultimate_active():
		anim_active_phase += delta * 8.0
		queue_redraw()

func _on_action_pressed() -> void:
	if is_instance_valid(UltimateManager):
		if UltimateManager.is_ready() and not UltimateManager.is_ultimate_active():
			UltimateManager.activate_ultimate()
			update_visuals()

func _on_charge_changed(_new_charge: float) -> void:
	update_visuals()

func _on_ultimate_ready() -> void:
	update_visuals()

func _on_ultimate_activated(_id: String) -> void:
	update_visuals()

func _on_ultimate_finished(_id: String) -> void:
	update_visuals()

func update_visuals() -> void:
	if not is_instance_valid(UltimateManager):
		return

	var is_ready := UltimateManager.is_ready()
	var is_active := UltimateManager.is_ultimate_active()
	var charge := UltimateManager.get_charge()

	action_button.disabled = not is_ready or is_active

	var accent: Color = UIStyle.CYAN if is_active else (UIStyle.GOLD if is_ready else UIStyle.TEXT_MUTED)
	if title_label:
		title_label.text = "ULTIMATE"
		title_label.add_theme_color_override("font_color", accent)

	if icon_rect:
		icon_rect.modulate = accent
	if is_active:
		state_label.text = "ACTIVE!"
	elif is_ready:
		state_label.text = "READY!"
	else:
		state_label.text = "%d%%" % int(floor(charge))
	state_label.add_theme_color_override("font_color", UIStyle.TEXT if not (is_ready or is_active) else accent)

	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	var radius := minf(center.x, center.y) - 4.0
	if radius <= 0.0:
		return

	var is_ready := is_instance_valid(UltimateManager) and UltimateManager.is_ready()
	var is_active := is_instance_valid(UltimateManager) and UltimateManager.is_ultimate_active()
	var charge := UltimateManager.get_charge() if is_instance_valid(UltimateManager) else 0.0

	var accent: Color = UIStyle.CYAN if is_active else (UIStyle.GOLD if is_ready else UIStyle.CYAN)

	# Soft outer glow (two translucent rings are cheaper than a shader on mobile)
	if is_ready or is_active:
		var pulse: float = (sin(pulse_phase) + 1.0) * 0.5
		draw_circle(center, radius + 2.0 + pulse * 4.0, Color(accent.r, accent.g, accent.b, 0.10 + pulse * 0.10))

	# Dark glass base
	var bg_color := UIStyle.PANEL_SUNKEN
	bg_color.a = 0.96
	if is_ready:
		bg_color = bg_color.lerp(UIStyle.GOLD.darkened(0.7), 0.6)
	elif is_active:
		bg_color = bg_color.lerp(UIStyle.CYAN.darkened(0.7), 0.6)
	draw_circle(center, radius, bg_color)

	# Track ring + segmented tick marks for a HUD-gauge look
	draw_arc(center, radius - 4.0, 0.0, TAU, 48, Color(UIStyle.LINE.r, UIStyle.LINE.g, UIStyle.LINE.b, 0.5), 6.0, true)
	for i in 12:
		var a := -PI * 0.5 + i * TAU / 12.0
		var dir := Vector2(cos(a), sin(a))
		draw_line(center + dir * (radius - 1.0), center + dir * (radius - 7.0), Color(0, 0, 0, 0.55), 2.0)

	# Charge progress arc (starts at 12 o'clock)
	if not is_active and charge > 0.5:
		var end_angle := -PI * 0.5 + (charge / 100.0) * TAU
		draw_arc(center, radius - 4.0, -PI * 0.5, end_angle, 48, accent, 6.0, true)
	elif is_active:
		draw_arc(center, radius - 4.0, 0.0, TAU, 48, accent, 6.0, true)

	# Crisp outer edge
	draw_arc(center, radius, 0.0, TAU, 48, Color(accent.r, accent.g, accent.b, 0.9 if (is_ready or is_active) else 0.45), 2.0, true)
