class_name DamageNumberPool
extends Node

## Object pool for DamageNumber nodes — eliminates per-display instantiation overhead.

static var instance: DamageNumberPool = null

const POOL_SIZE: int = 40
const SCENE: PackedScene = preload("res://scenes/effects/DamageNumber.tscn")

var _pool: Array[DamageNumber] = []

func _ready() -> void:
	instance = self
	for i in POOL_SIZE:
		var num: DamageNumber = SCENE.instantiate()
		num.pool_owner = self
		add_child(num)
		num.visible = false
		_pool.append(num)

func acquire(world_pos: Vector2, text: String, color: Color, scale_factor: float) -> void:
	for num in _pool:
		if not num.active:
			num.fire(world_pos, text, color, scale_factor)
			return
	# Pool exhausted — skip

func release(num: DamageNumber) -> void:
	num.visible = false
	num.active = false
