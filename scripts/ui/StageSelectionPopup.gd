class_name StageSelectionPopup
extends Control

## Popup dialog allowing players to browse unlocked stages and jump directly to farm earlier stages.

signal stage_chosen(stage_num: int)

@onready var highest_cleared_label: Label = $Panel/Margin/VBox/Header/HighestLabel
@onready var grid_container: GridContainer = $Panel/Margin/VBox/Scroll/GridContainer
@onready var close_button: Button = $Panel/Margin/VBox/CloseButton

func _ready() -> void:
	close_button.pressed.connect(close)
	populate_stages()

func open() -> void:
	visible = true
	populate_stages()

func close() -> void:
	visible = false

func populate_stages() -> void:
	if not grid_container:
		return

	for child in grid_container.get_children():
		grid_container.remove_child(child)
		child.queue_free()

	var cur: int = StageManager.current_stage
	var max_unlocked: int = StageManager.highest_stage_unlocked
	var highest_cleared: int = StageManager.highest_stage_cleared

	if highest_cleared_label:
		highest_cleared_label.text = "Highest Stage Cleared: Stage %d" % highest_cleared

	for stage_num in range(1, max_unlocked + 1):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(190, 85)
		var is_boss: bool = (stage_num % BalanceConfig.BOSS_STAGE_INTERVAL == 0)

		var text := ""
		if is_boss:
			text = "👑 BOSS\nSTAGE %d" % stage_num
		else:
			text = "STAGE %d" % stage_num

		if stage_num == cur:
			text += "\n[ACTIVE]"

		btn.text = text
		btn.add_theme_font_size_override("font_size", 21)

		if is_boss:
			btn.modulate = Color(1.0, 0.4, 0.4)
		elif stage_num == cur:
			btn.modulate = Color(0.3, 1.0, 0.7)
		else:
			btn.modulate = Color(0.75, 0.85, 1.0)

		btn.pressed.connect(func():
			StageManager.select_stage(stage_num)
			stage_chosen.emit(stage_num)
			close()
		)
		grid_container.add_child(btn)
