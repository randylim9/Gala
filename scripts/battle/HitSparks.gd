class_name HitSparks
extends CPUParticles2D

## Poolable burst particles for bullet impacts.

var active: bool = false
var pool_owner = null  # HitSparkPool — typed as Variant to avoid circular dependency
var _life_timer: float = 0.0

func _ready() -> void:
	emitting = false
	visible = false
	active = false
	set_process(false)

func fire(world_pos: Vector2, burst_color: Color, burst_scale: float) -> void:
	global_position = world_pos
	color = burst_color
	scale_amount_min = 2.0 * burst_scale
	scale_amount_max = 4.5 * burst_scale
	_life_timer = lifetime + 0.05
	active = true
	visible = true
	emitting = true
	set_process(true)

## Legacy shim so tests and non-pooled callers can still call setup() directly.
func setup(burst_color: Color = Color(1.0, 0.9, 0.3), burst_scale: float = 1.0) -> void:
	color = burst_color
	scale_amount_min = 2.0 * burst_scale
	scale_amount_max = 4.5 * burst_scale
	if not active:
		active = true
		visible = true
		emitting = true
		_life_timer = lifetime + 0.05
		set_process(true)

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
