class_name ProjectileController
extends Area2D

## Player projectile moving upward, inflicting damage on enemies.

var damage: BigNumber = BigNumber.from_float(10.0)
var is_crit: bool = false
var speed: float = 1400.0
var direction: Vector2 = Vector2.UP

func _ready() -> void:
	area_entered.connect(_on_area_entered)
	queue_redraw()

func setup(p_damage: BigNumber, p_is_crit: bool, p_dir: Vector2, p_speed: float = 1400.0) -> void:
	damage = p_damage
	is_crit = p_is_crit
	direction = p_dir.normalized()
	speed = p_speed
	rotation = direction.angle() + PI / 2.0
	queue_redraw()

func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta

	# Despawn when out of bounds
	if global_position.y < -60.0 or global_position.y > 1500.0 or global_position.x < -100.0 or global_position.x > 1180.0:
		queue_free()

func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("enemies") and area.has_method("take_damage"):
		area.take_damage(damage, is_crit)
		queue_free()

func _draw() -> void:
	var color_outer := Color(1.0, 0.85, 0.2, 0.4) if is_crit else Color(0.2, 0.8, 1.0, 0.4)
	var color_core := Color(1.0, 0.95, 0.5, 1.0) if is_crit else Color(0.8, 0.95, 1.0, 1.0)
	var width := 8.0 if is_crit else 6.0
	var length := 32.0 if is_crit else 24.0

	# Outer glow
	draw_rect(Rect2(-width, -length * 0.5, width * 2.0, length), color_outer, true)
	# Bright core
	draw_rect(Rect2(-width * 0.5, -length * 0.4, width, length * 0.8), color_core, true)
