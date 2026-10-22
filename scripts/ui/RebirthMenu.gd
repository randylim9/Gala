class_name RebirthMenu
extends Control

## Rebirth screen displaying prestige progression, requirement meters, confirmation dialog, and permanent upgrades.

@onready var rebirths_count_label: Label = $Margin/VBox/PrestigeBanner/Margin/VBox/TopRow/RebirthCountLabel
@onready var rp_balance_label: Label = $Margin/VBox/PrestigeBanner/Margin/VBox/TopRow/RpBalanceLabel

@onready var progress_bar: ProgressBar = $Margin/VBox/PrestigeBanner/Margin/VBox/ProgressBar
@onready var progress_label: Label = $Margin/VBox/PrestigeBanner/Margin/VBox/ProgressBar/ProgressLabel

@onready var reward_label: Label = $Margin/VBox/PrestigeBanner/Margin/VBox/RewardLabel
@onready var rebirth_btn: Button = $Margin/VBox/PrestigeBanner/Margin/VBox/RebirthButton

@onready var cards_container: VBoxContainer = $Margin/VBox/Scroll/CardsContainer

@onready var confirm_dialog: PanelContainer = $ConfirmOverlay/ConfirmDialog
@onready var confirm_overlay: Control = $ConfirmOverlay
@onready var confirm_text: Label = $ConfirmOverlay/ConfirmDialog/Margin/VBox/DescLabel
@onready var btn_confirm_yes: Button = $ConfirmOverlay/ConfirmDialog/Margin/VBox/ButtonHBox/BtnYes
@onready var btn_confirm_cancel: Button = $ConfirmOverlay/ConfirmDialog/Margin/VBox/ButtonHBox/BtnCancel

func _ready() -> void:
	CurrencyManager.gold_changed.connect(_on_currency_changed)
	CurrencyManager.rebirth_points_changed.connect(_on_rp_changed)
	RebirthManager.rebirth_performed.connect(_on_rebirth_performed)
	RebirthManager.permanent_upgrade_purchased.connect(_on_perm_upgrade_purchased)

	rebirth_btn.pressed.connect(_on_rebirth_button_pressed)
	btn_confirm_yes.pressed.connect(_on_confirm_yes_pressed)
	btn_confirm_cancel.pressed.connect(_on_confirm_cancel_pressed)

	confirm_overlay.visible = false
	populate_perm_upgrade_cards()
	update_prestige_ui()

func _on_currency_changed(_val: BigNumber) -> void:
	update_prestige_ui()

func _on_rp_changed(_val: BigNumber) -> void:
	update_prestige_ui()
	update_perm_upgrade_cards()

func _on_rebirth_performed(_count: int, _pts: BigNumber) -> void:
	update_prestige_ui()
	update_perm_upgrade_cards()

func _on_perm_upgrade_purchased(_id: String, _new_lvl: int) -> void:
	update_perm_upgrade_cards()
	update_prestige_ui()

func update_prestige_ui() -> void:
	if not rebirths_count_label:
		return

	rebirths_count_label.text = "🔄 REBIRTHS: %d" % RebirthManager.rebirth_count
	rp_balance_label.text = "🟣 %s RP" % CurrencyManager.rebirth_points.to_formatted_string()

	var req := RebirthManager.get_rebirth_gold_requirement()
	var cur := CurrencyManager.gold
	var ratio := RebirthManager.get_rebirth_progress_ratio()

	progress_bar.value = ratio * 100.0
	progress_label.text = "%s / %s Gold (%.0f%%)" % [cur.to_formatted_string(), req.to_formatted_string(), ratio * 100.0]

	var can_reb := RebirthManager.can_rebirth()
	var pts := RebirthManager.calculate_pending_points()
	reward_label.text = "REBIRTH REWARD: +%s REBIRTH POINTS" % pts.to_formatted_string()

	rebirth_btn.disabled = not can_reb
	if can_reb:
		rebirth_btn.text = "✨ ASCEND & REBIRTH (+%s RP) ✨" % pts.to_formatted_string()
		rebirth_btn.modulate = Color(1.0, 0.85, 0.3)
	else:
		rebirth_btn.text = "REQUIRES %s GOLD" % req.to_formatted_string()
		rebirth_btn.modulate = Color(0.7, 0.7, 0.7)

func populate_perm_upgrade_cards() -> void:
	for child in cards_container.get_children():
		child.queue_free()

	for id in RebirthManager.permanent_configs.keys():
		var card := create_perm_card(id)
		cards_container.add_child(card)

func create_perm_card(id: String) -> PanelContainer:
	var cfg: Dictionary = RebirthManager.permanent_configs[id]
	var cur_lvl: int = RebirthManager.get_perm_level(id)
	var max_lvl: int = cfg.get("max_level", -1)
	var is_maxed: bool = (max_lvl > 0 and cur_lvl >= max_lvl)
	var cost := RebirthManager.get_perm_cost(id)
	var can_afford := CurrencyManager.can_afford_rebirth_points(cost)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 96)
	panel.set_meta("perm_id", id)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	margin.add_child(hbox)

	# Icon
	var icon_box := PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(64, 64)
	var icon_lbl := Label.new()
	icon_lbl.text = cfg.get("icon", "✨")
	icon_lbl.add_theme_font_size_override("font_size", 30)
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon_box.add_child(icon_lbl)
	hbox.add_child(icon_box)

	# Info
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = SIZE_EXPAND_FILL
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.name = "TitleLabel"
	title_lbl.text = "%s  (LV. %s)" % [cfg.get("name", "Upgrade"), "MAX" if is_maxed else str(cur_lvl)]
	title_lbl.add_theme_font_size_override("font_size", 22)
	vbox.add_child(title_lbl)

	var desc_lbl := Label.new()
	desc_lbl.name = "DescLabel"
	desc_lbl.text = cfg.get("desc", "")
	desc_lbl.add_theme_font_size_override("font_size", 15)
	desc_lbl.modulate = Color(0.7, 0.75, 0.85)
	vbox.add_child(desc_lbl)

	# Buy Button
	var buy_btn := Button.new()
	buy_btn.name = "BuyButton"
	buy_btn.custom_minimum_size = Vector2(200, 68)
	buy_btn.add_theme_font_size_override("font_size", 18)

	if is_maxed:
		buy_btn.text = "MAXED"
		buy_btn.disabled = true
	else:
		buy_btn.text = "+1 LVL\n🟣 %s RP" % cost.to_formatted_string()
		buy_btn.disabled = not can_afford
		buy_btn.modulate = Color(0.3, 1.0, 0.6) if can_afford else Color(0.85, 0.4, 0.4)

	buy_btn.pressed.connect(func():
		RebirthManager.buy_permanent_upgrade(id)
	)
	hbox.add_child(buy_btn)

	return panel

func update_perm_upgrade_cards() -> void:
	for child in cards_container.get_children():
		if not child.has_meta("perm_id"):
			continue
		var id: String = child.get_meta("perm_id")
		var cfg: Dictionary = RebirthManager.permanent_configs.get(id, {})
		var cur_lvl: int = RebirthManager.get_perm_level(id)
		var max_lvl: int = cfg.get("max_level", -1)
		var is_maxed: bool = (max_lvl > 0 and cur_lvl >= max_lvl)
		var cost := RebirthManager.get_perm_cost(id)
		var can_afford := CurrencyManager.can_afford_rebirth_points(cost)

		var title_lbl: Label = child.find_child("TitleLabel", true, false)
		if title_lbl:
			title_lbl.text = "%s  (LV. %s)" % [cfg.get("name", "Upgrade"), "MAX" if is_maxed else str(cur_lvl)]

		var buy_btn: Button = child.find_child("BuyButton", true, false)
		if buy_btn:
			if is_maxed:
				buy_btn.text = "MAXED"
				buy_btn.disabled = true
				buy_btn.modulate = Color(0.6, 0.6, 0.6)
			else:
				buy_btn.text = "+1 LVL\n🟣 %s RP" % cost.to_formatted_string()
				buy_btn.disabled = not can_afford
				buy_btn.modulate = Color(0.3, 1.0, 0.6) if can_afford else Color(0.85, 0.4, 0.4)

func _on_rebirth_button_pressed() -> void:
	AudioManager.play_sfx("click")
	if not RebirthManager.can_rebirth():
		return
	var pts := RebirthManager.calculate_pending_points()
	confirm_text.text = "Ascending will reset your Gold, Diamonds, Stage, and Standard Upgrades in exchange for +%s Rebirth Points.\n\nHighest Stage Cleared (%d) and Permanent Upgrades will be strictly preserved!\n\nAre you sure you want to ascend?" % [pts.to_formatted_string(), StageManager.highest_stage_cleared]
	confirm_overlay.visible = true

func _on_confirm_yes_pressed() -> void:
	AudioManager.play_sfx("rebirth")
	AudioManager.play_haptic(120)
	confirm_overlay.visible = false
	RebirthManager.perform_rebirth()

func _on_confirm_cancel_pressed() -> void:
	AudioManager.play_sfx("click")
	confirm_overlay.visible = false
