extends Node

## Calculates idle income earned while the game was closed, respecting duration caps and active multipliers.

signal offline_earnings_ready(duration_seconds: float, gold_earned: BigNumber, farm_stage: int, multiplier_desc: String)

const MIN_OFFLINE_SECONDS: float = 30.0
const MAX_OFFLINE_SECONDS: float = BalanceConfig.OFFLINE_DURATION_CAP_SECONDS # 24 hours (86,400s)

var pending_offline_gold: BigNumber = BigNumber.zero()
var pending_duration: float = 0.0
var pending_stage: int = 1
var pending_multiplier_str: String = ""

func _ready() -> void:
	# Give systems a frame to load saved data before checking offline progress
	get_tree().create_timer(0.1).timeout.connect(check_offline_progression)

func check_offline_progression() -> void:
	var now := int(Time.get_unix_time_from_system())
	var last_time := SaveManager.last_save_timestamp

	if last_time <= 0:
		SaveManager.last_save_timestamp = now
		return

	var elapsed: float = float(now - last_time)

	# Timestamp safety guard: prevent negative time
	if elapsed < 0.0:
		elapsed = 0.0

	var earnings := calculate_offline_earnings(elapsed)
	if earnings["duration"] <= 0.0:
		SaveManager.last_save_timestamp = now
		return

	pending_duration = earnings["duration"]
	pending_stage = earnings["stage"]
	pending_offline_gold = earnings["gold"]
	pending_multiplier_str = earnings["multiplier_str"]

	# Prevent duplicate claims by updating saved timestamp immediately
	SaveManager.last_save_timestamp = now
	SaveManager.save_game()

	offline_earnings_ready.emit(pending_duration, pending_offline_gold, pending_stage, pending_multiplier_str)

func calculate_offline_earnings(elapsed: float, stage: int = -1) -> Dictionary:
	var safe_elapsed: float = maxf(0.0, elapsed)
	var effective_seconds: float = minf(safe_elapsed, MAX_OFFLINE_SECONDS)
	if safe_elapsed < MIN_OFFLINE_SECONDS or effective_seconds <= 0.0:
		return {
			"duration": 0.0,
			"capped": false,
			"gold": BigNumber.zero(),
			"stage": 1,
			"multiplier_str": ""
		}

	var eff_stage: int = stage if stage > 0 else maxi(1, StageManager.highest_stage_cleared)
	var enemies_per_min: float = 46.0
	var base_enemy_gold := BalanceConfig.get_enemy_gold(eff_stage, false)
	var active_mult: float = UpgradeManager.get_gold_multiplier()
	var perm_offline_mult: float = RebirthManager.get_perm_offline_multiplier()
	var total_multiplier: float = active_mult * perm_offline_mult * BalanceConfig.OFFLINE_EFFICIENCY

	var gold_per_min := base_enemy_gold.mul_float(enemies_per_min * total_multiplier)
	var minutes_offline: float = effective_seconds / 60.0
	var gold := gold_per_min.mul_float(minutes_offline)

	var mult_text := "x%.2f (Active x%.2f • Starlight x%.2f • 85%% Idle Rate)" % [
		total_multiplier, active_mult, perm_offline_mult
	]
	if safe_elapsed > MAX_OFFLINE_SECONDS:
		mult_text += " • Capped at 24h"

	return {
		"duration": effective_seconds,
		"capped": safe_elapsed > MAX_OFFLINE_SECONDS,
		"gold": gold,
		"stage": eff_stage,
		"multiplier_str": mult_text
	}

func claim_offline_gold() -> void:
	if pending_offline_gold and pending_offline_gold.is_greater_than(BigNumber.zero()):
		CurrencyManager.add_gold(pending_offline_gold)
		pending_offline_gold = BigNumber.zero()
		SaveManager.save_game()
