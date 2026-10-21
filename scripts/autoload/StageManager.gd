extends Node

## Handles stage progression, enemy kill counts, boss triggers, breaches, and restarts.

signal stage_started(stage_num: int, is_boss: bool)
signal stage_cleared(stage_num: int)
signal stage_failed(stage_num: int)
signal stage_progress_changed(defeated: int, required: int)

var current_stage: int = 1
var highest_stage_unlocked: int = 1
var highest_stage_cleared: int = 0

var enemies_defeated_in_stage: int = 0
var enemies_required_for_stage: int = BalanceConfig.BASE_ENEMIES_PER_STAGE

var is_boss_stage: bool = false
var is_stage_restarting: bool = false

func _ready() -> void:
	update_stage_properties()

func update_stage_properties() -> void:
	is_boss_stage = (current_stage % BalanceConfig.BOSS_STAGE_INTERVAL == 0)
	enemies_required_for_stage = 1 if is_boss_stage else BalanceConfig.BASE_ENEMIES_PER_STAGE
	enemies_defeated_in_stage = 0

func start_stage(stage_num: int) -> void:
	current_stage = stage_num
	is_stage_restarting = false
	update_stage_properties()
	stage_started.emit(current_stage, is_boss_stage)
	stage_progress_changed.emit(enemies_defeated_in_stage, enemies_required_for_stage)

func on_enemy_defeated() -> void:
	if is_stage_restarting:
		return

	enemies_defeated_in_stage += 1
	stage_progress_changed.emit(enemies_defeated_in_stage, enemies_required_for_stage)

	if enemies_defeated_in_stage >= enemies_required_for_stage:
		advance_stage()

func advance_stage() -> void:
	stage_cleared.emit(current_stage)

	# If the player is farming an earlier stage (< highest_stage_unlocked), let them stay on this stage!
	if current_stage < highest_stage_unlocked:
		# Restart wave for continuous farming on this stage
		enemies_defeated_in_stage = 0
		stage_progress_changed.emit(0, enemies_required_for_stage)
		start_stage(current_stage)
	else:
		# Normal forward progression: unlock and advance to next stage
		highest_stage_cleared = maxi(highest_stage_cleared, current_stage)
		highest_stage_unlocked = maxi(highest_stage_unlocked, current_stage + 1)
		start_stage(current_stage + 1)

func on_enemy_breached() -> void:
	if is_stage_restarting:
		return

	is_stage_restarting = true
	stage_failed.emit(current_stage)

	enemies_defeated_in_stage = 0
	stage_progress_changed.emit(enemies_defeated_in_stage, enemies_required_for_stage)

	# Restart current stage after short delay for failure feedback
	get_tree().create_timer(1.2).timeout.connect(func():
		start_stage(current_stage)
	)

func select_stage(stage_num: int) -> bool:
	if stage_num < 1 or stage_num > highest_stage_unlocked:
		return false
	start_stage(stage_num)
	return true

func reset_for_rebirth() -> void:
	current_stage = 1
	highest_stage_unlocked = 1
	enemies_defeated_in_stage = 0
	is_stage_restarting = false
	update_stage_properties()
	start_stage(1)
