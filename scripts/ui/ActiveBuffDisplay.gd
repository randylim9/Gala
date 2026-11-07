class_name ActiveBuffDisplay
extends Control

## UI component displaying active buff icons, names, timers, and expiration warnings.

@onready var container: HBoxContainer = $ScrollContainer/HBoxContainer

var buff_cards: Dictionary = {}

func _ready() -> void:
	if is_instance_valid(BuffManager):
		BuffManager.buffs_updated.connect(_update_display)
		BuffManager.buff_activated.connect(_on_buff_activated)
		BuffManager.buff_expired.connect(_on_buff_expired)
	_update_display()

func _update_display() -> void:
	if not is_instance_valid(BuffManager):
		visible = false
		return

	var active: Dictionary = BuffManager.get_active_buffs()
	if active.is_empty():
		visible = false
		_clear_all_cards()
		return

	visible = true

	# Remove any card no longer active
	var current_card_ids: Array = buff_cards.keys()
	for b_id in current_card_ids:
		if not active.has(b_id):
			if is_instance_valid(buff_cards[b_id]):
				buff_cards[b_id].queue_free()
			buff_cards.erase(b_id)

	# Update or create card for each active buff
	for b_id in active.keys():
		var time_left: float = active[b_id]
		var card: PanelContainer = buff_cards.get(b_id, null)
		if card == null or not is_instance_valid(card):
			card = _create_buff_card(b_id)
			buff_cards[b_id] = card
			container.add_child(card)

		_update_buff_card(card, b_id, time_left)

func _create_buff_card(buff_id: String) -> PanelContainer:
	var def := BuffData.get_buff_def(buff_id)
	var card := PanelContainer.new()
	card.name = "Card_" + buff_id
	card.custom_minimum_size = Vector2(170, 56)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.10, 0.16, 0.92)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = def.get("color", Color.WHITE)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_right = 8
	style.corner_radius_bottom_left = 8
	card.add_theme_stylebox_override("panel", style)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_bottom", 4)
	card.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(hbox)

	var icon_lbl := Label.new()
	icon_lbl.name = "Icon"
	icon_lbl.text = def.get("icon", "✨")
	icon_lbl.add_theme_font_size_override("font_size", 24)
	hbox.add_child(icon_lbl)

	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.name = "Title"
	title_lbl.text = def.get("name", "Buff")
	title_lbl.add_theme_font_size_override("font_size", 14)
	title_lbl.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	vbox.add_child(title_lbl)

	var time_lbl := Label.new()
	time_lbl.name = "Time"
	time_lbl.text = "60s"
	time_lbl.add_theme_font_size_override("font_size", 14)
	time_lbl.add_theme_color_override("font_color", def.get("color", Color.WHITE))
	vbox.add_child(time_lbl)

	return card

func _update_buff_card(card: PanelContainer, buff_id: String, time_left: float) -> void:
	var def := BuffData.get_buff_def(buff_id)
	var time_lbl: Label = card.find_child("Time", true, false)
	if time_lbl:
		time_lbl.text = "%ds" % int(ceil(time_left))
		# Expiration warning: pulsing / flashing when <= 10 seconds remain
		if time_left <= 10.0:
			var flash: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.015)
			time_lbl.add_theme_color_override("font_color", Color(1.0, 0.3, 0.3).lerp(Color(1.0, 0.9, 0.2), flash))
			card.modulate.a = 0.75 + 0.25 * flash
		else:
			time_lbl.add_theme_color_override("font_color", def.get("color", Color.WHITE))
			card.modulate.a = 1.0

func _clear_all_cards() -> void:
	for c in buff_cards.values():
		if is_instance_valid(c):
			c.queue_free()
	buff_cards.clear()

func _on_buff_activated(_buff_id: String, _duration: float) -> void:
	_update_display()

func _on_buff_expired(_buff_id: String) -> void:
	_update_display()
