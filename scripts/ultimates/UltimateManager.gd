class_name UltimateManagerClass
extends Node

const BigNumber = preload("res://scripts/main/systems/BigNumber.gd")
const UltimateBaseScript = preload("res://scripts/ultimates/UltimateBase.gd")

## Central autoload manager for the Modular Ultimate Ability System.
## Handles charge accumulation from player shots, activation lifecycle,
## state transitions, and ability instantiation.

signal charge_changed(new_charge: float)
signal ultimate_ready()
signal ultimate_activated(ability_id: String)
signal ultimate_finished(ability_id: String)

var charge_percent: float = 0.0
var shots_required: int = BalanceConfig.ULTIMATE_SHOTS_REQUIRED
var current_ultimate_id: String = "ray_beam"
var active_ultimate_instance: Node2D = null

var ultimate_registry: Dictionary = {
	"ray_beam": preload("res://scenes/ultimates/RayBeam.tscn")
}

func add_shot_charge() -> void:
	# Do not accumulate charge while ability is active or already at 100%
	if is_ultimate_active() or is_ready():
		return

	var mult: float = 1.0
	if Engine.has_singleton("UpgradeManager") or is_instance_valid(UpgradeManager):
		mult = UpgradeManager.get_ultimate_charge_multiplier()

	var increment: float = (100.0 / float(maxi(1, shots_required))) * mult
	set_charge(charge_percent + increment)

func set_charge(val: float) -> void:
	var old_ready := is_ready()
	charge_percent = clampf(val, 0.0, 100.0)
	charge_changed.emit(charge_percent)

	if not old_ready and is_ready():
		ultimate_ready.emit()
		AudioManager.play_sfx("ult_ready")

func get_charge() -> float:
	return charge_percent

func is_ready() -> bool:
	return charge_percent >= 100.0

func can_activate() -> bool:
	return is_ready() and not is_ultimate_active()

func is_ultimate_active() -> bool:
	return active_ultimate_instance != null and is_instance_valid(active_ultimate_instance) and active_ultimate_instance.is_active

func activate_ultimate() -> bool:
	if not is_ready() or is_ultimate_active():
		return false

	if not ultimate_registry.has(current_ultimate_id):
		push_error("Ultimate not found in registry: " + current_ultimate_id)
		return false

	var scene: PackedScene = ultimate_registry[current_ultimate_id]
	if not scene:
		return false

	# Reset charge to 0 upon activation
	set_charge(0.0)

	# Snapshot Player DPS
	var dps_snapshot: BigNumber = BigNumber.from_float(10.0)
	if Engine.has_singleton("UpgradeManager") or is_instance_valid(UpgradeManager):
		dps_snapshot = UpgradeManager.calculate_player_dps()

	# Instantiate and spawn into the battle scene
	var ult = scene.instantiate()
	active_ultimate_instance = ult

	var spawn_parent: Node = _find_spawn_parent()
	if spawn_parent:
		spawn_parent.add_child(ult)
	else:
		get_tree().root.add_child(ult)

	ult.activate(dps_snapshot)
	ult.finished.connect(_on_ultimate_finished)

	ultimate_activated.emit(current_ultimate_id)
	return true

func _find_spawn_parent() -> Node:
	# Prefer adding to entities container in battle area so it moves and shakes with battle
	var main := get_tree().root.find_child("Main", true, false)
	if main and "battle_area" in main and main.battle_area:
		if main.battle_area.entities_container:
			return main.battle_area.entities_container
		return main.battle_area
	var battle := get_tree().root.find_child("BattleArea", true, false)
	if battle:
		if "entities_container" in battle and battle.entities_container:
			return battle.entities_container
		return battle
	return null

func _on_ultimate_finished() -> void:
	var finished_id := current_ultimate_id
	active_ultimate_instance = null
	ultimate_finished.emit(finished_id)

func cancel_active_ultimate() -> void:
	if is_ultimate_active():
		active_ultimate_instance.finish()
	active_ultimate_instance = null
