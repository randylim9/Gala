class_name DamageNumber
extends Node2D

## Poolable floating text for damage numbers and rewards.

@onready var label: Label = $Label

var active: bool = false
var pool_owner = null  # DamageNumberPool — typed as Variant to avoid circular dependency
var velocity: Vector2 = Vector2.ZERO
var _elapsed: float = 0.0
var _lifetime: float = 0.65

func _ready() -> void:
	visible = false
	active = false
	set_process(false)

func fire(world_pos: Vector2, text: String, color: Color, scale_factor: float) -> void:
	global_position = world_pos
	label.text = text
	label.modulate = color
	scale = Vector2(scale_factor, scale_factor)
	modulate.a = 1.0
	velocity = Vector2(randf_range(-35.0, 35.0), -90.0)
	_elapsed = 0.0
	active = true
	visible = true
	set_process(true)

## Legacy setup() compatibility shim used by non-pooled callers (gold/diamond labels during die()).
## In the pooled path, fire() is called directly by DamageNumberPool.
func setup(text: String, color: Color = Color.WHITE, scale_factor: float = 1.0) -> void:
	fire(global_position, text, color, scale_factor)

func _process(delta: float) -> void:
	_elapsed += delta
	position += velocity * delta
	velocity.y += 40.0 * delta
	modulate.a = clampf(1.0 - (_elapsed / _lifetime), 0.0, 1.0)
	if _elapsed >= _lifetime:
		set_process(false)
		if pool_owner:
			pool_owner.release(self)
		else:
			visible = false
			active = false
