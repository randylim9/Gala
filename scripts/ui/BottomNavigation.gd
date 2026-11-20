class_name BottomNavigation
extends Control

## Persistent bottom navigation bar with 4 tabs: Battle, Upgrade, Rebirth, Settings.

signal tab_changed(tab_name: String)

@onready var btn_battle: Button = $HBox/BtnBattle
@onready var btn_upgrade: Button = $HBox/BtnUpgrade
@onready var btn_rebirth: Button = $HBox/BtnRebirth
@onready var btn_settings: Button = $HBox/BtnSettings

var current_tab: String = "battle"

func _ready() -> void:
	btn_battle.pressed.connect(func(): select_tab("battle"))
	btn_upgrade.pressed.connect(func(): select_tab("upgrade"))
	btn_rebirth.pressed.connect(func(): select_tab("rebirth"))
	btn_settings.pressed.connect(func(): select_tab("settings"))
	update_tab_highlights()

func select_tab(tab_name: String) -> void:
	if current_tab == tab_name:
		update_tab_highlights()  # re-press: toggle buttons must stay lit
		return
	current_tab = tab_name
	update_tab_highlights()
	AudioManager.play_sfx("tab")
	tab_changed.emit(current_tab)

## Tabs are toggle buttons; the pressed state draws the glowing top bar (NavButton theme).
func update_tab_highlights() -> void:
	btn_battle.set_pressed_no_signal(current_tab == "battle")
	btn_upgrade.set_pressed_no_signal(current_tab == "upgrade")
	btn_rebirth.set_pressed_no_signal(current_tab == "rebirth")
	btn_settings.set_pressed_no_signal(current_tab == "settings")
	_update_btn_tint(btn_battle, current_tab == "battle")
	_update_btn_tint(btn_upgrade, current_tab == "upgrade")
	_update_btn_tint(btn_rebirth, current_tab == "rebirth")
	_update_btn_tint(btn_settings, current_tab == "settings")

func _update_btn_tint(btn: Button, active: bool) -> void:
	var vbox := btn.get_node_or_null("VBox")
	if not vbox:
		return
	var icon := vbox.get_node_or_null("Icon") as TextureRect
	var lbl := vbox.get_node_or_null("Label") as Label
	var color := UIStyle.CYAN if active else UIStyle.TEXT_MUTED
	if icon:
		icon.modulate = color
	if lbl:
		lbl.add_theme_color_override("font_color", color)
