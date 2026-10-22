class_name Main
extends Control

## Top-level game orchestrator managing the battle simulation, expandable menu sheet, and bottom navigation.

const MIN_TOP_Y: float = 360.0
const MAX_TOP_Y: float = 1344.0

@onready var battle_area: BattleArea = $BattleArea
@onready var menu_sheet: Control = $MenuSheet
@onready var drag_handle: Control = $MenuSheet/DragHandle
@onready var drag_label: Label = $MenuSheet/DragHandle/DragLabel
@onready var drag_pill: Panel = $MenuSheet/DragHandle/DragPill
@onready var bottom_navigation: BottomNavigation = $BottomNavigation

@onready var battle_menu: Control = $MenuSheet/ContentArea/BattleMenu
@onready var upgrade_menu: Control = $MenuSheet/ContentArea/UpgradeMenu
@onready var rebirth_menu: Control = $MenuSheet/ContentArea/RebirthMenu
@onready var settings_menu: Control = $MenuSheet/ContentArea/SettingsMenu

var is_expanded: bool = false
var is_dragging_sheet: bool = false
var drag_start_mouse_y: float = 0.0
var drag_start_offset_top: float = MAX_TOP_Y
var current_tween: Tween = null

func _ready() -> void:
	bottom_navigation.tab_changed.connect(_on_tab_changed)
	drag_handle.gui_input.connect(_on_drag_handle_gui_input)
	GameManager.focus_battle_toggled.connect(_on_focus_battle_toggled)

	# Initial layout setup
	menu_sheet.offset_top = MAX_TOP_Y
	menu_sheet.offset_bottom = -110.0
	switch_tab("battle")
	update_drag_handle_visuals()

func _input(event: InputEvent) -> void:
	# Global safety release listener so fast dragging never gets stuck
	if is_dragging_sheet:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			is_dragging_sheet = false
			var midpoint := (MIN_TOP_Y + MAX_TOP_Y) * 0.5
			set_expanded(menu_sheet.offset_top < midpoint, true)
		elif event is InputEventScreenTouch and not event.pressed:
			is_dragging_sheet = false
			var midpoint := (MIN_TOP_Y + MAX_TOP_Y) * 0.5
			set_expanded(menu_sheet.offset_top < midpoint, true)

func _on_tab_changed(tab_name: String) -> void:
	switch_tab(tab_name)

func switch_tab(tab_name: String) -> void:
	battle_menu.visible = (tab_name == "battle")
	upgrade_menu.visible = (tab_name == "upgrade")
	rebirth_menu.visible = (tab_name == "rebirth")
	settings_menu.visible = (tab_name == "settings")

func _on_focus_battle_toggled(enabled: bool) -> void:
	if enabled and is_expanded:
		# Collapse immediately when Focus Battle is activated
		set_expanded(false, true)
	update_drag_handle_visuals()

func _on_drag_handle_gui_input(event: InputEvent) -> void:
	# If Focus Battle is ON, user cannot drag or expand the menu
	if GameManager.focus_battle_enabled:
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				is_dragging_sheet = true
				drag_start_mouse_y = event.global_position.y
				drag_start_offset_top = menu_sheet.offset_top
				if current_tween and current_tween.is_valid():
					current_tween.kill()
			else:
				if is_dragging_sheet:
					is_dragging_sheet = false
					var total_drag := absf(event.global_position.y - drag_start_mouse_y)
					if total_drag < 12.0:
						# Considered a tap -> toggle state
						toggle_expanded()
					else:
						# Snap to closest state
						var midpoint := (MIN_TOP_Y + MAX_TOP_Y) * 0.5
						var should_expand := menu_sheet.offset_top < midpoint
						set_expanded(should_expand, true)

	elif event is InputEventMouseMotion:
		if is_dragging_sheet:
			var delta_y: float = (event as InputEventMouseMotion).global_position.y - drag_start_mouse_y
			menu_sheet.offset_top = clampf(drag_start_offset_top + delta_y, MIN_TOP_Y, MAX_TOP_Y)

	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			is_dragging_sheet = true
			drag_start_mouse_y = touch.position.y
			drag_start_offset_top = menu_sheet.offset_top
			if current_tween and current_tween.is_valid():
				current_tween.kill()
		else:
			if is_dragging_sheet:
				is_dragging_sheet = false
				var total_drag: float = absf(touch.position.y - drag_start_mouse_y)
				if total_drag < 12.0:
					toggle_expanded()
				else:
					var midpoint: float = (MIN_TOP_Y + MAX_TOP_Y) * 0.5
					set_expanded(menu_sheet.offset_top < midpoint, true)

	elif event is InputEventScreenDrag:
		if is_dragging_sheet:
			var drag := event as InputEventScreenDrag
			var delta_y: float = drag.position.y - drag_start_mouse_y
			menu_sheet.offset_top = clampf(drag_start_offset_top + delta_y, MIN_TOP_Y, MAX_TOP_Y)

func toggle_expanded() -> void:
	if GameManager.focus_battle_enabled:
		return
	set_expanded(not is_expanded, true)

func set_expanded(p_expanded: bool, animate: bool = true) -> void:
	if p_expanded and GameManager.focus_battle_enabled:
		return

	is_expanded = p_expanded
	var target_top_y := MIN_TOP_Y if is_expanded else MAX_TOP_Y

	if animate:
		if current_tween and current_tween.is_valid():
			current_tween.kill()
		current_tween = create_tween()
		current_tween.set_trans(Tween.TRANS_CUBIC)
		current_tween.set_ease(Tween.EASE_OUT)
		current_tween.tween_property(menu_sheet, "offset_top", target_top_y, 0.28)
	else:
		menu_sheet.offset_top = target_top_y

	update_drag_handle_visuals()

func update_drag_handle_visuals() -> void:
	if not drag_label or not drag_pill:
		return

	if GameManager.focus_battle_enabled:
		drag_label.text = "🔒 FOCUS BATTLE ACTIVE (MENU LOCKED)"
		drag_label.modulate = Color(1.0, 0.8, 0.3)
		drag_pill.modulate = Color(0.8, 0.6, 0.2, 0.5)
	else:
		if is_expanded:
			drag_label.text = "▼ DRAG DOWN TO COLLAPSE ▼"
			drag_label.modulate = Color(0.6, 0.8, 1.0)
			drag_pill.modulate = Color(0.3, 0.7, 1.0, 0.8)
		else:
			drag_label.text = "▲ DRAG UP TO EXTEND MENU ▲"
			drag_label.modulate = Color(0.7, 0.85, 1.0)
			drag_pill.modulate = Color(0.4, 0.8, 1.0, 0.8)
