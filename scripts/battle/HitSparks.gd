class_name HitSparks
extends CPUParticles2D

## Lightweight burst particles for bullet impacts, optimized for low-end mobile devices.

func _ready() -> void:
	emitting = true
	var timer := get_tree().create_timer(lifetime + 0.05)
	timer.timeout.connect(queue_free)

func setup(burst_color: Color = Color(1.0, 0.9, 0.3), burst_scale: float = 1.0) -> void:
	color = burst_color
	scale_amount_min = 2.0 * burst_scale
	scale_amount_max = 4.5 * burst_scale
