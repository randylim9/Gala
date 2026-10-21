class_name BattleMenu
extends Control

## Battle info menu showing live currencies, stage selection controls, and combat attributes.

@onready var gold_label: Label = $Margin/VBox/CurrencyHBox/GoldBox/Margin/HBox/GoldLabel
@onready var diamond_label: Label = $Margin/VBox/CurrencyHBox/DiamondBox/Margin/HBox/DiamondLabel

@onready var prev_stage_btn: Button = $Margin/VBox/StageSelectHBox/PrevStageBtn
@onready var next_stage_btn: Button = $Margin/VBox/StageSelectHBox/NextStageBtn
@onready var current_stage_label: Label = $Margin/VBox/StageSelectHBox/StageNumLabel

@onready var stat_damage_label: Label = $Margin/VBox/StatsGrid/DamageVal
@onready var stat_speed_label: Label = $Margin/VBox/StatsGrid/SpeedVal
@onready var stat_crit_label: Label = $Margin/VBox/StatsGrid/CritVal
@onready var stat_gold_label: Label = $Margin/VBox/StatsGrid/GoldVal

func _ready() -> void:
	CurrencyManager.gold_changed.connect(_on_gold_changed)
	CurrencyManager.diamonds_changed.connect(_on_diamonds_changed)
	StageManager.stage_started.connect(_on_stage_changed)
	StageManager.stage_cleared.connect(_on_stage_cleared)
	UpgradeManager.stats_updated.connect(update_stats_display)

	prev_stage_btn.pressed.connect(_on_prev_stage_pressed)
	next_stage_btn.pressed.connect(_on_next_stage_pressed)

	_on_gold_changed(CurrencyManager.gold)
	_on_diamonds_changed(CurrencyManager.diamonds)
	update_stage_nav()
	update_stats_display()

func _on_gold_changed(new_gold: BigNumber) -> void:
	if gold_label and new_gold:
		gold_label.text = new_gold.to_formatted_string()

func _on_diamonds_changed(new_diamonds: BigNumber) -> void:
	if diamond_label and new_diamonds:
		diamond_label.text = new_diamonds.to_formatted_string()

func _on_stage_changed(_stage_num: int, _is_boss: bool) -> void:
	update_stage_nav()

func _on_stage_cleared(_stage_num: int) -> void:
	update_stage_nav()

func update_stage_nav() -> void:
	if not current_stage_label:
		return
	var cur := StageManager.current_stage
	var max_unlocked := StageManager.highest_stage_unlocked

	current_stage_label.text = "STAGE %d" % cur
	prev_stage_btn.disabled = (cur <= 1)
	next_stage_btn.disabled = (cur >= max_unlocked)

func _on_prev_stage_pressed() -> void:
	if StageManager.current_stage > 1:
		StageManager.select_stage(StageManager.current_stage - 1)

func _on_next_stage_pressed() -> void:
	if StageManager.current_stage < StageManager.highest_stage_unlocked:
		StageManager.select_stage(StageManager.current_stage + 1)

func update_stats_display() -> void:
	if not stat_damage_label:
		return
	stat_damage_label.text = UpgradeManager.get_player_damage().to_formatted_string()
	stat_speed_label.text = "%.1f/s" % UpgradeManager.get_attack_speed()
	stat_crit_label.text = "%.0f%% (x%.1f)" % [UpgradeManager.get_crit_chance() * 100.0, UpgradeManager.get_crit_multiplier()]
	stat_gold_label.text = "x%.2f" % UpgradeManager.get_gold_multiplier()
