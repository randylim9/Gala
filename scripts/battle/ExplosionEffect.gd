class_name ExplosionEffect
extends CPUParticles2D

## Poolable burst explosion for enemy defeats.

var active: bool = false
var pool_owner = null  # ExplosionPool — typed as Variant to avoid circular dependency
var _life_timer: float = 0.0

func _ready() -> void:
	emitting = false
	visible = false
	active = false
	set_process(false)

func fire(world_pos: Vector2, p_is_boss: bool) -> void:
	global_position = world_pos
	if p_is_boss:
		amount = 36
		lifetime = 0.55
		initial_velocity_min = 250.0
		initial_velocity_max = 500.0
		scale_amount_min = 4.0
		scale_amount_max = 9.0
		color = Color(1.0, 0.35, 0.1, 1.0)
	else:
		amount = 18
		lifetime = 0.35
		initial_velocity_min = 140.0
		initial_velocity_max = 280.0
		scale_amount_min = 3.0
		scale_amount_max = 6.0
		color = Color(1.0, 0.65, 0.2, 1.0)
	_life_timer = lifetime + 0.05
	active = true
	visible = true
	emitting = true
	set_process(true)

## Legacy shim for old non-pooled callers.
func setup(p_is_boss: bool = false) -> void:
	fire(global_position, p_is_boss)

func _process(delta: float) -> void:
	_life_timer -= delta
	if _life_timer <= 0.0:
		set_process(false)
		if pool_owner:
			pool_owner.release(self)
		else:
			visible = false
			emitting = false
			active = false
