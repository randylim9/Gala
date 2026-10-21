class_name Main
extends Control

## Top-level game orchestrator managing the 70/30 portrait layout and menu tabs.

@onready var battle_area: BattleArea = $Layout/BattleContainer/BattleArea
@onready var menu_container: Control = $Layout/MenuContainer
@onready var bottom_navigation: BottomNavigation = $Layout/BottomNavigation

@onready var battle_menu: Control = $Layout/MenuContainer/BattleMenu
@onready var upgrade_menu: Control = $Layout/MenuContainer/UpgradeMenu
@onready var rebirth_menu: Control = $Layout/MenuContainer/RebirthMenu
@onready var settings_menu: Control = $Layout/MenuContainer/SettingsMenu

func _ready() -> void:
	bottom_navigation.tab_changed.connect(_on_tab_changed)
	switch_tab("battle")

func _on_tab_changed(tab_name: String) -> void:
	switch_tab(tab_name)

func switch_tab(tab_name: String) -> void:
	battle_menu.visible = (tab_name == "battle")
	upgrade_menu.visible = (tab_name == "upgrade")
	rebirth_menu.visible = (tab_name == "rebirth")
	settings_menu.visible = (tab_name == "settings")
