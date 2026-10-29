class_name UltimateButton
extends Control

## Circular responsive button positioned between Gold and Diamond status displays.
## Automatically sizes to 25% of viewport width and manages Charging, Ready, and Active states.

@onready var action_button: Button = $ActionButton
@onready var title_label: Label = $VBox/TitleLabel
@onready var icon_label: Label = $VBox/IconLabel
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

	if title_label:
		title_label.text = "ULTIMATE"
		if is_active:
			title_label.modulate = Color(0.4, 0.9, 1.0)
		elif is_ready:
			title_label.modulate = Color(1.0, 0.85, 0.2)
		else:
			title_label.modulate = Color(0.75, 0.88, 1.0)

	if is_active:
		icon_label.text = "⚡"
		state_label.text = "ACTIVE!"
		state_label.modulate = Color(0.4, 0.9, 1.0)
	elif is_ready:
		icon_label.text = "⚡"
		state_label.text = "READY!"
		state_label.modulate = Color(1.0, 0.85, 0.2)
	else:
		icon_label.text = "⚡"
		state_label.text = "%d%%" % int(floor(charge))
		state_label.modulate = Color(0.7, 0.75, 0.85)

	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	var radius := minf(center.x, center.y) - 4.0
	if radius <= 0.0:
		return

	var is_ready := is_instance_valid(UltimateManager) and UltimateManager.is_ready()
	var is_active := is_instance_valid(UltimateManager) and UltimateManager.is_ultimate_active()
	var charge := UltimateManager.get_charge() if is_instance_valid(UltimateManager) else 0.0

	# Dark sci-fi base circle
	var bg_color := Color(0.08, 0.1, 0.16, 0.95)
	if is_ready:
		var pulse: float = (sin(pulse_phase) + 1.0) * 0.5
		bg_color = bg_color.lerp(Color(0.25, 0.2, 0.05), pulse)
	elif is_active:
		bg_color = Color(0.05, 0.18, 0.3)

	draw_circle(center, radius, bg_color)

	# Outer border ring
	var border_color := Color(0.25, 0.35, 0.55, 0.8)
	if is_ready:
		border_color = Color(1.0, 0.85, 0.2, 0.95)
	elif is_active:
		border_color = Color(0.3, 0.85, 1.0, 0.95)
	draw_arc(center, radius, 0.0, TAU, 36, border_color, 3.0)

	# Charge progress arc (starts at 12 o'clock / -PI/2)
	if not is_active:
		var fill_color := Color(0.2, 0.8, 1.0, 0.9) if not is_ready else Color(1.0, 0.8, 0.2, 1.0)
		var end_angle := -PI * 0.5 + (charge / 100.0) * TAU
		if charge > 0.5:
			draw_arc(center, radius - 3.0, -PI * 0.5, end_angle, 40, fill_color, 5.0)

	# Pulse ring when ready
	if is_ready:
		var pulse_rad := radius + sin(pulse_phase) * 4.0
		draw_arc(center, pulse_rad, 0.0, TAU, 36, Color(1.0, 0.85, 0.2, 0.4), 2.0)
