class_name ProjectileController
extends Area2D

## Player projectile moving upward, inflicting damage with piercing and splash capabilities.
## Perf: uses _process (not _physics_process) for movement — no physics-server sync needed
## for a purely kinematic node. Homing enemy-search is throttled to avoid per-frame tree walks.

var damage: BigNumber = BigNumber.from_float(10.0)
var is_crit: bool = false
var speed: float = 1400.0
var direction: Vector2 = Vector2.UP
var pierce_remaining: int = 0
var is_explosive: bool = false
var homing_strength: float = 0.0

## Throttle homing scan: only search for a target every N seconds instead of every frame.
const HOMING_SCAN_INTERVAL: float = 0.08
var _homing_scan_timer: float = 0.0
var _homing_target: Area2D = null  # cached target between scans

func _ready() -> void:
	area_entered.connect(_on_area_entered)
	# _draw is called once by Godot after _ready automatically; no queue_redraw needed here.

func setup(p_damage: BigNumber, p_is_crit: bool, p_dir: Vector2, p_speed: float = 1400.0, p_pierce: int = 0, p_explosive: bool = false, p_homing: float = 0.0) -> void:
	damage = p_damage
	is_crit = p_is_crit
	direction = p_dir.normalized()
	speed = p_speed
	pierce_remaining = p_pierce
	is_explosive = p_explosive
	homing_strength = p_homing
	rotation = direction.angle() + PI / 2.0
	# Bullet visuals are fully determined by setup — mark dirty once and never again.
	queue_redraw()

func _process(delta: float) -> void:
	if homing_strength > 0.0:
		apply_heat_seeking(delta)

	global_position += direction * speed * delta

	# Despawn when out of bounds
	if global_position.y < -60.0 or global_position.y > 1500.0 or global_position.x < -100.0 or global_position.x > 1180.0:
		queue_free()

func apply_heat_seeking(delta: float) -> void:
	# Throttle: only re-scan the scene tree every HOMING_SCAN_INTERVAL seconds.
	# Between scans, steer toward the cached target (if still valid).
	_homing_scan_timer -= delta
	if _homing_scan_timer <= 0.0:
		_homing_scan_timer = HOMING_SCAN_INTERVAL
		_homing_target = _find_closest_enemy()

	var target := _homing_target
	if target == null or not is_instance_valid(target) or target.get("is_dead"):
		_homing_target = null
		return

	var target_dir := (target.global_position - global_position).normalized()
	var max_turn: float = homing_strength * delta
	var angle_diff: float = direction.angle_to(target_dir)
	direction = direction.rotated(clampf(angle_diff, -max_turn, max_turn)).normalized()
	rotation = direction.angle() + PI / 2.0

func _find_closest_enemy() -> Area2D:
	## Full scene-tree scan — called at most ~12× per second per bullet, not every frame.
	var enemies := get_tree().get_nodes_in_group("enemies")
	var closest: Area2D = null
	var min_dist: float = 650.0
	for node in enemies:
		if node is Area2D and is_instance_valid(node) and not node.get("is_dead"):
			if node.global_position.y < global_position.y + 80.0:
				var dist: float = global_position.distance_to(node.global_position)
				if dist < min_dist:
					min_dist = dist
					closest = node
	return closest

func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("enemies") and area.has_method("take_damage"):
		var actual_damage := damage
		if area.get("is_boss") == true:
			actual_damage = actual_damage.mul_float(UpgradeManager.get_boss_damage_multiplier())

		area.take_damage(actual_damage, is_crit)

		if is_explosive:
			trigger_explosion(area)

		if pierce_remaining > 0:
			pierce_remaining -= 1
		else:
			queue_free()

func trigger_explosion(hit_enemy: Area2D) -> void:
	var splash_radius: float = 140.0
	var splash_damage: BigNumber = damage.mul_float(0.35)
	var enemies := get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if enemy != hit_enemy and enemy is Area2D and is_instance_valid(enemy):
			if global_position.distance_to(enemy.global_position) <= splash_radius:
				if enemy.has_method("take_damage"):
					enemy.take_damage(splash_damage, false)

func _draw() -> void:
	var color_outer := Color(1.0, 0.85, 0.2, 0.4) if is_crit else (Color(1.0, 0.3, 0.8, 0.4) if is_explosive else Color(0.2, 0.8, 1.0, 0.4))
	var color_core := Color(1.0, 0.95, 0.5, 1.0) if is_crit else (Color(1.0, 0.6, 0.9, 1.0) if is_explosive else Color(0.8, 0.95, 1.0, 1.0))
	var width := 8.0 if (is_crit or pierce_remaining > 0) else 6.0
	var length := 32.0 if (is_crit or pierce_remaining > 0) else 24.0

	# Outer glow
	draw_rect(Rect2(-width, -length * 0.5, width * 2.0, length), color_outer, true)
	# Bright core
	draw_rect(Rect2(-width * 0.5, -length * 0.4, width, length * 0.8), color_core, true)
