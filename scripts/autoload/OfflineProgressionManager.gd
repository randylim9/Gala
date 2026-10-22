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

	# Timestamp safety guards
	if elapsed < 0.0:
		elapsed = 0.0 # Guard against manual clock rollback
	if elapsed < MIN_OFFLINE_SECONDS:
		return # Negligible offline duration

	var clamped_seconds: float = minf(elapsed, MAX_OFFLINE_SECONDS)
	pending_duration = clamped_seconds

	# Effective farming stage = highest stage reliably cleared (defaults to 1 if none cleared yet)
	pending_stage = maxi(1, StageManager.highest_stage_cleared)

	# Base gold per minute at effective farming stage (~46 enemies/min based on 1.3s spawn interval)
	var enemies_per_min: float = 46.0
	var base_enemy_gold := BalanceConfig.get_enemy_gold(pending_stage, false)
	var active_mult: float = UpgradeManager.get_gold_multiplier()
	var perm_offline_mult: float = RebirthManager.get_perm_offline_multiplier()
	var total_multiplier: float = active_mult * perm_offline_mult * BalanceConfig.OFFLINE_EFFICIENCY

	var gold_per_min := base_enemy_gold.mul_float(enemies_per_min * total_multiplier)
	var minutes_offline: float = clamped_seconds / 60.0
	pending_offline_gold = gold_per_min.mul_float(minutes_offline)

	pending_multiplier_str = "x%.2f (Active x%.2f • Starlight x%.2f • 85%% Idle Rate)" % [
		total_multiplier, active_mult, perm_offline_mult
	]

	# Prevent duplicate claims by updating saved timestamp immediately
	SaveManager.last_save_timestamp = now
	SaveManager.save_game()

	offline_earnings_ready.emit(pending_duration, pending_offline_gold, pending_stage, pending_multiplier_str)

func claim_offline_gold() -> void:
	if pending_offline_gold and pending_offline_gold.is_greater_than(BigNumber.zero()):
		CurrencyManager.add_gold(pending_offline_gold)
		pending_offline_gold = BigNumber.zero()
		SaveManager.save_game()
