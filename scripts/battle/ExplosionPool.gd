class_name ExplosionPool
extends Node

## Object pool for ExplosionEffect nodes.

static var instance: ExplosionPool = null

const POOL_SIZE: int = 12
const SCENE: PackedScene = preload("res://scenes/effects/ExplosionEffect.tscn")

var _pool: Array[ExplosionEffect] = []

func _ready() -> void:
	instance = self
	for i in POOL_SIZE:
		var expl: ExplosionEffect = SCENE.instantiate()
		expl.pool_owner = self
		add_child(expl)
		expl.visible = false
		expl.emitting = false
		_pool.append(expl)

func acquire(world_pos: Vector2, p_is_boss: bool) -> void:
	for expl in _pool:
		if not expl.active:
			expl.fire(world_pos, p_is_boss)
			return

func release(expl: ExplosionEffect) -> void:
	expl.visible = false
	expl.emitting = false
	expl.active = false
