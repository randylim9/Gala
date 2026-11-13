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
var refund_button: RefundButton = null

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

	# Rarely used, so it sits at the end of the list instead of cluttering the header.
	refund_button = RefundButton.create("standard")
	cards_container.add_child(refund_button)

	filter_cards_by_category()

func select_buy_mode(mode: String) -> void:
	AudioManager.play_sfx("click")
	UpgradeManager.set_buy_mode(mode)
	update_multiplier_buttons()

func update_multiplier_buttons() -> void:
	# Chip buttons are toggles; the pressed state is the "selected" look (ChipButton theme).
	var cur := UpgradeManager.current_buy_mode
	btn_1x.set_pressed_no_signal(cur == "1x")
	btn_10x.set_pressed_no_signal(cur == "10x")
	btn_100x.set_pressed_no_signal(cur == "100x")
	btn_max.set_pressed_no_signal(cur == "MAX")

func select_category(cat: String) -> void:
	AudioManager.play_sfx("click")
	current_category = cat
	update_category_buttons()
	filter_cards_by_category()

func update_category_buttons() -> void:
	btn_cat_all.set_pressed_no_signal(current_category == "all")
	btn_cat_combat.set_pressed_no_signal(current_category == "combat")
	btn_cat_utility.set_pressed_no_signal(current_category == "utility")
	btn_cat_special.set_pressed_no_signal(current_category == "special")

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
