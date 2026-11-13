class_name OfflineEarningsPopup
extends Control

## Modal dialog presenting idle income earned while offline with breakdown and claim button.

@onready var duration_label: Label = $Panel/Margin/VBox/DurationLabel
@onready var stage_label: Label = $Panel/Margin/VBox/StageLabel
@onready var gold_label: Label = $Panel/Margin/VBox/GoldRewardBox/Margin/HBox/GoldLabel
@onready var multiplier_label: Label = $Panel/Margin/VBox/MultiplierLabel
@onready var claim_button: Button = $Panel/Margin/VBox/ClaimButton

func _ready() -> void:
	claim_button.pressed.connect(_on_claim_pressed)
	OfflineProgressionManager.offline_earnings_ready.connect(_on_offline_earnings_ready)
	visible = false

func _on_offline_earnings_ready(duration_sec: float, gold: BigNumber, farm_stage: int, mult_text: String) -> void:
	display_earnings(duration_sec, gold, farm_stage, mult_text)

func display_earnings(duration_sec: float, gold: BigNumber, farm_stage: int, mult_text: String) -> void:
	var hours: int = int(duration_sec / 3600.0)
	var minutes: int = int(fmod(duration_sec, 3600.0) / 60.0)
	var time_str: String = ""
	if hours > 0:
		time_str = "%dh %dm" % [hours, minutes]
	else:
		time_str = "%d Minute%s" % [maxi(1, minutes), "" if maxi(1, minutes) == 1 else "s"]

	if duration_sec >= BalanceConfig.OFFLINE_DURATION_CAP_SECONDS:
		duration_label.text = "Offline for %s (Capped at 24h)" % time_str
	else:
		duration_label.text = "You were offline for %s" % time_str
	stage_label.text = "Automated Farming on Stage %d" % farm_stage
	gold_label.text = "+%s GOLD" % gold.to_formatted_string()
	multiplier_label.text = mult_text
	visible = true
	AudioManager.play_sfx("popup")
	UIFx.popup_in($Panel)

func _on_claim_pressed() -> void:
	AudioManager.play_sfx("claim")
	AudioManager.play_haptic(60)
	OfflineProgressionManager.claim_offline_gold()
	visible = false
