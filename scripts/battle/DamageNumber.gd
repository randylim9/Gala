class_name DamageNumber
extends Node2D

## Floating text for damage numbers and gold/diamond rewards.

@onready var label: Label = $Label
var velocity: Vector2 = Vector2(0, -90)
var lifetime: float = 0.65
var elapsed: float = 0.0

func setup(text: String, color: Color = Color.WHITE, scale_factor: float = 1.0) -> void:
	if not is_node_ready():
		await ready
	label.text = text
	label.modulate = color
	scale = Vector2(scale_factor, scale_factor)
	# Randomize horizontal drift slightly
	velocity.x = randf_range(-35.0, 35.0)

func _process(delta: float) -> void:
	elapsed += delta
	position += velocity * delta
	velocity.y += 40.0 * delta # slight deceleration
	
	# Fade out near end of lifetime
	var alpha: float = clampf(1.0 - (elapsed / lifetime), 0.0, 1.0)
	modulate.a = alpha
	
	if elapsed >= lifetime:
		queue_free()
