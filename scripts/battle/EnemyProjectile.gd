class_name EnemyProjectile
extends Area2D

## Enemy/Boss projectile moving downward towards player defense line.

var speed: float = 520.0
var direction: Vector2 = Vector2.DOWN

func _ready() -> void:
	area_entered.connect(_on_area_entered)
	queue_redraw()

func setup(p_dir: Vector2, p_speed: float = 520.0) -> void:
	direction = p_dir.normalized()
	speed = p_speed
	rotation = direction.angle() - PI / 2.0
	queue_redraw()

func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta

	# Despawn when out of battle area
	if global_position.y > 1360.0 or global_position.y < -100.0 or global_position.x < -100.0 or global_position.x > 1180.0:
		queue_free()

func _on_area_entered(area: Area2D) -> void:
	if area is PlayerController or area.name == "Player":
		if area.has_method("on_hit"):
			area.on_hit()
		queue_free()

func _draw() -> void:
	# Menacing crimson energy sphere
	draw_circle(Vector2.ZERO, 10.0, Color(1.0, 0.15, 0.25, 0.5))
	draw_circle(Vector2.ZERO, 6.0, Color(1.0, 0.8, 0.3, 1.0))
