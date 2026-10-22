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
		return
	current_tab = tab_name
	update_tab_highlights()
	AudioManager.play_sfx("click")
	tab_changed.emit(current_tab)

func update_tab_highlights() -> void:
	var active_color := Color(0.2, 0.8, 1.0)
	var inactive_color := Color(0.55, 0.6, 0.7)

	btn_battle.modulate = active_color if current_tab == "battle" else inactive_color
	btn_upgrade.modulate = active_color if current_tab == "upgrade" else inactive_color
	btn_rebirth.modulate = active_color if current_tab == "rebirth" else inactive_color
	btn_settings.modulate = active_color if current_tab == "settings" else inactive_color
