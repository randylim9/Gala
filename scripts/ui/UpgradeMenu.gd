class_name UpgradeMenu
extends Control

## Upgrades screen with currency tracker, 1x/10x/100x/MAX multiplier buttons, category filtering, and scroll list.

@onready var gold_label: Label = $Margin/VBox/Header/CurrencyHBox/GoldBox/Margin/HBox/GoldLabel
@onready var diamond_label: Label = $Margin/VBox/Header/CurrencyHBox/DiamondBox/Margin/HBox/DiamondLabel

@onready var btn_1x: Button = $Margin/VBox/ControlsHBox/MultiplierHBox/Btn1x
@onready var btn_10x: Button = $Margin/VBox/ControlsHBox/MultiplierHBox/Btn10x
@onready var btn_100x: Button = $Margin/VBox/ControlsHBox/MultiplierHBox/Btn100x
@onready var btn_max: Button = $Margin/VBox/ControlsHBox/MultiplierHBox/BtnMax

@onready var btn_cat_all: Button = $Margin/VBox/CategoryHBox/BtnAll
@onready var btn_cat_combat: Button = $Margin/VBox/CategoryHBox/BtnCombat
@onready var btn_cat_utility: Button = $Margin/VBox/CategoryHBox/BtnUtility
@onready var btn_cat_special: Button = $Margin/VBox/CategoryHBox/BtnSpecial

@onready var cards_container: VBoxContainer = $Margin/VBox/Scroll/CardsContainer

var upgrade_card_scene: PackedScene = preload("res://scenes/ui/UpgradeCard.tscn")
var current_category: String = "all"
var instantiated_cards: Dictionary = {} # id -> UpgradeCard

func _ready() -> void:
	# Currency connections
	CurrencyManager.gold_changed.connect(_on_gold_changed)
	CurrencyManager.diamonds_changed.connect(_on_diamonds_changed)

	# Multiplier buttons
	btn_1x.pressed.connect(func(): select_buy_mode("1x"))
	btn_10x.pressed.connect(func(): select_buy_mode("10x"))
	btn_100x.pressed.connect(func(): select_buy_mode("100x"))
	btn_max.pressed.connect(func(): select_buy_mode("MAX"))

	# Category buttons
	btn_cat_all.pressed.connect(func(): select_category("all"))
	btn_cat_combat.pressed.connect(func(): select_category("combat"))
	btn_cat_utility.pressed.connect(func(): select_category("utility"))
	btn_cat_special.pressed.connect(func(): select_category("special"))

	# Initial population
	populate_cards()
	_on_gold_changed(CurrencyManager.gold)
	_on_diamonds_changed(CurrencyManager.diamonds)
	update_multiplier_buttons()
	update_category_buttons()

func populate_cards() -> void:
	for child in cards_container.get_children():
		child.queue_free()
	instantiated_cards.clear()

	for id in UpgradeManager.upgrade_configs.keys():
		var card: UpgradeCard = upgrade_card_scene.instantiate()
		cards_container.add_child(card)
		card.setup(id)
		instantiated_cards[id] = card

	filter_cards_by_category()

func select_buy_mode(mode: String) -> void:
	AudioManager.play_sfx("click")
	UpgradeManager.set_buy_mode(mode)
	update_multiplier_buttons()

func update_multiplier_buttons() -> void:
	var active_color := Color(0.2, 0.9, 1.0)
	var inactive_color := Color(0.6, 0.65, 0.75)
	var cur := UpgradeManager.current_buy_mode

	btn_1x.modulate = active_color if cur == "1x" else inactive_color
	btn_10x.modulate = active_color if cur == "10x" else inactive_color
	btn_100x.modulate = active_color if cur == "100x" else inactive_color
	btn_max.modulate = active_color if cur == "MAX" else inactive_color

func select_category(cat: String) -> void:
	AudioManager.play_sfx("click")
	current_category = cat
	update_category_buttons()
	filter_cards_by_category()

func update_category_buttons() -> void:
	var active_color := Color(1.0, 0.85, 0.25)
	var inactive_color := Color(0.6, 0.65, 0.75)

	btn_cat_all.modulate = active_color if current_category == "all" else inactive_color
	btn_cat_combat.modulate = active_color if current_category == "combat" else inactive_color
	btn_cat_utility.modulate = active_color if current_category == "utility" else inactive_color
	btn_cat_special.modulate = active_color if current_category == "special" else inactive_color

func filter_cards_by_category() -> void:
	for id in instantiated_cards.keys():
		var card: UpgradeCard = instantiated_cards[id]
		var cfg: Dictionary = UpgradeManager.upgrade_configs.get(id, {})
		var cat: String = cfg.get("category", "")
		card.visible = (current_category == "all" or cat == current_category)

func _on_gold_changed(new_gold: BigNumber) -> void:
	if gold_label and new_gold:
		gold_label.text = new_gold.to_formatted_string()

func _on_diamonds_changed(new_diamonds: BigNumber) -> void:
	if diamond_label and new_diamonds:
		diamond_label.text = new_diamonds.to_formatted_string()
