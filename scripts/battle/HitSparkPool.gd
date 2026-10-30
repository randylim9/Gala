class_name HitSparkPool
extends Node

## Object pool for HitSparks — eliminates per-hit instantiation overhead on mobile.

static var instance: HitSparkPool = null

const POOL_SIZE: int = 30
const SCENE: PackedScene = preload("res://scenes/effects/HitSparks.tscn")

var _pool: Array[HitSparks] = []

func _ready() -> void:
	instance = self
	for i in POOL_SIZE:
		var spark: HitSparks = SCENE.instantiate()
		spark.pool_owner = self   # back-reference so HitSparks can return itself
		add_child(spark)
		spark.visible = false
		spark.emitting = false
		_pool.append(spark)

## Acquire a spark from the pool, emit it at world_pos with given color and scale.
## Returns null if pool is exhausted (effect silently skipped).
func acquire(world_pos: Vector2, burst_color: Color, burst_scale: float) -> void:
	for spark in _pool:
		if not spark.active:
			spark.fire(world_pos, burst_color, burst_scale)
			return
	# Pool exhausted — skip (acceptable: only happens at extreme fire rates)

func release(spark: HitSparks) -> void:
	spark.visible = false
	spark.emitting = false
	spark.active = false
