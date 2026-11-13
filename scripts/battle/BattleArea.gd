class_name BattleArea
extends Control

## Battle Area managing spawner, active entities, stage progression feedback, and auto-aim toggle.

@onready var stage_label: Label = $TopBar/StageInfoContainer/StageLabel
@onready var progress_bar: ProgressBar = $TopBar/StageInfoContainer/ProgressBar
@onready var progress_label: Label = $TopBar/StageInfoContainer/ProgressBar/ProgressLabel
@onready var auto_button: Button = $TopBar/ButtonsColumn/AutoButton
@onready var speed_up_button: Button = $TopBar/ButtonsColumn/SpeedUpButton
@onready var debug_bubble_btn: Button = $TopBar/DebugBubbleBtn
@onready var toast_notification: PanelContainer = $ToastNotification
@onready var toast_label: Label = $ToastNotification/ToastLabel

var toast_timer: float = 0.0
const TOAST_DURATION: float = 2.2
@onready var entities_container: Node2D = $EntitiesContainer
@onready var failure_overlay: ColorRect = $FailureOverlay
@onready var failure_label: Label = $FailureOverlay/FailureLabel

@onready var boss_hud: VBoxContainer = $BossHud
@onready var boss_health_bar: ProgressBar = $BossHud/BossHealthBar
@onready var boss_hp_label: Label = $BossHud/BossHealthBar/BossHpLabel
@onready var boss_victory_banner: PanelContainer = $BossVictoryBanner
@onready var boss_reward_label: Label = $BossVictoryBanner/VBox/RewardLabel

var enemy_scene: PackedScene = preload("res://scenes/battle/Enemy.tscn")
var player_scene: PackedScene = preload("res://scenes/battle/Player.tscn")

var player_instance: PlayerController = null
var spawn_timer: float = 0.0
var spawn_interval: float = BalanceConfig.SPAWN_WINDOW_SECONDS / float(BalanceConfig.MIN_ENEMIES_PER_STAGE)
var enemies_spawned_in_wave: int = 0

var shake_intensity: float = 0.0
var original_entities_pos: Vector2 = Vector2.ZERO
@onready var active_buff_display: ActiveBuffDisplay = $ActiveBuffDisplay
@onready var buff_border_glow: BuffBorderGlow = $BuffBorderGlow
var buff_bubble_spawner: BuffBubbleSpawner = null
var buff_notification_scene: PackedScene = preload("res://scenes/ui/BuffNotification.tscn")

func _ready() -> void:
	# Connect stage signals
	StageManager.stage_started.connect(_on_stage_started)
	StageManager.stage_cleared.connect(_on_stage_cleared)
	StageManager.stage_failed.connect(_on_stage_failed)
	StageManager.stage_progress_changed.connect(_on_stage_progress_changed)
	# Connect top toggle buttons
	auto_button.toggled.connect(_on_auto_button_toggled)
	speed_up_button.toggled.connect(_on_speed_up_button_toggled)
	debug_bubble_btn.pressed.connect(_on_debug_bubble_pressed)
	# Dev-only shortcut: hidden in exported release builds.
	debug_bubble_btn.visible = OS.is_debug_build()
	GameManager.auto_targeting_toggled.connect(_on_auto_targeting_toggled_by_manager)
	GameManager.speed_up_toggled.connect(_on_speed_up_toggled_by_manager)

	# Setup player
	setup_player()
	original_entities_pos = entities_container.position

	# Initialise effect object pools
	var hsp := HitSparkPool.new()
	hsp.name = "HitSparkPool"
	entities_container.add_child(hsp)

	var dnp := DamageNumberPool.new()
	dnp.name = "DamageNumberPool"
	entities_container.add_child(dnp)

	var exp := ExplosionPool.new()
	exp.name = "ExplosionPool"
	entities_container.add_child(exp)

	# Start initial stage
	StageManager.start_stage(StageManager.current_stage)
	update_auto_button_visuals()
	update_speed_up_button_visuals()

	# Setup buff bubble spawner
	buff_bubble_spawner = BuffBubbleSpawner.new()
	buff_bubble_spawner.name = "BuffBubbleSpawner"
	buff_bubble_spawner.setup(self)
	add_child(buff_bubble_spawner)
	buff_bubble_spawner.bubble_collected.connect(_on_buff_bubble_collected)

func setup_player() -> void:
	if player_instance == null:
		player_instance = player_scene.instantiate()
		entities_container.add_child(player_instance)
		player_instance.global_position = Vector2(540, 1220)

func _process(delta: float) -> void:
	# Screen shake update
	if shake_intensity > 0.0:
		shake_intensity = maxf(0.0, shake_intensity - delta * 35.0)
		entities_container.position = original_entities_pos + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake_intensity
	else:
		entities_container.position = original_entities_pos

	# Toast auto-dismiss
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0:
			toast_notification.visible = false

	if StageManager.is_stage_restarting:
		return

	# Handle enemy spawning
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		try_spawn_enemy()
		spawn_timer = spawn_interval

func trigger_shake(intensity: float) -> void:
	shake_intensity = maxf(shake_intensity, intensity)

func try_spawn_enemy() -> void:
	if StageManager.is_stage_restarting:
		return

	var is_boss := StageManager.is_boss_stage
	var required := StageManager.enemies_required_for_stage

	if is_boss:
		# Only spawn one boss
		if enemies_spawned_in_wave == 0:
			spawn_enemy(true)
			enemies_spawned_in_wave += 1
	else:
		# Spawn one enemy at a time continuously
		if enemies_spawned_in_wave < required:
			spawn_enemy(false)
			enemies_spawned_in_wave += 1

func spawn_enemy(is_boss: bool) -> void:
	var enemy: EnemyController = enemy_scene.instantiate()
	enemy.global_position = Vector2(540, -50) if is_boss else Vector2(randf_range(120.0, 960.0), -40.0)
	entities_container.add_child(enemy)

	# setup() MUST run before the boss HUD is initialised so that enemy.health
	# and enemy.max_health already hold the stage-scaled values when we pass
	# them to _on_boss_health_changed().
	enemy.setup(StageManager.current_stage, is_boss)

	if is_boss:
		enemy.boss_health_changed.connect(_on_boss_health_changed)
		enemy.boss_defeated_event.connect(_on_boss_defeated_event)
		boss_hud.visible = true
		_on_boss_health_changed(enemy.health, enemy.max_health)  # now uses real HP
		trigger_shake(15.0)
		AudioManager.play_sfx("boss")
		AudioManager.play_haptic(80)

func clear_all_enemies_and_projectiles() -> void:
	for child in entities_container.get_children():
		# Skip pool nodes themselves — they persist across stages
		if child is HitSparkPool or child is DamageNumberPool or child is ExplosionPool:
			continue
		if child is EnemyController or child is ProjectileController or child is DamageNumber or child is EnemyProjectile or child is CPUParticles2D:
			child.queue_free()

func _on_stage_started(stage_num: int, is_boss: bool) -> void:
	clear_all_enemies_and_projectiles()
	enemies_spawned_in_wave = 0
	spawn_timer = 0.5
	# Recalculate spawn interval so the total spawn window stays ~13 s regardless of enemy count
	spawn_interval = BalanceConfig.get_spawn_interval(stage_num)
	failure_overlay.visible = false
	boss_hud.visible = false

	# If this stage is no longer speed-up eligible, force speed-up off
	if not StageManager.is_speed_up_eligible(stage_num):
		GameManager.set_speed_up(false)

	update_speed_up_button_visuals()

	if is_boss:
		stage_label.text = "BOSS STAGE %d" % stage_num
		stage_label.add_theme_color_override("font_color", UIStyle.RED)
	else:
		stage_label.text = "STAGE %d" % stage_num
		stage_label.remove_theme_color_override("font_color")

	_on_stage_progress_changed(0, StageManager.enemies_required_for_stage)

func _on_boss_health_changed(cur_hp: BigNumber, max_hp: BigNumber) -> void:
	if not boss_hud or not boss_health_bar:
		return
	var is_depleted := (cur_hp == null or cur_hp.is_zero() or cur_hp.is_negative() or cur_hp.exponent < 0 or (cur_hp.exponent < 3 and cur_hp.to_float() < 0.05))
	var ratio: float = 0.0
	if not max_hp.is_zero() and cur_hp.is_greater_than(BigNumber.zero()) and not is_depleted:
		var exp_diff := max_hp.exponent - cur_hp.exponent
		if exp_diff == 0:
			ratio = clampf(cur_hp.mantissa / max_hp.mantissa, 0.0, 1.0)
		elif exp_diff > 0 and exp_diff <= 3:
			ratio = clampf((cur_hp.mantissa / pow(10.0, exp_diff)) / max_hp.mantissa, 0.0, 1.0)
		elif exp_diff < 0:
			ratio = 1.0

	boss_health_bar.value = ratio * 100.0
	var cur_str: String = "0" if is_depleted else cur_hp.clamp_zero().to_formatted_string()
	boss_hp_label.text = "%s / %s HP" % [cur_str, max_hp.to_formatted_string()]

func _on_boss_defeated_event(gold: BigNumber, diamonds: int) -> void:
	boss_hud.visible = false
	trigger_shake(12.0)
	AudioManager.play_sfx("victory")
	if boss_victory_banner and boss_reward_label:
		boss_reward_label.text = "+%sG Gold  •  +%d Diamonds" % [gold.to_formatted_string(), diamonds]
		boss_victory_banner.visible = true
		get_tree().create_timer(2.4).timeout.connect(func():
			if is_instance_valid(boss_victory_banner):
				boss_victory_banner.visible = false
		)

func _on_stage_progress_changed(defeated: int, required: int) -> void:
	progress_bar.max_value = required
	progress_bar.value = defeated
	if StageManager.is_boss_stage:
		progress_label.text = "BOSS ENCOUNTER"
	else:
		progress_label.text = "Enemies: %d / %d" % [defeated, required]

func _on_stage_cleared(_stage_num: int) -> void:
	if not StageManager.is_boss_stage:
		AudioManager.play_sfx("stage_clear")  # bosses get the bigger "victory" fanfare
	clear_all_enemies_and_projectiles()
	# Speed-up is NOT turned off here. It persists into the next stage if that
	# stage is still eligible (prev-rebirth cleared, not yet re-cleared this run).
	# _on_stage_started handles the auto-off when eligibility ends.

func _on_stage_failed(_stage_num: int) -> void:
	clear_all_enemies_and_projectiles()
	trigger_shake(22.0)
	AudioManager.play_sfx("breach")
	AudioManager.play_haptic(150)
	failure_overlay.visible = true
	failure_label.text = "DEFENSE BREACHED!\nRESTARTING STAGE..."

func _on_auto_button_toggled(button_pressed: bool) -> void:
	GameManager.set_auto_targeting(button_pressed)
	AudioManager.play_sfx("toggle_on" if button_pressed else "toggle_off")
	update_auto_button_visuals()

func _on_auto_targeting_toggled_by_manager(enabled: bool) -> void:
	if auto_button.button_pressed != enabled:
		auto_button.set_pressed_no_signal(enabled)  # no toggle sound when synced from save/manager
	update_auto_button_visuals()

func _gui_input(event: InputEvent) -> void:
	if is_instance_valid(buff_bubble_spawner) and buff_bubble_spawner.has_active_bubble_at_pos(event.position):
		return
	if player_instance and is_instance_valid(player_instance):
		player_instance.handle_input_event(event)

func _on_debug_bubble_pressed() -> void:
	AudioManager.play_sfx("click")
	if is_instance_valid(buff_bubble_spawner):
		buff_bubble_spawner.force_spawn()

func _on_buff_bubble_collected(buff_id: String) -> void:
	if buff_notification_scene:
		var notif: BuffNotification = buff_notification_scene.instantiate()
		add_child(notif)
		notif.position = Vector2((size.x - notif.custom_minimum_size.x) * 0.5 if size.x > 0 else 300.0, 480.0)
		notif.show_buff(buff_id)

func update_auto_button_visuals() -> void:
	var enabled := GameManager.auto_targeting_enabled
	auto_button.text = "AUTO: ON" if enabled else "AUTO: OFF"
	auto_button.theme_type_variation = &"ToggleOnButton" if enabled else &"SecondaryButton"

func _on_speed_up_button_toggled(button_pressed: bool) -> void:
	# Guard: only allow enabling on eligible stages
	if button_pressed and not StageManager.is_speed_up_eligible(StageManager.current_stage):
		speed_up_button.button_pressed = false
		# Tell the player why it's locked if they haven't rebirthed twice yet
		if RebirthManager.rebirth_count < 2:
			AudioManager.play_sfx("deny")
			show_toast("Feature unlocked on 2nd rebirth!")
		return
	GameManager.set_speed_up(button_pressed)
	update_speed_up_button_visuals()

func show_toast(message: String) -> void:
	## Display a brief centred notification that auto-dismisses after TOAST_DURATION seconds.
	toast_label.text = message
	toast_notification.visible = true
	toast_timer = TOAST_DURATION

func _on_speed_up_toggled_by_manager(enabled: bool) -> void:
	if speed_up_button.button_pressed != enabled:
		speed_up_button.button_pressed = enabled
	update_speed_up_button_visuals()

func update_speed_up_button_visuals() -> void:
	var eligible := StageManager.is_speed_up_eligible(StageManager.current_stage)
	var enabled  := GameManager.speed_up_enabled
	if not eligible and enabled:
		# Eligibility lost mid-stage (stage just cleared) — force off
		GameManager.set_speed_up(false)
		speed_up_button.button_pressed = false
		enabled = false

	# Before 2nd rebirth: keep the button pressable so the locked-hint toast can fire.
	# After 2nd rebirth: disable it on ineligible stages (already cleared / not yet unlocked).
	var locked_pre_rebirth := RebirthManager.rebirth_count < 2
	speed_up_button.disabled = (not eligible and not locked_pre_rebirth)
	speed_up_button.text = "SPEED: 3×" if enabled else "SPEED: 1×"
	speed_up_button.theme_type_variation = &"PrimaryButton" if enabled else &"SecondaryButton"

func _draw() -> void:
	# Draw defense line at bottom of battle area
	# (The visible, glowing defense line is drawn by Starfield, which sits above the background.)
	var line_y: float = 1320.0
	draw_line(Vector2(0, line_y), Vector2(1080, line_y), Color(0.9, 0.2, 0.3, 0.5), 3.0)
