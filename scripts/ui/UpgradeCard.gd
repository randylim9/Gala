class_name UpgradeCard
extends PanelContainer

## Dynamic upgrade card showing level, effect preview, and reactive multi-level buy button.

@onready var icon_rect: TextureRect = $Margin/HBox/IconBadge/IconRect
var icon_label: Label = null
@onready var name_label: Label = $Margin/HBox/InfoBox/TitleHBox/NameLabel
@onready var level_label: Label = $Margin/HBox/InfoBox/TitleHBox/LevelLabel
@onready var desc_label: Label = $Margin/HBox/InfoBox/DescLabel
@onready var preview_label: Label = $Margin/HBox/InfoBox/PreviewLabel
@onready var buy_button: Button = $Margin/HBox/BuyButton

var upgrade_id: String = ""

func _ready() -> void:
	buy_button.pressed.connect(_on_buy_button_pressed)
	UpgradeManager.buy_multiplier_changed.connect(_on_multiplier_changed)
	UpgradeManager.upgrade_purchased.connect(_on_upgrade_purchased)
	CurrencyManager.gold_changed.connect(_on_currency_changed)
	CurrencyManager.diamonds_changed.connect(_on_currency_changed)

func setup(p_id: String) -> void:
	upgrade_id = p_id
	if not is_node_ready():
		await ready
	update_card()

func update_card() -> void:
	if upgrade_id.is_empty():
		return

	var cfg: Dictionary = UpgradeManager.upgrade_configs.get(upgrade_id, {})
	if cfg.is_empty():
		return

	var cur_lvl: int = UpgradeManager.get_level(upgrade_id)
	var max_lvl: int = cfg.get("max_level", -1)
	var is_maxed: bool = (max_lvl > 0 and cur_lvl >= max_lvl)
	var is_diamond: bool = (cfg.get("currency", "gold") == "diamond")
	var curr_symbol: String = "DIA" if is_diamond else "G"

	if icon_rect:
		icon_rect.texture = IconManager.get_icon(cfg.get("icon", upgrade_id))
	name_label.text = cfg.get("name", "Upgrade")
	desc_label.text = cfg.get("desc", "")

	if is_maxed:
		level_label.text = "LV. MAX"
		level_label.add_theme_color_override("font_color", UIStyle.GOLD)
		preview_label.text = "Maximum level reached"
		buy_button.text = "MAXED\n--"
		buy_button.disabled = true
		buy_button.remove_theme_color_override("font_disabled_color")
		return

	level_label.text = "LV. %d" % cur_lvl
	level_label.remove_theme_color_override("font_color")
	# Diamond upgrades get the cyan button so the currency is obvious at a glance.
	buy_button.theme_type_variation = &"PrimaryButton" if is_diamond else &"BuyButton"
	# Unaffordable: the disabled style is greyed; tint the price red so the reason is clear.
	buy_button.add_theme_color_override("font_disabled_color", UIStyle.RED.lightened(0.2))

	# Determine purchase quantity and cost
	var count: int = UpgradeManager.resolve_purchase_count(upgrade_id)
	var total_cost: BigNumber
	var can_afford: bool = false
	var user_currency: BigNumber = CurrencyManager.diamonds if is_diamond else CurrencyManager.gold

	if count <= 0:
		# Player can't even afford 1 in MAX mode or general unaffordable
		count = 1
		total_cost = UpgradeManager.get_single_cost(upgrade_id, cur_lvl)
		can_afford = false
		buy_button.disabled = true
		buy_button.text = "+1 LVL\n%s %s" % [total_cost.to_formatted_string(), curr_symbol]
	else:
		total_cost = UpgradeManager.get_total_cost(upgrade_id, cur_lvl, count)
		can_afford = user_currency.is_greater_equal(total_cost)
		buy_button.disabled = not can_afford

		var count_str: String = ("+%d LVL" % count) if UpgradeManager.current_buy_mode != "MAX" else ("+%d (MAX)" % count)
		buy_button.text = "%s\n%s %s" % [count_str, total_cost.to_formatted_string(), curr_symbol]

	# Stat preview
	preview_label.text = "Upgrade: LV.%d ➔ LV.%d" % [cur_lvl, cur_lvl + count]

func _on_buy_button_pressed() -> void:
	if upgrade_id.is_empty():
		return
	var count: int = UpgradeManager.resolve_purchase_count(upgrade_id)
	if count <= 0:
		count = 1
	var success: bool = UpgradeManager.buy_upgrade(upgrade_id, count)
	if success:
		update_card()

func _on_multiplier_changed(_mode: String) -> void:
	update_card()

func _on_upgrade_purchased(p_id: String, _new_lvl: int) -> void:
	if p_id == upgrade_id:
		update_card()

func _on_currency_changed(_val: BigNumber) -> void:
	update_card()
