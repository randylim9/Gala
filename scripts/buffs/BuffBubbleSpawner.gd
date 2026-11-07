class_name BuffBubbleSpawner
extends Node2D

## Manages periodic spawning of collectible buff bubbles during active gameplay.

signal bubble_spawned(bubble: BuffBubble)
signal bubble_collected(buff_id: String)
signal bubble_expired()

@export var bubble_scene: PackedScene = preload("res://scenes/collectibles/BuffBubble.tscn")
@export var spawn_interval: float = BuffData.DEFAULT_SPAWN_INTERVAL
@export var bubble_lifetime: float = BuffData.DEFAULT_BUBBLE_LIFETIME
@export var fall_speed: float = BuffData.DEFAULT_FALL_SPEED

@export var min_spawn_x: float = 80.0
@export var max_spawn_x: float = 900.0
@export var spawn_y: float = 185.0

var spawn_timer: float = 0.0
var active_bubble: BuffBubble = null
var battle_area_ref: Control = null

func _ready() -> void:
	spawn_timer = 0.0

func setup(p_battle_area: Control) -> void:
	battle_area_ref = p_battle_area

func _process(delta: float) -> void:
	if not is_gameplay_active():
		return

	# If a bubble is currently active on screen, do not advance spawn cycle
	if has_active_bubble():
		return

	spawn_timer += delta
	if spawn_timer >= spawn_interval:
		spawn_bubble()
		spawn_timer = 0.0

func is_gameplay_active() -> bool:
	if is_instance_valid(BuffManager) and BuffManager.is_gameplay_paused():
		return false
	if is_inside_tree() and get_tree().paused:
		return false
	if is_instance_valid(StageManager) and StageManager.is_stage_restarting:
		return false
	if is_instance_valid(battle_area_ref) and battle_area_ref.has_node("FailureOverlay"):
		var ov: CanvasItem = battle_area_ref.get_node("FailureOverlay")
		if ov and ov.visible:
			return false
	return true

func has_active_bubble() -> bool:
	return active_bubble != null and is_instance_valid(active_bubble) and active_bubble.is_active

func has_active_bubble_at_pos(global_pos: Vector2) -> bool:
	if not has_active_bubble():
		return false
	return active_bubble.get_global_rect().has_point(global_pos)

func spawn_bubble() -> BuffBubble:
	if has_active_bubble():
		return active_bubble

	var bubble: BuffBubble = null
	if bubble_scene:
		bubble = bubble_scene.instantiate()
	else:
		bubble = BuffBubble.new()

	var buff_id: String = BuffManager.roll_random_buff()
	bubble.setup_buff(buff_id)

	bubble.lifetime = bubble_lifetime
	bubble.fall_speed = fall_speed

	var rx := randf_range(min_spawn_x, max_spawn_x)
	bubble.position = Vector2(rx, spawn_y)
	bubble.initial_x = rx

	active_bubble = bubble

	# Connect signals
	bubble.collected.connect(_on_bubble_collected)
	bubble.expired.connect(_on_bubble_expired)

	if is_instance_valid(battle_area_ref):
		battle_area_ref.add_child(bubble)
	else:
		add_child(bubble)

	bubble_spawned.emit(bubble)
	return bubble

func _on_bubble_collected(_bubble: BuffBubble, buff_id: String) -> void:
	active_bubble = null
	# Reset timer so the next 5-minute cycle begins from 0
	spawn_timer = 0.0
	bubble_collected.emit(buff_id)

func _on_bubble_expired(_bubble: BuffBubble) -> void:
	active_bubble = null
	# Reset timer so the next 5-minute cycle begins from 0
	spawn_timer = 0.0
	bubble_expired.emit()

func force_spawn() -> BuffBubble:
	if has_active_bubble() and is_instance_valid(active_bubble):
		active_bubble.queue_free()
		active_bubble = null
	return spawn_bubble()
