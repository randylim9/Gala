class_name ExplosionEffect
extends CPUParticles2D

## Lightweight burst explosion for enemy defeats, with boss scaling and zero shader overhead.

func _ready() -> void:
	emitting = true
	var timer := get_tree().create_timer(lifetime + 0.05)
	timer.timeout.connect(queue_free)

func setup(is_boss: bool = false) -> void:
	if is_boss:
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
