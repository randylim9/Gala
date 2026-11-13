class_name BattleMenu
extends Control

## Battle info menu showing live currencies, stage selection controls, and combat attributes.

@onready var gold_label: Label = $Margin/VBox/CurrencyHBox/GoldBox/Margin/HBox/GoldLabel
@onready var diamond_label: Label = $Margin/VBox/CurrencyHBox/DiamondBox/Margin/HBox/DiamondLabel

@onready var prev_stage_btn: Button = $Margin/VBox/StageSelectHBox/PrevStageBtn
@onready var next_stage_btn: Button = $Margin/VBox/StageSelectHBox/NextStageBtn
@onready var stage_num_btn: Button = $Margin/VBox/StageSelectHBox/StageNumBtn

@onready var stat_damage_label: Label = $Margin/VBox/StatsGrid/DamageVal
@onready var stat_speed_label: Label = $Margin/VBox/StatsGrid/SpeedVal
@onready var stat_crit_label: Label = $Margin/VBox/StatsGrid/CritVal
@onready var stat_gold_label: Label = $Margin/VBox/StatsGrid/GoldVal
@onready var stat_ult_charge_label: Label = $Margin/VBox/StatsGrid/UltChargeVal

var stage_popup_scene: PackedScene = preload("res://scenes/ui/StageSelectionPopup.tscn")
var stage_popup_instance: StageSelectionPopup = null

func _ready() -> void:
	CurrencyManager.gold_changed.connect(_on_gold_changed)
	CurrencyManager.diamonds_changed.connect(_on_diamonds_changed)
	StageManager.stage_started.connect(_on_stage_changed)
	StageManager.stage_cleared.connect(_on_stage_cleared)
	UpgradeManager.stats_updated.connect(update_stats_display)

	prev_stage_btn.pressed.connect(_on_prev_stage_pressed)
	next_stage_btn.pressed.connect(_on_next_stage_pressed)
	stage_num_btn.pressed.connect(_on_stage_num_pressed)

	_on_gold_changed(CurrencyManager.gold)
	_on_diamonds_changed(CurrencyManager.diamonds)
	update_stage_nav()
	update_stats_display()

func _on_stage_num_pressed() -> void:
	AudioManager.play_sfx("popup")
	if stage_popup_instance == null:
		stage_popup_instance = stage_popup_scene.instantiate()
		get_tree().root.add_child(stage_popup_instance)
	stage_popup_instance.open()

var _last_gold: BigNumber = null
var _last_diamonds: BigNumber = null

func _on_gold_changed(new_gold: BigNumber) -> void:
	if gold_label and new_gold:
		gold_label.text = new_gold.to_formatted_string()
		# Little bounce on gains so income feels rewarding (throttled inside UIFx.pop)
		if _last_gold and new_gold.is_greater_than(_last_gold):
			UIFx.pop(gold_label, 0.06)
		_last_gold = new_gold.copy()

func _on_diamonds_changed(new_diamonds: BigNumber) -> void:
	if diamond_label and new_diamonds:
		diamond_label.text = new_diamonds.to_formatted_string()
		if _last_diamonds and new_diamonds.is_greater_than(_last_diamonds):
			UIFx.pop(diamond_label, 0.12)
		_last_diamonds = new_diamonds.copy()

func _on_stage_changed(_stage_num: int, _is_boss: bool) -> void:
	update_stage_nav()

func _on_stage_cleared(_stage_num: int) -> void:
	update_stage_nav()

func update_stage_nav() -> void:
	if not stage_num_btn:
		return
	var cur := StageManager.current_stage
	var max_unlocked := StageManager.highest_stage_unlocked
	var is_boss: bool = (cur % BalanceConfig.BOSS_STAGE_INTERVAL == 0)

	if is_boss:
		stage_num_btn.text = "👑 BOSS STG %d 🗺" % cur
		stage_num_btn.theme_type_variation = &"DangerButton"
	else:
		stage_num_btn.text = "STAGE %d 🗺" % cur
		stage_num_btn.theme_type_variation = &"PrimaryButton"

	prev_stage_btn.disabled = (cur <= 1)
	next_stage_btn.disabled = (cur >= max_unlocked)

func _on_prev_stage_pressed() -> void:
	AudioManager.play_sfx("click")
	if StageManager.current_stage > 1:
		StageManager.select_stage(StageManager.current_stage - 1)

func _on_next_stage_pressed() -> void:
	AudioManager.play_sfx("click")
	if StageManager.current_stage < StageManager.highest_stage_unlocked:
		StageManager.select_stage(StageManager.current_stage + 1)

func update_stats_display() -> void:
	if not stat_damage_label:
		return
	stat_damage_label.text = UpgradeManager.get_player_damage().to_formatted_string()
	if UpgradeManager.is_attack_speed_capped():
		stat_speed_label.text = "%.1f/s (MAX)" % UpgradeManager.get_attack_speed()
	else:
		stat_speed_label.text = "%.1f/s" % UpgradeManager.get_attack_speed()

	var sc_chance: float = UpgradeManager.get_super_crit_chance()
	if sc_chance > 0.0:
		stat_crit_label.text = "%.0f%% (x%.1f) +%.0f%%SC" % [UpgradeManager.get_crit_chance() * 100.0, UpgradeManager.get_crit_multiplier(), sc_chance * 100.0]
	else:
		stat_crit_label.text = "%.0f%% (x%.1f)" % [UpgradeManager.get_crit_chance() * 100.0, UpgradeManager.get_crit_multiplier()]
	stat_gold_label.text = "x%.2f" % UpgradeManager.get_gold_multiplier()

	if stat_ult_charge_label:
		var ult_mult := UpgradeManager.get_ultimate_charge_multiplier()
		stat_ult_charge_label.text = "x%.2f" % ult_mult
		stat_ult_charge_label.add_theme_color_override("font_color", UIStyle.GOLD if ult_mult > 1.0 else UIStyle.RP)
