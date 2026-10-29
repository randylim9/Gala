class_name RayBeamUltimate
extends "res://scripts/ultimates/UltimateBase.gd"

## Ultimate 1: Ray Beam
## Unleashes a massive vertical ray beam of width = 25% screen width from the player ship upward.
## Follows player horizontally for 10 seconds, dealing 10x Player DPS every 0.1s to all enemies in the beam.

@onready var area: Area2D = $Area2D
@onready var collision_shape: CollisionShape2D = $Area2D/CollisionShape2D

var beam_width: float = 270.0 # Will dynamically set to 25% of viewport width
var beam_height: float = 1800.0
var tick_interval: float = BalanceConfig.RAY_BEAM_TICK_INTERVAL
var tick_timer: float = 0.0
var damage_per_tick: BigNumber = BigNumber.zero()
var anim_phase: float = 0.0

func _ready() -> void:
	ability_id = "ray_beam"
	duration = BalanceConfig.RAY_BEAM_DURATION
	var vp_w: float = get_viewport_rect().size.x
	if vp_w > 100.0:
		beam_width = vp_w * BalanceConfig.RAY_BEAM_WIDTH_RATIO
	else:
		beam_width = 1080.0 * BalanceConfig.RAY_BEAM_WIDTH_RATIO

	_setup_collision()

func _setup_collision() -> void:
	if not collision_shape:
		return
	var rect_shape := RectangleShape2D.new()
	rect_shape.size = Vector2(beam_width, beam_height)
	collision_shape.shape = rect_shape
	# Center of rectangle is halfway up the beam (extends upward from player)
	collision_shape.position = Vector2(0.0, -beam_height * 0.5)

func activate(p_dps_snapshot: BigNumber) -> void:
	super.activate(p_dps_snapshot)
	damage_per_tick = dps_snapshot.mul_float(BalanceConfig.RAY_BEAM_DAMAGE_MULT)
	tick_timer = 0.0
	_update_position_to_player()
	# First tick immediately upon activation
	_apply_beam_tick()
	AudioManager.play_sfx("explosion")
	AudioManager.play_haptic(80)

func update_ability(delta: float) -> void:
	_update_position_to_player()
	anim_phase += delta * 12.0

	tick_timer += delta
	while tick_timer >= BalanceConfig.RAY_BEAM_TICK_INTERVAL:
		tick_timer -= BalanceConfig.RAY_BEAM_TICK_INTERVAL
		_apply_beam_tick()

	queue_redraw()

func _update_position_to_player() -> void:
	var player := _find_player()
	if player and is_instance_valid(player):
		global_position.x = player.global_position.x
		global_position.y = player.global_position.y - 20.0

func _find_player() -> Node2D:
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and is_instance_valid(players[0]):
		return players[0] as Node2D
	# Fallback search
	var main := get_tree().root.find_child("Main", true, false)
	if main and "battle_area" in main and main.battle_area:
		return main.battle_area.player_instance
	return null

func _apply_beam_tick() -> void:
	if not area or not is_instance_valid(area):
		return

	var targets: Array[EnemyController] = []
	var overlapping := area.get_overlapping_areas()
	for target in overlapping:
		if not is_instance_valid(target) or not target.is_in_group("enemies"):
			continue
		var enemy := target as EnemyController
		if enemy and not enemy.is_dead and not targets.has(enemy):
			targets.append(enemy)

	# Geometric fallback if PhysicsServer hasn't flushed overlaps yet this frame
	var beam_rect := Rect2(global_position.x - beam_width * 0.5, global_position.y - beam_height, beam_width, beam_height)
	var tree := get_tree()
	if tree:
		for enemy_node in tree.get_nodes_in_group("enemies"):
			var enemy := enemy_node as EnemyController
			if enemy and is_instance_valid(enemy) and not enemy.is_dead and not targets.has(enemy):
				if beam_rect.has_point(enemy.global_position):
					targets.append(enemy)

	for enemy in targets:
		if is_instance_valid(enemy) and not enemy.is_dead:
			enemy.take_damage(damage_per_tick, false)

func cleanup() -> void:
	if area and is_instance_valid(area):
		area.set_deferred("monitoring", false)

func _draw() -> void:
	if not is_active:
		return

	var half_w := beam_width * 0.5
	var pulse := sin(anim_phase) * 6.0
	var current_w := half_w + pulse

	# Outer energetic plasma glow (translucent cyan/blue)
	var outer_color := Color(0.1, 0.6, 1.0, 0.35)
	draw_rect(Rect2(-current_w, -beam_height, current_w * 2.0, beam_height), outer_color, true)

	# Inner focused laser beam (bright cyan)
	var mid_w := current_w * 0.6
	var mid_color := Color(0.4, 0.9, 1.0, 0.7)
	draw_rect(Rect2(-mid_w, -beam_height, mid_w * 2.0, beam_height), mid_color, true)

	# Super-bright pure white core
	var core_w := current_w * 0.25
	draw_rect(Rect2(-core_w, -beam_height, core_w * 2.0, beam_height), Color(1.0, 1.0, 1.0, 0.95), true)

	# Side energy containment rails
	draw_line(Vector2(-current_w, 0), Vector2(-current_w, -beam_height), Color(0.7, 0.95, 1.0, 0.9), 3.0)
	draw_line(Vector2(current_w, 0), Vector2(current_w, -beam_height), Color(0.7, 0.95, 1.0, 0.9), 3.0)
