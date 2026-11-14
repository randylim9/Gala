class_name Main
extends Control

## Top-level game orchestrator managing the battle simulation, expandable menu sheet, and bottom navigation.

const MIN_TOP_Y: float = 360.0
const MAX_TOP_Y: float = 1344.0

@onready var battle_area: BattleArea = $BattleArea
@onready var backdrop_dismiss: Control = $BackdropDismiss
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
var _last_shown_menu: Control = null

var tutorial_overlay: TutorialOverlay = null
var _tutorial_prev_tab: String = "battle"
var _tutorial_prev_expanded: bool = false

## Chapters opened by the player visiting a tab keep that tab open afterwards.
const TUTORIAL_KEEP_LAYOUT_CHAPTERS: Array[String] = ["upgrade_tab", "rebirth_tab"]

## Targets on the battlefield; the expanded menu sheet would hide them.
const TUTORIAL_BATTLE_AREA_TARGETS: Array[String] = [
	"player", "defense_line", "bubble", "boss_hud", "stage_progress", "auto_button", "speed_button",
]

## UI elements the tutorial can spotlight, as paths relative to Main.
const TUTORIAL_TARGET_PATHS: Dictionary = {
	"stage_progress": "BattleArea/TopBar/StageInfoContainer",
	"auto_button": "BattleArea/TopBar/ButtonsColumn/AutoButton",
	"speed_button": "BattleArea/TopBar/ButtonsColumn/SpeedUpButton",
	"boss_hud": "BattleArea/BossHud",
	"currency": "MenuSheet/ContentArea/BattleMenu/Margin/VBox/CurrencyHBox",
	"ultimate": "MenuSheet/ContentArea/BattleMenu/Margin/VBox/CurrencyHBox/UltimateButton",
	"stage_nav": "MenuSheet/ContentArea/BattleMenu/Margin/VBox/StageSelectHBox",
	"stats": "MenuSheet/ContentArea/BattleMenu/Margin/VBox/StatsGrid",
	"drag_handle": "MenuSheet/DragHandle",
	"upgrade_buy_qty": "MenuSheet/ContentArea/UpgradeMenu/Margin/VBox/ControlsHBox",
	"upgrade_categories": "MenuSheet/ContentArea/UpgradeMenu/Margin/VBox/CategoryHBox",
	"upgrade_list": "MenuSheet/ContentArea/UpgradeMenu/Margin/VBox/Scroll",
	"rebirth_banner": "MenuSheet/ContentArea/RebirthMenu/Margin/VBox/PrestigeBanner",
	"rebirth_button": "MenuSheet/ContentArea/RebirthMenu/Margin/VBox/PrestigeBanner/Margin/VBox/RebirthButton",
	"rebirth_list": "MenuSheet/ContentArea/RebirthMenu/Margin/VBox/Scroll",
	"auto_rebirth": "MenuSheet/ContentArea/SettingsMenu/Margin/VBox/Scroll/ContentVBox/AutomationBox",
	"nav_upgrade": "BottomNavigation/HBox/BtnUpgrade",
	"nav_rebirth": "BottomNavigation/HBox/BtnRebirth",
	"offline_popup": "OfflineEarningsPopup/Panel",
}

func _ready() -> void:
	bottom_navigation.tab_changed.connect(_on_tab_changed)
	drag_handle.gui_input.connect(_on_drag_handle_gui_input)
	backdrop_dismiss.gui_input.connect(_on_backdrop_dismiss_gui_input)

	# Initial layout setup
	menu_sheet.offset_top = MAX_TOP_Y
	menu_sheet.offset_bottom = -110.0
	backdrop_dismiss.visible = false
	switch_tab("battle")
	update_drag_handle_visuals()
	_setup_tutorial()

func _input(event: InputEvent) -> void:
	if not is_dragging_sheet:
		return

	if event is InputEventMouseMotion:
		_process_drag(event.global_position.y)
		get_viewport().set_input_as_handled()

	elif event is InputEventScreenDrag:
		_process_drag(event.position.y)
		get_viewport().set_input_as_handled()

	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_end_drag(event.global_position.y)
		get_viewport().set_input_as_handled()

	elif event is InputEventScreenTouch and not event.pressed:
		_end_drag(event.position.y)
		get_viewport().set_input_as_handled()

func _on_tab_changed(tab_name: String) -> void:
	switch_tab(tab_name)

func switch_tab(tab_name: String) -> void:
	battle_menu.visible = (tab_name == "battle")
	upgrade_menu.visible = (tab_name == "upgrade")
	rebirth_menu.visible = (tab_name == "rebirth")
	settings_menu.visible = (tab_name == "settings")
	var shown: Control = {"battle": battle_menu, "upgrade": upgrade_menu, "rebirth": rebirth_menu, "settings": settings_menu}.get(tab_name)
	if shown and shown != _last_shown_menu:
		if get_tree().paused:
			shown.modulate.a = 1.0
		else:
			UIFx.fade_in(shown)
	_last_shown_menu = shown

func _on_drag_handle_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_start_drag(event.global_position.y)
		else:
			if is_dragging_sheet:
				_end_drag(event.global_position.y)

	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		# In _gui_input, touch.position is local to this Control node.
		# drag_handle.global_position is canvas-space which equals viewport-space in a full-screen UI.
		# InputEventScreenDrag.position in _input() is also viewport-space, so the coordinate spaces match.
		var viewport_y: float = drag_handle.global_position.y + touch.position.y
		if touch.pressed:
			_start_drag(viewport_y)
		else:
			if is_dragging_sheet:
				_end_drag(viewport_y)

func _on_backdrop_dismiss_gui_input(event: InputEvent) -> void:
	if not is_expanded:
		return
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		set_expanded(false, true)
		get_viewport().set_input_as_handled()

func _start_drag(global_y: float) -> void:
	is_dragging_sheet = true
	drag_start_mouse_y = global_y
	drag_start_offset_top = menu_sheet.offset_top
	if current_tween and current_tween.is_valid():
		current_tween.kill()

func _process_drag(global_y: float) -> void:
	var delta_y: float = global_y - drag_start_mouse_y
	menu_sheet.offset_top = clampf(drag_start_offset_top + delta_y, MIN_TOP_Y, MAX_TOP_Y)

func _end_drag(global_y: float) -> void:
	is_dragging_sheet = false
	var total_drag := absf(global_y - drag_start_mouse_y)
	if total_drag < 12.0:
		toggle_expanded()
	else:
		var midpoint := (MIN_TOP_Y + MAX_TOP_Y) * 0.5
		var should_expand := menu_sheet.offset_top < midpoint
		set_expanded(should_expand, true)

func toggle_expanded() -> void:
	set_expanded(not is_expanded, true)

func set_expanded(p_expanded: bool, animate: bool = true) -> void:
	is_expanded = p_expanded
	if backdrop_dismiss:
		backdrop_dismiss.visible = is_expanded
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

# ── Tutorial host API (used by TutorialOverlay) ─────────────────────

func _setup_tutorial() -> void:
	# Own CanvasLayer so it sits above the menu sheet / nav / popups (which use z_index 20-60)
	# for both drawing and input picking.
	var layer := CanvasLayer.new()
	layer.name = "TutorialLayer"
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	tutorial_overlay = TutorialOverlay.new()
	tutorial_overlay.host = self
	layer.add_child(tutorial_overlay)

	bottom_navigation.tab_changed.connect(TutorialManager.notify_tab_opened)
	if is_instance_valid(battle_area.buff_bubble_spawner):
		battle_area.buff_bubble_spawner.bubble_spawned.connect(func(_b): TutorialManager.notify_bubble_spawned())
	TutorialManager.chapter_started.connect(_on_tutorial_chapter_started)
	TutorialManager.chapter_finished.connect(_on_tutorial_chapter_finished)
	TutorialManager.check_progress_unlocks()

func ensure_active_menu_visible() -> void:
	if _last_shown_menu and is_instance_valid(_last_shown_menu):
		_last_shown_menu.modulate.a = 1.0

func can_show_tutorial(chapter_id: String) -> bool:
	if is_dragging_sheet:
		return false
	var offline_popup := get_node_or_null("OfflineEarningsPopup") as Control
	var offline_open := offline_popup != null and offline_popup.visible
	if chapter_id == "offline":
		return true
	if offline_open:
		return false  # let the player claim first
	if chapter_id == "first_boss" and StageManager.is_boss_stage and not battle_area.boss_hud.visible:
		return false  # wait for the boss to actually spawn
	return true

func prepare_tutorial_step(step: Dictionary) -> void:
	if step.has("tab"):
		bottom_navigation.select_tab(String(step["tab"]))
	if step.has("expand"):
		set_expanded(bool(step["expand"]), false)
	elif is_expanded and String(step.get("target", "")) in TUTORIAL_BATTLE_AREA_TARGETS:
		# The expanded sheet covers the battlefield, so pull it down to reveal the target.
		set_expanded(false, false)

func get_tutorial_target_rect(key: String) -> Rect2:
	match key:
		"player":
			var p := battle_area.player_instance
			if p and is_instance_valid(p):
				var c := p.get_global_transform_with_canvas().origin
				return Rect2(c - Vector2(90, 90), Vector2(180, 180))
			return Rect2()
		"defense_line":
			return Rect2(0, 1290, size.x, 60)
		"upgrade_first_card":
			var cards := get_node_or_null("MenuSheet/ContentArea/UpgradeMenu/Margin/VBox/Scroll/CardsContainer")
			if cards and cards.get_child_count() > 0 and (cards.get_child(0) as Control).is_visible_in_tree():
				return (cards.get_child(0) as Control).get_global_rect()
			return Rect2()
		"bubble":
			var spawner = battle_area.buff_bubble_spawner
			if is_instance_valid(spawner) and spawner.has_active_bubble():
				var b: Control = spawner.active_bubble
				return b.get_global_rect().grow(16.0)
			return Rect2()
	var path: String = TUTORIAL_TARGET_PATHS.get(key, "")
	if path == "":
		return Rect2()
	var node := get_node_or_null(path) as Control
	if node == null or not node.is_visible_in_tree():
		return Rect2()
	# Clip to the visible part of the screen (scroll lists can extend past it).
	return node.get_global_rect().intersection(Rect2(Vector2.ZERO, size))

func _on_tutorial_chapter_started(_chapter_id: String) -> void:
	_tutorial_prev_tab = bottom_navigation.current_tab
	_tutorial_prev_expanded = is_expanded

func _on_tutorial_chapter_finished(chapter_id: String, _skipped: bool) -> void:
	if chapter_id in TUTORIAL_KEEP_LAYOUT_CHAPTERS:
		return
	bottom_navigation.select_tab(_tutorial_prev_tab)
	set_expanded(_tutorial_prev_expanded, false)

func update_drag_handle_visuals() -> void:
	if not drag_label or not drag_pill:
		return

	if is_expanded:
		drag_label.text = "▼ DRAG DOWN TO COLLAPSE ▼"
		drag_pill.modulate = Color(1, 1, 1, 1.0)
	else:
		drag_label.text = "▲ DRAG UP TO EXTEND MENU ▲"
		drag_pill.modulate = Color(1, 1, 1, 0.75)
