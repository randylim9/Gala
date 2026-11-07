class_name BuffNotification
extends Control

## Sleek floating notification displayed when a buff is activated.

@onready var panel: PanelContainer = $Panel
@onready var header_label: Label = $Panel/Margin/VBox/HeaderLabel
@onready var buff_label: Label = $Panel/Margin/VBox/BuffLabel

func show_buff(buff_id: String) -> void:
	var def := BuffData.get_buff_def(buff_id)
	var buff_name: String = def.get("name", "Buff")
	var icon: String = def.get("icon", "✨")
	var col: Color = def.get("color", Color.WHITE)
	var duration: int = int(def.get("duration", BuffData.DEFAULT_BUFF_DURATION))

	header_label.text = "⚡ BUFF ACTIVATED! ⚡"
	buff_label.text = "%s %s - %ds" % [icon, buff_name.to_upper(), duration]
	buff_label.add_theme_color_override("font_color", col)

	# Update panel border color
	var style: StyleBoxFlat = panel.get_theme_stylebox("panel")
	if style:
		style = style.duplicate() as StyleBoxFlat
		style.border_color = col
		panel.add_theme_stylebox_override("panel", style)

	# Animation: pop in, hover, float up and fade out
	modulate.a = 0.0
	scale = Vector2(0.85, 0.85)
	pivot_offset = size * 0.5

	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(self, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.2)
	tw.tween_property(self, "position:y", position.y - 45.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.4)
	tw.finished.connect(queue_free)
