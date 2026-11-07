class_name PlayerController
extends Area2D

## Controls player horizontal movement, automatic shooting, and auto-targeting AI.

@export var min_x: float = 70.0
@export var max_x: float = 1010.0
@export var fixed_y: float = 1220.0

var is_dragging: bool = false
var drag_touch_index: int = -1
var target_x: float = 540.0

var shoot_timer: float = 0.0
var hit_flash_timer: float = 0.0

var projectile_scene: PackedScene = preload("res://scenes/battle/Projectile.tscn")
@onready var muzzle: Marker2D = $Muzzle

func _ready() -> void:
	global_position = Vector2(target_x, fixed_y)
	queue_redraw()

func on_hit() -> void:
	hit_flash_timer = 0.18
	queue_redraw()
	AudioManager.play_sfx("hit")
	AudioManager.play_haptic(45)

func _input(event: InputEvent) -> void:
	# Global release listener to prevent getting stuck if released outside battle area
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		is_dragging = false
	elif event is InputEventScreenTouch and not event.pressed:
		if event.index == drag_touch_index or drag_touch_index == -1:
			is_dragging = false
			drag_touch_index = -1

func _unhandled_input(event: InputEvent) -> void:
	handle_input_event(event)

func handle_input_event(event: InputEvent) -> void:
	# Touch input handling
	if event is InputEventScreenTouch:
		if event.pressed:
			# Only start drag if touch is in the battle area (y < 1344)
			if event.position.y < 1344.0:
				is_dragging = true
				drag_touch_index = event.index
				target_x = clampf(event.position.x, min_x, max_x)
		elif event.index == drag_touch_index or drag_touch_index == -1:
			is_dragging = false
			drag_touch_index = -1

	elif event is InputEventScreenDrag:
		if is_dragging and (drag_touch_index == -1 or event.index == drag_touch_index):
			target_x = clampf(event.position.x, min_x, max_x)

	# Mouse input fallback for testing in editor / desktop
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				if event.position.y < 1344.0:
					is_dragging = true
					target_x = clampf(event.position.x, min_x, max_x)
			else:
				is_dragging = false

	elif event is InputEventMouseMotion:
		if is_dragging:
			target_x = clampf(event.position.x, min_x, max_x)

func _physics_process(delta: float) -> void:
	if is_dragging:
		# Ultra-responsive, smooth direct tracking while dragging with finger/cursor
		var diff := target_x - global_position.x
		if abs(diff) < 2.0:
			global_position.x = target_x
		else:
			global_position.x = clampf(lerpf(global_position.x, target_x, clampf(delta * 32.0, 0.0, 1.0)), min_x, max_x)
	else:
		# Auto-targeting AI when enabled
		if GameManager.auto_targeting_enabled:
			update_auto_targeting()

		# Smooth horizontal movement toward target_x at configured player speed
		var speed: float = UpgradeManager.get_player_speed()
		var diff: float = target_x - global_position.x
		if abs(diff) > 2.0:
			var move_dist: float = sign(diff) * minf(abs(diff), speed * delta)
			global_position.x = clampf(global_position.x + move_dist, min_x, max_x)

	# Ensure fixed Y position is never modified
	global_position.y = fixed_y

	# Automatic shooting
	handle_shooting(delta)

	if hit_flash_timer > 0.0:
		hit_flash_timer -= delta
		if hit_flash_timer <= 0.0:
			queue_redraw()

func update_auto_targeting() -> void:
	var enemies := get_tree().get_nodes_in_group("enemies")
	if enemies.is_empty():
		return

	# Prioritize enemy closest to the bottom of the battle area (highest Y)
	var lowest_enemy: EnemyController = null
	var highest_y: float = -9999.0

	for node in enemies:
		if node is EnemyController and is_instance_valid(node) and not node.is_dead:
			if node.global_position.y > highest_y:
				highest_y = node.global_position.y
				lowest_enemy = node

	if lowest_enemy != null:
		target_x = clampf(lowest_enemy.global_position.x, min_x, max_x)

func handle_shooting(delta: float) -> void:
	shoot_timer -= delta
	var attack_speed: float = UpgradeManager.get_attack_speed()
	var fire_interval: float = 1.0 / maxf(0.1, attack_speed)

	if shoot_timer <= 0.0:
		fire_projectiles()
		shoot_timer = fire_interval

func fire_projectiles() -> void:
	if not projectile_scene or not get_parent():
		return

	var count: int = UpgradeManager.get_projectile_count()
	var damage: BigNumber = UpgradeManager.get_player_damage()
	var crit_chance: float = UpgradeManager.get_crit_chance()

	var is_super_crit_buff: bool = false
	var is_crit_buff: bool = false
	if Engine.has_singleton("BuffManager") or is_instance_valid(BuffManager):
		is_super_crit_buff = BuffManager.is_buff_active(BuffData.BUFF_GUARANTEED_SUPER_CRIT)
		is_crit_buff = BuffManager.is_buff_active(BuffData.BUFF_GUARANTEED_CRIT)

	var is_crit: bool = is_super_crit_buff or is_crit_buff or (randf() < crit_chance)
	var is_super_crit: bool = false

	if is_crit:
		damage = damage.mul_float(UpgradeManager.get_crit_multiplier())
		var super_crit_chance: float = UpgradeManager.get_super_crit_chance()
		if is_super_crit_buff or (super_crit_chance > 0.0 and randf() < super_crit_chance):
			is_super_crit = true
			damage = damage.mul_float(BalanceConfig.SUPER_CRIT_DAMAGE_MULTIPLIER)

	# Apply 2x Damage buff after critical/super-critical calculation
	if Engine.has_singleton("BuffManager") or is_instance_valid(BuffManager):
		if BuffManager.is_buff_active(BuffData.BUFF_DAMAGE_2X):
			damage = damage.mul_float(2.0)

	# Charge ultimate ability (exactly 1 increment per player firing action)
	if Engine.has_singleton("UltimateManager") or is_instance_valid(UltimateManager):
		UltimateManager.add_shot_charge()

	var spawn_pos: Vector2 = muzzle.global_position if muzzle else global_position

	# Calculate tight focused spread angles
	var spread_angle_step: float = deg_to_rad(2.5)
	var start_angle: float = -deg_to_rad(90.0) - (float(count - 1) * spread_angle_step * 0.5)
	var homing: float = UpgradeManager.get_homing_strength()

	# Rebirth Bullet Special Effects
	var frigid_lvl: int = UpgradeManager.get_frigid_level()
	var fractal_pct: float = UpgradeManager.get_fractal_percentage()
	var fracture_th: float = UpgradeManager.get_fracture_threshold()

	for i in range(count):
		var angle: float = start_angle + (float(i) * spread_angle_step)
		var dir := Vector2(cos(angle), sin(angle))
		
		var proj: ProjectileController = projectile_scene.instantiate()
		get_parent().add_child(proj)
		proj.global_position = spawn_pos + Vector2(float(i - (count - 1) / 2.0) * 5.0, 0)
		proj.setup(damage, is_crit, dir, 1400.0, UpgradeManager.get_pierce_count(), UpgradeManager.get_explosive_level() > 0, homing, frigid_lvl, fractal_pct, fracture_th, is_super_crit)

	AudioManager.play_sfx("shoot")

func _draw() -> void:
	# Sci-fi player ship: triangular dart with dual wings and cyan thruster
	var ship_points: PackedVector2Array = [
		Vector2(0, -32),
		Vector2(28, 24),
		Vector2(14, 16),
		Vector2(0, 24),
		Vector2(-14, 16),
		Vector2(-28, 24)
	]
	var ship_color := Color(0.1, 0.45, 0.85)
	var border_color := Color(0.3, 0.8, 1.0)

	draw_colored_polygon(ship_points, ship_color)
	draw_polyline(ship_points, border_color, 3.0)

	# Cockpit crystal
	var cockpit: PackedVector2Array = [
		Vector2(0, -18),
		Vector2(8, 0),
		Vector2(0, 6),
		Vector2(-8, 0)
	]
	draw_colored_polygon(cockpit, Color(0.8, 1.0, 1.0, 0.9))

	# Thruster flames
	var thruster_left: PackedVector2Array = [Vector2(-10, 22), Vector2(-6, 32), Vector2(-2, 22)]
	var thruster_right: PackedVector2Array = [Vector2(2, 22), Vector2(6, 32), Vector2(10, 22)]
	draw_colored_polygon(thruster_left, Color(0.0, 0.9, 1.0, 0.8))
	draw_colored_polygon(thruster_right, Color(0.0, 0.9, 1.0, 0.8))

	# Energy shield on hit
	if hit_flash_timer > 0.0:
		draw_circle(Vector2(0, 0), 38.0, Color(0.2, 0.8, 1.0, 0.45))
		draw_arc(Vector2(0, 0), 38.0, 0.0, TAU, 32, Color(0.5, 0.95, 1.0, 0.9), 3.0)
