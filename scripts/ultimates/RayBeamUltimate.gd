class_name RayBeamUltimate
extends "res://scripts/ultimates/UltimateBase.gd"

## Ultimate 1: Ray Beam
## Unleashes a massive vertical ray beam of width = 25% screen width from the player ship's barrel upward.
## Follows player horizontally for 10 seconds, dealing 10x Player DPS every 0.1s to all enemies in the beam.

@onready var area: Area2D = $Area2D
@onready var collision_shape: CollisionShape2D = $Area2D/CollisionShape2D

var beam_width: float = 270.0 # Will dynamically set to 25% of viewport width
var beam_height: float = 1800.0
var tick_interval: float = BalanceConfig.RAY_BEAM_TICK_INTERVAL
var tick_timer: float = 0.0
var damage_per_tick: BigNumber = BigNumber.zero()
var anim_phase: float = 0.0

const FLARE_HEIGHT: float = 170.0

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
	# Center of rectangle is halfway up the beam (extends upward from player's barrel)
	collision_shape.position = Vector2(0.0, -beam_height * 0.5)

func activate(p_dps_snapshot: BigNumber) -> void:
	super.activate(p_dps_snapshot)
	damage_per_tick = dps_snapshot.mul_float(BalanceConfig.RAY_BEAM_DAMAGE_MULT)
	tick_timer = 0.0
	_update_position_to_player()
	# First tick immediately upon activation
	_apply_beam_tick()
	AudioManager.play_sfx("ult_fire")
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
		var muzzle: Node2D = player.get_node_or_null("Muzzle")
		if muzzle and is_instance_valid(muzzle):
			global_position = muzzle.global_position
		else:
			global_position.x = player.global_position.x
			global_position.y = player.global_position.y - 34.0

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

## Constructs a smooth flared beam polygon curving from barrel nozzle at (0, 0) up into the full column.
func _build_beam_polygon(w: float, base_w: float, flare_h: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var samples := 24

	# 1. Top-left to transition point
	points.append(Vector2(-w, -beam_height))
	points.append(Vector2(-w, -flare_h))

	# 2. Left curved flare from -flare_h down to barrel (y = 0)
	for i in range(samples, -1, -1):
		var t := float(i) / float(samples)
		var curve_factor: float = 1.0 - pow(1.0 - t, 2.2)
		var cur_w: float = lerpf(base_w, w, curve_factor)
		var y: float = -t * flare_h
		points.append(Vector2(-cur_w, y))

	# 3. Base cap at barrel nozzle (slight rounded contour)
	points.append(Vector2(-base_w * 0.7, 4.0))
	points.append(Vector2(0.0, 6.0))
	points.append(Vector2(base_w * 0.7, 4.0))

	# 4. Right curved flare from barrel (y = 0) up to -flare_h
	for i in range(0, samples + 1):
		var t := float(i) / float(samples)
		var curve_factor: float = 1.0 - pow(1.0 - t, 2.2)
		var cur_w: float = lerpf(base_w, w, curve_factor)
		var y: float = -t * flare_h
		points.append(Vector2(cur_w, y))

	# 5. Right transition to top-right
	points.append(Vector2(w, -beam_height))

	return points

## Constructs the side containment rail polyline following the curved flare from the barrel upward.
func _build_rail_polyline(side_sign: float, w: float, base_w: float, flare_h: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var samples := 24

	# From barrel nozzle (y = 0) curving up to -flare_h
	for i in range(0, samples + 1):
		var t := float(i) / float(samples)
		var curve_factor: float = 1.0 - pow(1.0 - t, 2.2)
		var cur_w: float = lerpf(base_w, w, curve_factor)
		var y: float = -t * flare_h
		points.append(Vector2(side_sign * cur_w, y))

	# Straight vertical line up to top of screen
	points.append(Vector2(side_sign * w, -beam_height))
	return points

func _draw() -> void:
	if not is_active:
		return

	var half_w: float = beam_width * 0.5
	var pulse: float = sin(anim_phase) * 6.0
	var current_w: float = half_w + pulse
	var flare_h: float = FLARE_HEIGHT

	var outer_base_w: float = 16.0 + sin(anim_phase * 1.5) * 2.0
	var mid_base_w: float = 10.0 + sin(anim_phase * 1.5) * 1.2
	var core_base_w: float = 4.5 + sin(anim_phase * 1.5) * 0.6

	# 1. Outer energetic plasma glow (translucent cyan/blue) with curved base
	var outer_color := Color(0.1, 0.6, 1.0, 0.36)
	var outer_poly := _build_beam_polygon(current_w, outer_base_w, flare_h)
	draw_colored_polygon(outer_poly, outer_color)

	# 2. Inner focused laser beam (bright cyan) with curved base
	var mid_w: float = current_w * 0.62
	var mid_color := Color(0.35, 0.88, 1.0, 0.72)
	var mid_poly := _build_beam_polygon(mid_w, mid_base_w, flare_h * 0.95)
	draw_colored_polygon(mid_poly, mid_color)

	# 3. Super-bright pure white core with curved base
	var core_w: float = current_w * 0.28
	var core_poly := _build_beam_polygon(core_w, core_base_w, flare_h * 0.90)
	draw_colored_polygon(core_poly, Color(1.0, 1.0, 1.0, 0.95))

	# 4. Side energy containment rails flowing down into the barrel
	var rail_color := Color(0.7, 0.95, 1.0, 0.92)
	draw_polyline(_build_rail_polyline(-1.0, current_w, outer_base_w, flare_h), rail_color, 3.2, true)
	draw_polyline(_build_rail_polyline(1.0, current_w, outer_base_w, flare_h), rail_color, 3.2, true)

	# Secondary inner rail highlights
	var inner_rail_color := Color(0.85, 0.98, 1.0, 0.55)
	draw_polyline(_build_rail_polyline(-1.0, mid_w, mid_base_w, flare_h * 0.95), inner_rail_color, 1.8, true)
	draw_polyline(_build_rail_polyline(1.0, mid_w, mid_base_w, flare_h * 0.95), inner_rail_color, 1.8, true)

	# 5. Upward energetic plasma shockwaves pulsing from the barrel
	for arc_i in range(3):
		var arc_offset: float = fmod(anim_phase * 35.0 + float(arc_i) * 55.0, flare_h * 0.75)
		var arc_y: float = -12.0 - arc_offset
		var t: float = clampf(-arc_y / flare_h, 0.0, 1.0)
		var arc_w: float = lerpf(mid_base_w, mid_w, 1.0 - pow(1.0 - t, 2.2)) * 0.85
		var arc_alpha: float = (1.0 - (arc_offset / (flare_h * 0.75))) * 0.65
		draw_line(Vector2(-arc_w, arc_y), Vector2(arc_w, arc_y), Color(1.0, 1.0, 1.0, arc_alpha), 2.5)

	# 6. Glowing muzzle eruption flare directly at the barrel tip (Vector2.ZERO)
	var muzzle_flare_rad: float = 24.0 + pulse * 0.5
	draw_circle(Vector2.ZERO, muzzle_flare_rad * 1.35, Color(0.1, 0.6, 1.0, 0.42))
	draw_circle(Vector2.ZERO, muzzle_flare_rad * 0.85, Color(0.4, 0.9, 1.0, 0.75))
	draw_circle(Vector2.ZERO, muzzle_flare_rad * 0.42, Color(1.0, 1.0, 1.0, 0.98))
	draw_arc(Vector2.ZERO, muzzle_flare_rad * 1.0, 0.0, TAU, 32, Color(0.8, 0.96, 1.0, 0.85), 2.5)
