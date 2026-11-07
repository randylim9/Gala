class_name EnemyController
extends Area2D

## Base enemy and boss controller handling movement, health, damage, and rewards.

signal defeated(enemy: EnemyController)
signal breached(enemy: EnemyController)
signal boss_health_changed(current: BigNumber, max_hp: BigNumber)
signal boss_defeated_event(gold: BigNumber, diamonds: int)

@export var is_boss: bool = false

var health: BigNumber = BigNumber.from_float(25.0)
var max_health: BigNumber = BigNumber.from_float(25.0)
var gold_reward: BigNumber = BigNumber.from_float(5.0)
var diamond_chance: float = 0.03
var diamond_amount: int = 1
var speed: float = 175.0

var breach_y: float = 1320.0
var flash_timer: float = 0.0
var attack_timer: float = 1.5
var is_dead: bool = false

# --- Frigid Special Effect Status ---
var original_speed: float = 175.0
var freeze_timer: float = 0.0
var is_frozen: bool = false
var is_slowed: bool = false
var has_been_frozen: bool = false
var frigid_slow_percentage: float = 0.0

# --- Accumulated damage display ---
# Instead of one floating number per hit, damage is summed over a short window
# and shown as a single number, greatly reducing node churn at high fire-rates.
var pending_damage: BigNumber = BigNumber.zero()
var pending_is_crit: bool = false      # true if any hit in the window was a crit
var damage_display_timer: float = 0.0
const DAMAGE_DISPLAY_INTERVAL: float = 0.18  # seconds between damage number flushes

var _last_draw_state: int = -1  # 0=normal, 1=flash, 2=frozen, 3=slowed

@onready var health_bar: ProgressBar = $HealthBar
@onready var health_label: Label = $HealthBar/Label

var damage_number_scene: PackedScene = preload("res://scenes/effects/DamageNumber.tscn")
var enemy_projectile_scene: PackedScene = preload("res://scenes/battle/EnemyProjectile.tscn")
var explosion_scene: PackedScene = preload("res://scenes/effects/ExplosionEffect.tscn")

func _ready() -> void:
	add_to_group("enemies")
	queue_redraw()
	# Health display is intentionally NOT called here.
	# _ready() fires during add_child(), before setup() assigns the real stage-scaled
	# health values — calling it here would paint the default 25 HP on the bar.
	# setup() always runs immediately after add_child() and calls update_health_display()
	# itself once max_health and health are correctly set.

func setup(stage: int, p_is_boss: bool = false) -> void:
	is_dead = false
	if not is_in_group("enemies"):
		add_to_group("enemies")
	monitoring = true
	monitorable = true

	is_boss = p_is_boss
	max_health = BalanceConfig.get_enemy_health(stage, is_boss)
	health = max_health.copy()
	gold_reward = BalanceConfig.get_enemy_gold(stage, is_boss)
	
	if is_boss:
		speed = BalanceConfig.BASE_ENEMY_SPEED * 0.55
		diamond_chance = BalanceConfig.BOSS_DIAMOND_DROP_CHANCE
		diamond_amount = BalanceConfig.BOSS_DIAMOND_AMOUNT
		scale = Vector2(1.8, 1.8)
	else:
		speed = BalanceConfig.BASE_ENEMY_SPEED * randf_range(0.9, 1.15)
		diamond_chance = BalanceConfig.BASE_DIAMOND_DROP_CHANCE
		diamond_amount = BalanceConfig.BOSS_DIAMOND_AMOUNT
		scale = Vector2(1.0, 1.0)

	original_speed = speed

	# Reset Frigid status
	freeze_timer = 0.0
	is_frozen = false
	is_slowed = false
	has_been_frozen = false
	frigid_slow_percentage = 0.0

	update_health_display()
	queue_redraw()

func apply_frigid(level: int) -> void:
	# Bosses are immune to freeze and slow
	if is_dead or level <= 0 or is_boss:
		return

	# Calculate permanent slow percentage: min(level * 3%, 67%)
	var slow_pct: float = BalanceConfig.calculate_frigid_slow(level)
	frigid_slow_percentage = maxf(frigid_slow_percentage, slow_pct)
	is_slowed = true

	# Each enemy can only be frozen ONCE in its lifetime to prevent perma-freeze
	if not has_been_frozen:
		has_been_frozen = true
		freeze_timer = BalanceConfig.FRIGID_FREEZE_DURATION
		is_frozen = true
		speed = 0.0
	elif not is_frozen:
		speed = original_speed * (1.0 - frigid_slow_percentage)

	_maybe_redraw()

func _is_health_depleted() -> bool:
	if health == null or health.is_zero() or health.is_negative() or health.is_less_equal(BigNumber.zero()):
		return true
	if health.exponent < 0:
		return true
	if health.exponent < 3 and health.to_float() < 0.05:
		return true
	return false

func _physics_process(delta: float) -> void:
	if is_dead:
		return

	if _is_health_depleted():
		die()
		return

	# Frigid Freeze and Slow processing
	if is_frozen:
		freeze_timer -= delta
		speed = 0.0
		if freeze_timer <= 0.0:
			is_frozen = false
			freeze_timer = 0.0
			speed = original_speed * (1.0 - frigid_slow_percentage)
			_maybe_redraw()
	elif is_slowed:
		speed = original_speed * (1.0 - frigid_slow_percentage)

	global_position.y += speed * delta

	# Boss attack cycle (paused while frozen)
	if is_boss and not is_frozen and global_position.y > 40.0:
		attack_timer -= delta
		if attack_timer <= 0.0:
			fire_boss_attack()
			attack_timer = 2.2

	# Breach check
	if global_position.y >= breach_y:
		is_dead = true
		breached.emit(self)
		StageManager.on_enemy_breached()
		queue_free()
		return

	if flash_timer > 0.0:
		flash_timer -= delta
		if flash_timer <= 0.0:
			_maybe_redraw()

	# Flush accumulated damage number on interval
	if damage_display_timer > 0.0:
		damage_display_timer -= delta
		if damage_display_timer <= 0.0:
			_flush_damage_number()

func fire_boss_attack() -> void:
	if not enemy_projectile_scene or not get_parent():
		return

	var spread_angles := [-0.28, 0.0, 0.28]
	for ang in spread_angles:
		var p: EnemyProjectile = enemy_projectile_scene.instantiate()
		p.global_position = global_position + Vector2(0, 35)
		get_parent().add_child(p)
		var dir := Vector2.DOWN.rotated(ang)
		p.setup(dir, 480.0)

func take_damage(amount: BigNumber, is_crit: bool = false, is_super_crit: bool = false) -> void:
	if is_dead:
		return

	health = health.sub(amount)

	# Check zero/negative HP immediately and clamp
	if _is_health_depleted():
		health = BigNumber.zero()
		update_health_display()
		if is_boss:
			boss_health_changed.emit(health, max_health)
		die()
		return

	flash_timer = 0.08
	_maybe_redraw()
	update_health_display()

	# Audio feedback
	AudioManager.play_sfx("crit" if (is_crit or is_super_crit) else "hit")

	# Visual hit sparks — pooled version eliminates per-hit instantiation overhead.
	if HitSparkPool.instance:
		var spark_color := Color(1.0, 0.15, 0.3) if is_super_crit else (Color(1.0, 0.45, 0.2) if is_crit else Color(1.0, 0.9, 0.3))
		var spark_scale := 1.7 if is_super_crit else (1.35 if is_crit else 1.0)
		HitSparkPool.instance.acquire(global_position, spark_color, spark_scale)

	if is_boss:
		boss_health_changed.emit(health, max_health)

	# Accumulate damage for deferred display instead of spawning one node per hit
	pending_damage = pending_damage.add(amount)
	if is_super_crit or is_crit:
		pending_is_crit = true
	if damage_display_timer <= 0.0:
		damage_display_timer = DAMAGE_DISPLAY_INTERVAL

func _flush_damage_number() -> void:
	## Emit the accumulated damage total as a single floating label, then reset.
	if pending_damage.is_zero():
		return
	spawn_damage_number(
		pending_damage.to_formatted_string(),
		Color(1.0, 0.4, 0.2) if pending_is_crit else Color.WHITE,
		1.25 if pending_is_crit else 1.0
	)
	pending_damage = BigNumber.zero()
	pending_is_crit = false

func die() -> void:
	if is_dead:
		return
	is_dead = true
	health = BigNumber.zero()

	# Immediately unregister from enemies group and disable collisions so no additional hits occur
	remove_from_group("enemies")
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)

	# Audio and explosion feedback
	AudioManager.play_sfx("boss" if is_boss else "explosion")
	AudioManager.play_haptic(75 if is_boss else 35)

	# Pooled explosion — avoids instantiation overhead on mobile
	if ExplosionPool.instance:
		ExplosionPool.instance.acquire(global_position, is_boss)
	elif explosion_scene and get_parent():
		var expl: ExplosionEffect = explosion_scene.instantiate()
		expl.global_position = global_position
		get_parent().add_child(expl)
		expl.setup(is_boss)

	# Calculate gold multiplier
	var final_gold := gold_reward.mul_float(UpgradeManager.get_gold_multiplier())
	if Engine.has_singleton("BuffManager") or is_instance_valid(BuffManager):
		if BuffManager.is_buff_active(BuffData.BUFF_GOLD_2X):
			final_gold = final_gold.mul_float(2.0)
	CurrencyManager.add_gold(final_gold, global_position)
	AudioManager.play_sfx("coin")
	spawn_damage_number("+" + final_gold.to_formatted_string() + "G", Color(1.0, 0.85, 0.2), 1.15)

	# Diamond drop check
	var rolled_chance: float = UpgradeManager.get_diamond_chance() if not is_boss else diamond_chance
	var dia_dropped: int = 0
	if randf() < rolled_chance:
		dia_dropped = diamond_amount
		if Engine.has_singleton("BuffManager") or is_instance_valid(BuffManager):
			if BuffManager.is_buff_active(BuffData.BUFF_DIAMOND_2X):
				dia_dropped *= 2
		var dia_bn := BigNumber.from_int(dia_dropped)
		CurrencyManager.add_diamonds(dia_bn, global_position + Vector2(0, -30))
		spawn_damage_number("+" + str(dia_dropped) + " Dia", Color(0.3, 0.9, 1.0), 1.3)

	if is_boss:
		boss_defeated_event.emit(final_gold, dia_dropped)

	defeated.emit(self)
	StageManager.on_enemy_defeated()
	queue_free()

func update_health_display() -> void:
	if not health_bar:
		return

	if max_health.is_zero() or _is_health_depleted():
		health_bar.value = 0
		if health_label:
			health_label.text = "0"
		return

	var ratio: float = 0.0
	if health.is_greater_than(BigNumber.zero()):
		# If exponent matches or differs slightly, calculate direct ratio
		var exp_diff := max_health.exponent - health.exponent
		if exp_diff == 0:
			ratio = clampf(health.mantissa / max_health.mantissa, 0.0, 1.0)
		elif exp_diff > 0 and exp_diff <= 3:
			ratio = clampf((health.mantissa / pow(10.0, exp_diff)) / max_health.mantissa, 0.0, 1.0)
		elif exp_diff < 0:
			ratio = 1.0

	health_bar.value = ratio * 100.0
	if health_label:
		health_label.text = health.clamp_zero().to_formatted_string()

func spawn_damage_number(text: String, color: Color, scale_fact: float) -> void:
	# Pooled path — avoids instantiation overhead on mobile
	if DamageNumberPool.instance:
		var offset := Vector2(randf_range(-20, 20), randf_range(-30, 0))
		DamageNumberPool.instance.acquire(global_position + offset, text, color, scale_fact)
		return
	# Fallback if pool not ready (e.g. in tests)
	if not damage_number_scene or not get_parent():
		return
	var num: DamageNumber = damage_number_scene.instantiate()
	num.global_position = global_position + Vector2(randf_range(-20, 20), randf_range(-30, 0))
	get_parent().add_child(num)
	num.setup(text, color, scale_fact)

func _maybe_redraw() -> void:
	var new_state: int
	if flash_timer > 0.0:
		new_state = 1
	elif is_frozen:
		new_state = 2
	elif is_slowed:
		new_state = 3
	else:
		new_state = 0
	if new_state != _last_draw_state:
		_last_draw_state = new_state
		queue_redraw()

func _draw() -> void:
	var is_flashing := flash_timer > 0.0
	var body_color: Color
	var inner_color: Color

	if is_flashing:
		body_color = Color.WHITE
		inner_color = Color.WHITE
	elif is_frozen:
		body_color = Color(0.45, 0.88, 1.0) # icy cyan frost
		inner_color = Color(0.12, 0.25, 0.5) # deep frost blue
	elif is_slowed:
		body_color = Color(0.55, 0.65, 0.95) if is_boss else Color(0.6, 0.72, 1.0) # frosted tint
		inner_color = Color(0.25, 0.1, 0.3) if is_boss else Color(0.22, 0.2, 0.42)
	else:
		body_color = Color(0.85, 0.15, 0.3) if is_boss else Color(0.9, 0.25, 0.45)
		inner_color = Color(0.4, 0.05, 0.15) if is_boss else Color(0.5, 0.1, 0.25)

	if is_boss:
		# Draw intimidating boss hexagon / dreadnought
		var points: PackedVector2Array = [
			Vector2(0, 45),
			Vector2(-45, 15),
			Vector2(-35, -45),
			Vector2(0, -25),
			Vector2(35, -45),
			Vector2(45, 15)
		]
		draw_colored_polygon(points, inner_color)
		draw_polyline(points, body_color, 4.0)
		# Core glow
		draw_circle(Vector2(0, 0), 12.0, Color(1.0, 0.8, 0.2) if (not is_flashing and not is_frozen) else (Color(0.7, 0.95, 1.0) if is_frozen else Color.WHITE))
	else:
		# Triangle / stealth fighter
		var points: PackedVector2Array = [
			Vector2(0, 26),
			Vector2(-24, -22),
			Vector2(0, -12),
			Vector2(24, -22)
		]
		draw_colored_polygon(points, inner_color)
		draw_polyline(points, body_color, 3.0)

	# Frost overlay / Ice ring while frozen
	if is_frozen:
		var radius := 54.0 if is_boss else 30.0
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, Color(0.6, 0.95, 1.0, 0.9), 2.5)
		draw_line(Vector2(0, -radius - 4), Vector2(0, radius + 4), Color(0.8, 1.0, 1.0, 0.7), 1.5)
		draw_line(Vector2(-radius - 4, 0), Vector2(radius + 4, 0), Color(0.8, 1.0, 1.0, 0.7), 1.5)
