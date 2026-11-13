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
	UIFx.popup_in($Panel)

func close() -> void:
	visible = false

## Esc / Android back button closes the popup.
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and visible:
		close()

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
		btn.custom_minimum_size = Vector2(0, 110)
		var is_boss: bool = (stage_num % BalanceConfig.BOSS_STAGE_INTERVAL == 0)

		var text := ""
		if is_boss:
			text = "👑 BOSS\nSTAGE %d" % stage_num
		else:
			text = "STAGE %d" % stage_num

		if stage_num == cur:
			text += "\n[ACTIVE]"

		btn.text = text
		btn.add_theme_font_size_override("font_size", 24)
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# Active stage = green, boss = red, others = neutral glass.
		if stage_num == cur:
			btn.theme_type_variation = &"BuyButton"
		elif is_boss:
			btn.theme_type_variation = &"DangerButton"
		else:
			btn.theme_type_variation = &"SecondaryButton"

		btn.pressed.connect(func():
			StageManager.select_stage(stage_num)
			stage_chosen.emit(stage_num)
			close()
		)
		grid_container.add_child(btn)
