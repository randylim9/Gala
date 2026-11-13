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
	else:
		rebirth_btn.text = "REQUIRES %s GOLD" % req.to_formatted_string()

var _bullet_effects_unlocked_cached: bool = false

func populate_perm_upgrade_cards() -> void:
	for child in cards_container.get_children():
		cards_container.remove_child(child)
		child.queue_free()

	# Section 1: Standard Permanent Ascension Upgrades
	for id in RebirthManager.permanent_configs.keys():
		var card := create_perm_card(id, false)
		cards_container.add_child(card)

	# Section 2: Bullet Special Effects Header
	var section_header := PanelContainer.new()
	section_header.name = "BulletEffectsHeader"
	section_header.custom_minimum_size = Vector2(0, 56)
	section_header.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var h_margin := MarginContainer.new()
	h_margin.add_theme_constant_override("margin_left", 8)
	h_margin.add_theme_constant_override("margin_top", 12)
	h_margin.add_theme_constant_override("margin_bottom", 6)
	section_header.add_child(h_margin)
	var h_lbl := Label.new()
	h_lbl.text = "🔫 BULLET SPECIAL EFFECTS"
	h_lbl.theme_type_variation = &"HeaderLabel"
	h_lbl.add_theme_color_override("font_color", UIStyle.RP)
	h_margin.add_child(h_lbl)
	cards_container.add_child(section_header)

	# Section 2 Body: Lock indicator OR Effect cards
	_bullet_effects_unlocked_cached = RebirthManager.is_bullet_effects_unlocked()
	if not _bullet_effects_unlocked_cached:
		cards_container.add_child(create_bullet_effects_lock_card())
	else:
		for id in RebirthManager.bullet_effect_configs.keys():
			var card := create_perm_card(id, true)
			cards_container.add_child(card)

	# Refund at the very end of the list (two-tap confirm)
	var refund := RefundButton.create("permanent")
	refund.refunded.connect(func(_m): update_perm_upgrade_cards())
	cards_container.add_child(refund)

func create_bullet_effects_lock_card() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "BulletEffectsLockCard"
	panel.custom_minimum_size = Vector2(0, 130)
	panel.theme_type_variation = &"GlassCard"
	panel.mouse_filter = Control.MOUSE_FILTER_PASS

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	hbox.add_theme_constant_override("separation", 16)
	margin.add_child(hbox)

	var lock_icon := Label.new()
	lock_icon.text = "🔒"
	lock_icon.add_theme_font_size_override("font_size", 42)
	lock_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lock_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hbox.add_child(lock_icon)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	vbox.size_flags_horizontal = SIZE_EXPAND_FILL
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 4)
	hbox.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text = "BULLET SPECIAL EFFECTS LOCKED"
	title_lbl.theme_type_variation = &"ValueLabel"
	title_lbl.theme_type_variation = &"ValueLabel"
	title_lbl.add_theme_color_override("font_color", UIStyle.GOLD)
	vbox.add_child(title_lbl)

	var req_lbl := Label.new()
	req_lbl.name = "ReqLabel"
	req_lbl.text = "Unlocks at 5 Rebirths"
	req_lbl.theme_type_variation = &"ValueLabel"
	req_lbl.add_theme_color_override("font_color", UIStyle.RED.lightened(0.15))
	vbox.add_child(req_lbl)

	var sub_lbl := Label.new()
	sub_lbl.name = "ProgressLabel"
	sub_lbl.text = "Current Rebirths: %d / %d completed" % [RebirthManager.rebirth_count, BalanceConfig.BULLET_EFFECTS_MIN_REBIRTHS]
	sub_lbl.theme_type_variation = &"CaptionLabel"
	vbox.add_child(sub_lbl)

	return panel

func create_perm_card(id: String, is_special: bool = false) -> PanelContainer:
	var cfg: Dictionary = RebirthManager.get_perm_config(id)
	var cur_lvl: int = RebirthManager.get_perm_level(id)
	var max_lvl: int = cfg.get("max_level", -1)
	var is_maxed: bool = (max_lvl > 0 and cur_lvl >= max_lvl)
	var cost := RebirthManager.get_perm_cost(id)
	var can_afford := CurrencyManager.can_afford_rebirth_points(cost)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 136 if is_special else 124)
	panel.theme_type_variation = &"HighlightCard" if is_special else &"GlassCard"
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.set_meta("perm_id", id)
	panel.set_meta("is_special", is_special)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	hbox.add_theme_constant_override("separation", 14)
	margin.add_child(hbox)

	# Icon
	var icon_box := PanelContainer.new()
	icon_box.mouse_filter = Control.MOUSE_FILTER_PASS
	icon_box.custom_minimum_size = Vector2(88, 88)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.theme_type_variation = &"HudChip"
	var icon_lbl := Label.new()
	icon_lbl.text = cfg.get("icon", "✨")
	icon_lbl.add_theme_font_size_override("font_size", 40)
	icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon_box.add_child(icon_lbl)
	hbox.add_child(icon_box)

	# Info
	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	vbox.size_flags_horizontal = SIZE_EXPAND_FILL
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 4)
	hbox.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.name = "TitleLabel"
	var lvl_str := "MAX LEVEL" if is_maxed else (str(cur_lvl) + ("/" + str(max_lvl) if max_lvl > 0 else ""))
	title_lbl.text = "%s  (LV. %s)" % [cfg.get("name", "Upgrade"), lvl_str]
	title_lbl.theme_type_variation = &"ValueLabel"
	vbox.add_child(title_lbl)

	var desc_lbl := Label.new()
	desc_lbl.name = "DescLabel"
	desc_lbl.text = cfg.get("desc", "")
	desc_lbl.theme_type_variation = &"CaptionLabel"
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(desc_lbl)

	# Detailed current/next effect readout for special bullet upgrades
	if is_special:
		var stats_lbl := Label.new()
		stats_lbl.name = "StatsLabel"
		stats_lbl.text = get_special_effect_readout(id, cur_lvl, max_lvl)
		stats_lbl.theme_type_variation = &"CaptionLabel"
		stats_lbl.add_theme_color_override("font_color", UIStyle.CYAN)
		vbox.add_child(stats_lbl)

	# Buy Button
	var buy_btn := Button.new()
	buy_btn.name = "BuyButton"
	buy_btn.custom_minimum_size = Vector2(240, 96)
	buy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy_btn.focus_mode = Control.FOCUS_NONE
	buy_btn.theme_type_variation = &"RebirthButton"
	buy_btn.add_theme_color_override("font_disabled_color", UIStyle.RED.lightened(0.2))
	buy_btn.add_theme_font_size_override("font_size", 24)

	if is_maxed:
		buy_btn.text = "MAX LEVEL" if is_special else "MAXED"
		buy_btn.disabled = true
	else:
		buy_btn.text = "+1 LVL\n🟣 %s RP" % cost.to_formatted_string()
		buy_btn.disabled = not can_afford

	buy_btn.pressed.connect(func():
		RebirthManager.buy_permanent_upgrade(id)
	)
	hbox.add_child(buy_btn)

	return panel

func get_special_effect_readout(id: String, cur_lvl: int, max_lvl: int) -> String:
	var cur_str := ""
	var next_str := ""
	match id:
		"frigid":
			if cur_lvl <= 0:
				cur_str = "Current: Inactive"
			else:
				cur_str = "Current: Freeze 3.0s, %.0f%% Slow" % (BalanceConfig.calculate_frigid_slow(cur_lvl) * 100.0)
			if max_lvl > 0 and cur_lvl >= max_lvl:
				next_str = "MAX LEVEL"
			else:
				next_str = "Next: %.0f%% Slow" % (BalanceConfig.calculate_frigid_slow(cur_lvl + 1) * 100.0)

		"fractal":
			if cur_lvl <= 0:
				cur_str = "Current: Inactive"
			else:
				cur_str = "Current: +%.1f%% Enemy HP" % (BalanceConfig.calculate_fractal_percentage(cur_lvl) * 100.0)
			if max_lvl > 0 and cur_lvl >= max_lvl:
				next_str = "MAX LEVEL"
			else:
				next_str = "Next: +%.1f%% Enemy HP" % (BalanceConfig.calculate_fractal_percentage(cur_lvl + 1) * 100.0)

		"fracture":
			if cur_lvl <= 0:
				cur_str = "Current: Inactive"
			else:
				cur_str = "Current: Execute <= %.0f%% Max HP" % (BalanceConfig.calculate_fracture_threshold(cur_lvl) * 100.0)
			if max_lvl > 0 and cur_lvl >= max_lvl:
				next_str = "MAX LEVEL"
			else:
				next_str = "Next: Execute <= %.0f%% Max HP" % (BalanceConfig.calculate_fracture_threshold(cur_lvl + 1) * 100.0)

	return "%s  |  %s" % [cur_str, next_str]

func update_perm_upgrade_cards() -> void:
	# If unlock state changed, rebuild cards container
	var unlocked_now := RebirthManager.is_bullet_effects_unlocked()
	if unlocked_now != _bullet_effects_unlocked_cached:
		populate_perm_upgrade_cards()
		return

	# If locked, update progress text on lock card
	if not unlocked_now:
		var lock_card: PanelContainer = cards_container.find_child("BulletEffectsLockCard", true, false)
		if lock_card:
			var prog_lbl: Label = lock_card.find_child("ProgressLabel", true, false)
			if prog_lbl:
				prog_lbl.text = "Current Rebirths: %d / %d completed" % [RebirthManager.rebirth_count, BalanceConfig.BULLET_EFFECTS_MIN_REBIRTHS]

	for child in cards_container.get_children():
		if not child.has_meta("perm_id"):
			continue
		var id: String = child.get_meta("perm_id")
		var is_special: bool = child.get_meta("is_special", false)
		var cfg := RebirthManager.get_perm_config(id)
		var cur_lvl: int = RebirthManager.get_perm_level(id)
		var max_lvl: int = cfg.get("max_level", -1)
		var is_maxed: bool = (max_lvl > 0 and cur_lvl >= max_lvl)
		var cost := RebirthManager.get_perm_cost(id)
		var can_afford := CurrencyManager.can_afford_rebirth_points(cost)

		var title_lbl: Label = child.find_child("TitleLabel", true, false)
		if title_lbl:
			var lvl_str := "MAX LEVEL" if is_maxed else (str(cur_lvl) + ("/" + str(max_lvl) if max_lvl > 0 else ""))
			title_lbl.text = "%s  (LV. %s)" % [cfg.get("name", "Upgrade"), lvl_str]

		if is_special:
			var stats_lbl: Label = child.find_child("StatsLabel", true, false)
			if stats_lbl:
				stats_lbl.text = get_special_effect_readout(id, cur_lvl, max_lvl)

		var buy_btn: Button = child.find_child("BuyButton", true, false)
		if buy_btn:
			if is_maxed:
				buy_btn.text = "MAX LEVEL" if is_special else "MAXED"
				buy_btn.disabled = true
			else:
				buy_btn.text = "+1 LVL\n🟣 %s RP" % cost.to_formatted_string()
				buy_btn.disabled = not can_afford

func _on_rebirth_button_pressed() -> void:
	AudioManager.play_sfx("popup")
	if not RebirthManager.can_rebirth():
		return
	var pts := RebirthManager.calculate_pending_points()
	confirm_text.text = "Ascending will reset your Gold, Diamonds, Stage, and Standard Upgrades in exchange for +%s Rebirth Points.\n\nHighest Stage Cleared (%d) and Permanent Upgrades will be strictly preserved!\n\nAre you sure you want to ascend?" % [pts.to_formatted_string(), StageManager.highest_stage_cleared]
	confirm_overlay.visible = true
	UIFx.popup_in(confirm_dialog)

func _on_confirm_yes_pressed() -> void:
	AudioManager.play_sfx("rebirth")
	AudioManager.play_haptic(120)
	confirm_overlay.visible = false
	RebirthManager.perform_rebirth()

func _on_confirm_cancel_pressed() -> void:
	AudioManager.play_sfx("click")
	confirm_overlay.visible = false
