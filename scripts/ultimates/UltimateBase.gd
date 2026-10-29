class_name UltimateBase
extends Node2D

const BigNumber = preload("res://scripts/main/systems/BigNumber.gd")

## Base class for modular ultimate abilities.
## Defines standard lifecycle methods, DPS snapshotting, duration, and cleanup.

signal activated()
signal finished()

@export var ability_id: String = "base_ultimate"
@export var duration: float = 10.0

var elapsed_time: float = 0.0
var is_active: bool = false
var dps_snapshot: BigNumber = BigNumber.zero()

func activate(p_dps_snapshot: BigNumber) -> void:
	dps_snapshot = p_dps_snapshot
	elapsed_time = 0.0
	is_active = true
	activated.emit()

func _process(delta: float) -> void:
	if not is_active:
		return
	elapsed_time += delta
	update_ability(delta)
	if elapsed_time >= duration:
		finish()

func update_ability(_delta: float) -> void:
	pass

func finish() -> void:
	if not is_active:
		return
	is_active = false
	finished.emit()
	cleanup()
	queue_free()

func cleanup() -> void:
	pass
