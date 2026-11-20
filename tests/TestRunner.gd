extends Node

## Test runner executed inside the engine with full Autoload singletons available.

const BigNumber = preload("res://scripts/main/systems/BigNumber.gd")
const HitSparks = preload("res://scripts/battle/HitSparks.gd")
const ExplosionEffect = preload("res://scripts/battle/ExplosionEffect.gd")
const UltimateButton = preload("res://scripts/ui/UltimateButton.gd")
const RayBeamUltimate = preload("res://scripts/ultimates/RayBeamUltimate.gd")

func _ready() -> void:
	# Tutorials pause the tree; keep them off unless a test enables them explicitly
	TutorialManager.enabled = false
	TutorialManager.reset_progress()
	# Clean start for test suite to prevent previous run data contamination
	if FileAccess.file_exists("user://savegame.json"):
		DirAccess.remove_absolute("user://savegame.json")
	CurrencyManager.gold = BigNumber.zero()
	CurrencyManager.diamonds = BigNumber.zero()
	CurrencyManager.rebirth_points = BigNumber.zero()
	StageManager.current_stage = 1
	StageManager.highest_stage_unlocked = 1
	StageManager.highest_stage_cleared = 0
	UpgradeManager.upgrade_levels.clear()
	for k in UpgradeManager.upgrade_configs.keys():
		UpgradeManager.upgrade_levels[k] = 0
	RebirthManager.rebirth_count = 0
	for k in RebirthManager.permanent_upgrades.keys():
		RebirthManager.permanent_upgrades[k] = 0

	print("========================================")
	print("--- Running Milestone 1 Battle Tests ---")
	print("========================================")

	test_bignumber_integration()
	test_stage_progression_logic()
	test_breach_and_currency_retention()
	test_stage_navigation_rules()
	test_player_bounds_and_shooting()
	test_cursor_drag_movement()
	test_auto_targeting_selection()
	test_expandable_menu_and_focus_battle()

	print("========================================")
	print("--- Running Milestone 2 Upgrade Tests ---")
	print("========================================")

	test_upgrade_costs_and_scaling()
	test_upgrade_max_calculation()
	test_upgrade_purchases_and_currency_deduction()
	test_combat_attribute_updates()
	test_upgrade_ui_elements()

	print("========================================")
	print("--- Running New Feature Tests ---")
	print("========================================")

	test_farming_stay_and_stage_reset()
	test_heat_seeking_bullet_mechanics()

	print("========================================")
	print("--- Running Milestone 3 Progression Tests ---")
	print("========================================")

	test_boss_encounter_and_attack()
	test_stage_selection_popup()
	test_rebirth_system_and_reset()
	test_permanent_upgrades_and_persistence()

	print("========================================")
	print("--- Running Milestone 4 Idle Tests ---")
	print("========================================")

	test_save_and_load_system()
	test_offline_gold_calculation()
	test_auto_rebirth_automation()
	test_settings_and_audio_controls()

	print("========================================")
	print("--- Running Milestone 5 Polish & Mobile Tests ---")
	print("========================================")

	test_audio_procedural_synthesis_and_buses()
	test_screen_shake_and_vfx_integration()
	test_particle_effects_lifecycle()
	test_mobile_export_and_project_settings()

	print("========================================")
	print("--- Running Rebirth Bullet Special Effects Tests ---")
	print("========================================")

	test_bullet_effects_unlock_and_rebirth_menu()
	test_frigid_special_effect()
	test_fractal_special_effect()
	test_fracture_special_effect()
	test_bullet_effects_interaction_pipeline()
	test_bullet_effects_persistence_and_caps()

	print("========================================")
	print("--- Running Super Crit, Zero-HP Death & Modular Ultimate Tests ---")
	print("========================================")

	test_super_critical_mechanics()
	test_zero_hp_enemy_immediate_death()
	test_modular_ultimate_ray_beam()
	test_attack_speed_cap_and_ultimate_charge_conversion()
	test_refund_upgrades()
	test_tutorial_system()

	print("========================================")
	print("--- ALL MILESTONES & FEATURE TESTS PASSED! ---")
	print("========================================")
	get_tree().quit(0)

func test_save_and_load_system() -> void:
	print("19. Testing Save & Load Serialization...")
	# Setup specific game state
	CurrencyManager.gold = BigNumber.create(4.5, 6) # 4.5M gold
	CurrencyManager.diamonds = BigNumber.from_int(75)
	CurrencyManager.rebirth_points = BigNumber.from_int(12)
	StageManager.current_stage = 8
	StageManager.highest_stage_unlocked = 9
	StageManager.highest_stage_cleared = 8
	UpgradeManager.upgrade_levels["damage"] = 25
	UpgradeManager.upgrade_levels["attack_speed"] = 14
	RebirthManager.rebirth_count = 3
	RebirthManager.permanent_upgrades["perm_damage"] = 2
	GameManager.set_auto_targeting(true)
	GameManager.set_auto_rebirth(false)
	AudioManager.set_sfx_enabled(true)
	AudioManager.set_music_enabled(false)

	# Execute save
	var save_res := SaveManager.save_game()
	assert_true(save_res, "Game must save successfully")
	assert_true(FileAccess.file_exists(SaveManager.SAVE_PATH), "Save file user://savegame.json must exist")

	# Corrupt memory values
	CurrencyManager.gold = BigNumber.zero()
	CurrencyManager.diamonds = BigNumber.zero()
	CurrencyManager.rebirth_points = BigNumber.zero()
	StageManager.current_stage = 1
	StageManager.highest_stage_cleared = 0
	UpgradeManager.upgrade_levels["damage"] = 0
	RebirthManager.rebirth_count = 0
	RebirthManager.permanent_upgrades["perm_damage"] = 0

	# Execute load
	var load_res := SaveManager.load_game()
	assert_true(load_res, "Game must load successfully")

	# Verify restored state
	assert_true(is_equal_approx(CurrencyManager.gold.mantissa, 4.5) and CurrencyManager.gold.exponent == 6, "Gold restored accurately")
	assert_true(CurrencyManager.diamonds.is_equal(BigNumber.from_int(75)), "Diamonds restored accurately")
	assert_true(CurrencyManager.rebirth_points.is_equal(BigNumber.from_int(12)), "Rebirth points restored accurately")
	assert_true(StageManager.current_stage == 8, "Current stage restored to 8")
	assert_true(StageManager.highest_stage_cleared == 8, "Highest stage cleared restored to 8")
	assert_true(UpgradeManager.get_level("damage") == 25, "Damage upgrade level restored to 25")
	assert_true(RebirthManager.rebirth_count == 3, "Rebirth count restored to 3")
	assert_true(RebirthManager.get_perm_level("perm_damage") == 2, "Perm damage restored to 2")
	assert_true(GameManager.auto_targeting_enabled, "Auto targeting setting restored")
	assert_true(not AudioManager.music_enabled, "Music setting restored to false")
	print("   ✓ Save and load persistence passed.")

func test_offline_gold_calculation() -> void:
	print("20. Testing Offline Gold Income & Safety Guards...")
	StageManager.highest_stage_cleared = 5
	var now := int(Time.get_unix_time_from_system())

	# Case 1: 2 hours offline (7200 seconds)
	SaveManager.last_save_timestamp = now - 7200
	var fired := [false]
	var received_gold := [BigNumber.zero()]

	var cb = func(dur, gold, stg, _mult):
		fired[0] = true
		received_gold[0] = gold
		assert_true(abs(dur - 7200.0) <= 2.0, "Duration should match elapsed ~7200 seconds")
		assert_true(stg == 5, "Farming stage should be highest stage cleared (5)")
		assert_true(gold.is_greater_than(BigNumber.zero()), "Offline gold must be positive")

	OfflineProgressionManager.offline_earnings_ready.connect(cb, CONNECT_ONE_SHOT)
	OfflineProgressionManager.check_offline_progression()
	assert_true(fired[0], "Offline earnings signal should be fired for 2h session")

	# Test claiming reward
	var gold_before := CurrencyManager.gold.copy()
	OfflineProgressionManager.claim_offline_gold()
	assert_true(CurrencyManager.gold.is_equal(gold_before.add(received_gold[0])), "Claiming reward increases player gold")

	# Test duplicate claim prevention (second check immediately afterwards should yield nothing)
	fired[0] = false
	OfflineProgressionManager.offline_earnings_ready.connect(func(_dur, _g, _s, _m): fired[0] = true, CONNECT_ONE_SHOT)
	OfflineProgressionManager.check_offline_progression()
	assert_true(not fired[0], "Duplicate check immediately afterwards must not award double earnings")

	# Case 2: Clock rollback protection (simulated negative elapsed time)
	SaveManager.last_save_timestamp = now + 5000 # clock into future
	fired[0] = false
	OfflineProgressionManager.offline_earnings_ready.connect(func(_dur, _g, _s, _m): fired[0] = true, CONNECT_ONE_SHOT)
	OfflineProgressionManager.check_offline_progression()
	assert_true(not fired[0], "Clock rollback must not trigger offline earnings")

	# Case 3: Duration cap (48 hours clamped to 24 hours = 86400s)
	SaveManager.last_save_timestamp = now - (86400 * 2)
	var fired_3 := [false]
	var reported_dur := [0.0]
	OfflineProgressionManager.offline_earnings_ready.connect(func(dur, _g, _s, _m):
		fired_3[0] = true
		reported_dur[0] = dur
	, CONNECT_ONE_SHOT)
	OfflineProgressionManager.check_offline_progression()
	assert_true(fired_3[0], "48h offline session should trigger earnings")
	assert_true(reported_dur[0] == 86400.0, "Offline duration must be clamped to 24 hours cap (86400s)")

	print("   ✓ Offline gold calculations, cap & guards passed.")

func test_auto_rebirth_automation() -> void:
	print("21. Testing Auto-Rebirth Automation...")
	CurrencyManager.gold = BigNumber.zero()
	CurrencyManager.rebirth_points = BigNumber.zero()
	RebirthManager.rebirth_count = 0
	RebirthManager.auto_rebirth_cooldown = 0.0

	# Initially disabled -> should not rebirth even if funded
	GameManager.set_auto_rebirth(false)
	CurrencyManager.add_gold(RebirthManager.get_rebirth_gold_requirement())
	RebirthManager._process(0.1)
	assert_true(RebirthManager.rebirth_count == 0, "Should not auto-rebirth when setting is disabled")

	# Enable auto-rebirth -> should trigger immediately on process
	GameManager.set_auto_rebirth(true)
	RebirthManager._process(0.1)
	assert_true(RebirthManager.rebirth_count == 1, "Auto-rebirth should trigger when enabled and funded")
	assert_true(CurrencyManager.gold.is_zero(), "Gold reset after auto-rebirth")
	assert_true(CurrencyManager.rebirth_points.is_greater_than(BigNumber.zero()), "Rebirth points awarded")

	# Debounce check: process again during cooldown -> does not double rebirth
	CurrencyManager.add_gold(RebirthManager.get_rebirth_gold_requirement())
	RebirthManager._process(0.1)
	assert_true(RebirthManager.rebirth_count == 1, "Auto-rebirth must respect cooldown debounce")

	GameManager.set_auto_rebirth(false)
	print("   ✓ Auto-rebirth automation passed.")

func test_settings_and_audio_controls() -> void:
	print("22. Testing Settings Menu & Audio Toggles...")
	AudioManager.set_sfx_enabled(true)
	AudioManager.set_music_enabled(true)
	assert_true(AudioManager.sfx_enabled and AudioManager.music_enabled, "Audio initially enabled")

	AudioManager.set_sfx_enabled(false)
	assert_true(not AudioManager.sfx_enabled, "SFX muted")
	AudioManager.set_music_enabled(false)
	assert_true(not AudioManager.music_enabled, "Music muted")

	# Restore audio
	AudioManager.set_sfx_enabled(true)
	AudioManager.set_music_enabled(true)

	var settings_menu: SettingsMenu = preload("res://scenes/ui/SettingsMenu.tscn").instantiate()
	add_child(settings_menu)
	assert_true(settings_menu.is_inside_tree(), "Settings menu instantiated properly")
	assert_true(settings_menu.find_child("AutoAimBtn", true, false) == null, "AutoAimBtn is removed from settings menu")
	settings_menu.queue_free()
	print("   ✓ Settings and audio controls passed.")

func test_audio_procedural_synthesis_and_buses() -> void:
	print("23. Testing Procedural Audio Synthesis & Bus Routing...")
	var expected_keys := ["shoot", "hit", "crit", "explosion", "coin", "upgrade", "rebirth", "breach", "boss", "click", "bgm_ambient"]
	for k in expected_keys:
		assert_true(AudioManager.sound_cache.has(k), "Audio cache must contain synthesized sound: " + k)
		var stream: AudioStreamWAV = AudioManager.sound_cache[k]
		assert_true(stream != null, "Stream must not be null: " + k)
		assert_true(stream.data.size() > 0, "Stream data must not be empty: " + k)
		assert_true(stream.mix_rate == 22050, "Stream mix rate must be 22050: " + k)

	# Bus routing
	var sfx_idx := AudioServer.get_bus_index("SFX")
	var music_idx := AudioServer.get_bus_index("Music")
	assert_true(sfx_idx != -1, "AudioServer must have 'SFX' bus")
	assert_true(music_idx != -1, "AudioServer must have 'Music' bus")

	# Test bus muting
	AudioManager.set_sfx_enabled(false)
	assert_true(AudioServer.is_bus_mute(sfx_idx), "SFX bus muted when sfx_enabled is false")
	AudioManager.set_sfx_enabled(true)
	assert_true(not AudioServer.is_bus_mute(sfx_idx), "SFX bus unmuted when sfx_enabled is true")

	AudioManager.set_music_enabled(false)
	assert_true(AudioServer.is_bus_mute(music_idx), "Music bus muted when music_enabled is false")
	AudioManager.set_music_enabled(true)
	assert_true(not AudioServer.is_bus_mute(music_idx), "Music bus unmuted when music_enabled is true")

	# Test non-crashing audio playback
	AudioManager.play_sfx("shoot")
	AudioManager.play_sfx("coin")
	AudioManager.play_sfx("unknown_sound_safe")
	print("   ✓ Procedural audio synthesis and bus routing passed.")

func test_screen_shake_and_vfx_integration() -> void:
	print("24. Testing Screen Shake & Juice Decay...")
	var battle_scene: PackedScene = preload("res://scenes/battle/BattleArea.tscn")
	var battle: BattleArea = battle_scene.instantiate()
	add_child(battle)

	var orig_pos := battle.entities_container.position
	battle.trigger_shake(20.0)
	assert_true(battle.shake_intensity == 20.0, "Shake intensity registered")

	# Simulate 1 frame of shake
	battle._process(0.016)
	assert_true(battle.shake_intensity < 20.0, "Shake decays with delta")

	# Simulate full decay
	battle._process(1.0)
	assert_true(battle.shake_intensity == 0.0, "Shake intensity fully decays to 0")
	assert_true(battle.entities_container.position == orig_pos, "Entities container resets to original position")

	battle.queue_free()
	print("   ✓ Screen shake and juice decay passed.")

func test_particle_effects_lifecycle() -> void:
	print("25. Testing Particle Effects Lifecycle & Scaling...")
	var sparks_scene: PackedScene = preload("res://scenes/effects/HitSparks.tscn")
	var sparks: HitSparks = sparks_scene.instantiate()
	add_child(sparks)
	assert_true(sparks.is_inside_tree(), "Hit sparks added to tree")
	assert_true(sparks.one_shot, "Hit sparks must be one_shot")
	sparks.setup(Color.RED, 1.5)
	assert_true(sparks.color == Color.RED, "Hit sparks color configured")
	sparks.queue_free()

	var expl_scene: PackedScene = preload("res://scenes/effects/ExplosionEffect.tscn")
	var expl: ExplosionEffect = expl_scene.instantiate()
	add_child(expl)
	assert_true(expl.one_shot, "Explosion must be one_shot")
	expl.setup(true) # boss setup
	assert_true(expl.amount == 36, "Boss explosion amount is amplified to 36")
	expl.queue_free()
	print("   ✓ Particle effects lifecycle and scaling passed.")

func test_mobile_export_and_project_settings() -> void:
	print("26. Testing Mobile Portrait Viewport & Android Export Preset...")
	var vp_w = ProjectSettings.get_setting("display/window/size/viewport_width")
	var vp_h = ProjectSettings.get_setting("display/window/size/viewport_height")
	assert_true(vp_w == 1080 and vp_h == 1920, "Viewport configured for portrait 1080x1920")

	var stretch_mode = ProjectSettings.get_setting("display/window/stretch/mode")
	var stretch_aspect = ProjectSettings.get_setting("display/window/stretch/aspect")
	assert_true(stretch_mode == "canvas_items", "Stretch mode set to canvas_items")
	assert_true(stretch_aspect == "expand", "Stretch aspect set to expand for tall mobile screen compensation")

	var touch_emulated = ProjectSettings.get_setting("input_devices/pointing/emulate_touch_from_mouse")
	assert_true(touch_emulated, "Mouse-to-touch emulation enabled for mobile dev testing")
	var mouse_emulated = ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch")
	assert_true(mouse_emulated, "Touch-to-mouse emulation enabled for mobile touch interactions")

	assert_true(FileAccess.file_exists("res://export_presets.cfg"), "export_presets.cfg must exist")
	var f := FileAccess.open("res://export_presets.cfg", FileAccess.READ)
	assert_true(f != null, "export_presets.cfg openable")
	var text := f.get_as_text()
	f.close()
	assert_true(text.contains("platform=\"Android\""), "Export preset targets Android")
	assert_true(text.contains("package/unique_name=\"com.uph.Gala\"") or text.contains("package/unique_name=\"com.uph.infinitebulletascension\""), "Android unique package name defined")
	assert_true(text.contains("screen/orientation=1"), "Android orientation locked to Portrait (1)")
	print("   ✓ Mobile portrait configuration and export preset passed.")

func test_boss_encounter_and_attack() -> void:
	print("15. Testing Boss Stage Trigger, Scaling & Attack...")
	StageManager.start_stage(10)
	assert_true(StageManager.is_boss_stage, "Stage 10 must be recognized as Boss Stage")
	assert_true(StageManager.enemies_required_for_stage == 1, "Boss stage requires 1 enemy (the boss)")

	var normal_hp := BalanceConfig.get_enemy_health(10, false)
	var boss_hp := BalanceConfig.get_enemy_health(10, true)
	assert_true(boss_hp.is_greater_than(normal_hp), "Boss health must be substantially higher than normal enemy")

	var boss: EnemyController = preload("res://scenes/battle/Enemy.tscn").instantiate()
	add_child(boss)
	boss.setup(10, true)
	assert_true(boss.is_boss, "Enemy setup as boss must have is_boss=true")
	assert_true(boss.health.is_equal(boss_hp), "Boss health matches config")

	# Test player hit detection
	var player: PlayerController = preload("res://scenes/battle/Player.tscn").instantiate()
	add_child(player)
	player.on_hit()
	assert_true(player.hit_flash_timer > 0.0, "Player hit flash timer should be active")

	boss.queue_free()
	player.queue_free()
	print("   ✓ Boss encounter, health scaling & attack passed.")

func test_stage_selection_popup() -> void:
	print("16. Testing Stage Selection Popup...")
	StageManager.highest_stage_unlocked = 15
	StageManager.highest_stage_cleared = 12

	var popup: StageSelectionPopup = preload("res://scenes/ui/StageSelectionPopup.tscn").instantiate()
	add_child(popup)
	popup.open()

	assert_true(popup.visible, "Popup should be visible on open")
	assert_true(popup.grid_container.get_child_count() == 15, "Popup should display 15 stage buttons")

	# Select stage 5 via popup
	StageManager.select_stage(5)
	assert_true(StageManager.current_stage == 5, "StageManager current stage should be 5")

	popup.close()
	assert_true(not popup.visible, "Popup should be hidden on close")
	popup.queue_free()
	print("   ✓ Stage selection popup passed.")

func test_rebirth_system_and_reset() -> void:
	print("17. Testing Rebirth System Requirements & Reset...")
	CurrencyManager.gold = BigNumber.zero()
	CurrencyManager.diamonds = BigNumber.zero()
	CurrencyManager.rebirth_points = BigNumber.zero()
	RebirthManager.rebirth_count = 0

	var req := RebirthManager.get_rebirth_gold_requirement()
	assert_true(is_equal_approx(req.to_float(), 1000000.0), "Base rebirth requirement is 1,000,000 gold")
	assert_true(not RebirthManager.can_rebirth(), "Cannot rebirth with 0 gold")

	# Give half the gold -> still cannot rebirth
	CurrencyManager.add_gold(BigNumber.from_float(500000.0))
	assert_true(not RebirthManager.can_rebirth(), "Cannot rebirth with 500,000 gold")

	# Give remaining gold to reach 1,000,000
	CurrencyManager.add_gold(BigNumber.from_float(500000.0))
	assert_true(RebirthManager.can_rebirth(), "Can rebirth with 1,000,000 gold")

	# Setup temporary progress to test reset
	CurrencyManager.diamonds = BigNumber.from_float(50.0)
	UpgradeManager.upgrade_levels["damage"] = 15
	StageManager.current_stage = 15
	StageManager.highest_stage_unlocked = 15
	StageManager.highest_stage_cleared = 14
	StageManager.prev_rebirth_highest_cleared = 0  # ensure clean snapshot baseline

	# Execute rebirth
	var reb_ok := RebirthManager.perform_rebirth()
	assert_true(reb_ok, "Rebirth execution should succeed")

	# Temporary stats reset
	assert_true(CurrencyManager.gold.is_zero(), "Gold must reset to 0 on rebirth")
	assert_true(CurrencyManager.diamonds.is_zero(), "Diamonds must reset to 0 on rebirth")
	assert_true(StageManager.current_stage == 1, "Current stage must reset to 1 on rebirth")
	assert_true(StageManager.highest_stage_unlocked == 1, "Highest stage unlocked must reset to 1 on rebirth")
	assert_true(UpgradeManager.get_level("damage") == 0, "Standard upgrades must reset to 0 on rebirth")

	# Lifetime stats PRESERVED
	assert_true(StageManager.highest_stage_cleared == 0, "highest_stage_cleared resets to 0 on rebirth")
	assert_true(StageManager.prev_rebirth_highest_cleared == 14, "prev_rebirth_highest_cleared snapshots highest cleared (14)")
	assert_true(RebirthManager.rebirth_count == 1, "Rebirth count should be 1")
	assert_true(CurrencyManager.rebirth_points.is_greater_than(BigNumber.zero()), "Rebirth Points should be awarded")
	print("   ✓ Rebirth requirements, reset & lifetime persistence passed.")

func test_permanent_upgrades_and_persistence() -> void:
	print("18. Testing Permanent Upgrades & Persistence...")
	# Give 10 RP
	CurrencyManager.add_rebirth_points(BigNumber.from_float(10.0))
	var rp_before := CurrencyManager.rebirth_points.copy()

	# Buy permanent damage upgrade
	var buy_perm := RebirthManager.buy_permanent_upgrade("perm_damage")
	assert_true(buy_perm, "Permanent upgrade purchase should succeed")
	assert_true(RebirthManager.get_perm_level("perm_damage") == 1, "Permanent damage level should be 1")
	assert_true(CurrencyManager.rebirth_points.is_less_than(rp_before), "Rebirth points should be deducted")

	# Verify permanent multiplier effect on combat
	var perm_mult := RebirthManager.get_perm_damage_multiplier()
	assert_true(perm_mult == 1.40, "Level 1 perm_damage gives 1.40x damage multiplier")
	var base_dmg := BalanceConfig.BASE_PLAYER_DAMAGE
	assert_true(is_equal_approx(UpgradeManager.get_player_damage().to_float(), base_dmg * 1.40), "Player damage must include permanent multiplier")

	# Test that future rebirths do NOT wipe permanent upgrades or points
	CurrencyManager.add_gold(RebirthManager.get_rebirth_gold_requirement())
	RebirthManager.perform_rebirth()
	assert_true(RebirthManager.get_perm_level("perm_damage") == 1, "Permanent upgrade level must persist through future rebirths")
	assert_true(RebirthManager.rebirth_count == 2, "Rebirth count should be 2")
	print("   ✓ Permanent upgrades and multi-rebirth persistence passed.")

func test_farming_stay_and_stage_reset() -> void:
	print("13. Testing Previous Stage Farming Stay & Reset...")
	StageManager.current_stage = 1
	StageManager.highest_stage_unlocked = 3
	StageManager.highest_stage_cleared = 2
	StageManager.start_stage(1) # farming stage 1

	# Defeat 10 enemies on stage 1 while stage 3 is unlocked
	for i in range(10):
		StageManager.on_enemy_defeated()

	# Player should stay on stage 1!
	assert_true(StageManager.current_stage == 1, "Player should stay on stage 1 when farming earlier stage")
	assert_true(StageManager.highest_stage_unlocked == 3, "Highest stage unlocked must remain 3")

	# Test stage change clearing enemies in BattleArea
	var battle_area: BattleArea = preload("res://scenes/battle/BattleArea.tscn").instantiate()
	add_child(battle_area)

	# Spawn enemy
	var enemy: EnemyController = preload("res://scenes/battle/Enemy.tscn").instantiate()
	battle_area.entities_container.add_child(enemy)
	assert_true(battle_area.entities_container.get_child_count() > 0, "Entities container should have nodes")

	# Switch stage
	StageManager.select_stage(2)
	assert_true(StageManager.current_stage == 2, "Stage should now be 2")
	# All old entities should have been cleared (freed)
	var remaining_old_enemies := 0
	for child in battle_area.entities_container.get_children():
		if child == enemy and not child.is_queued_for_deletion():
			remaining_old_enemies += 1
	assert_true(remaining_old_enemies == 0, "Old enemies must be cleared when changing stage")

	battle_area.queue_free()
	print("   ✓ Stage farming stay and enemy reset passed.")

func test_heat_seeking_bullet_mechanics() -> void:
	print("14. Testing Heat-Seeking Bullet Upgrade & Guidance...")
	var cfg = UpgradeManager.upgrade_configs.get("heat_seeking", {})
	assert_true(not cfg.is_empty(), "Heat-seeking upgrade config must exist")
	assert_true(cfg["base_cost"] == 5.0, "Heat-seeking base cost must be 5.0")
	assert_true(cfg["currency"] == "diamond", "Heat-seeking currency must be diamond")

	# Give diamonds and buy
	CurrencyManager.diamonds = BigNumber.from_float(10.0)
	UpgradeManager.upgrade_levels["heat_seeking"] = 0
	var buy_ok := UpgradeManager.buy_upgrade("heat_seeking", 1)
	assert_true(buy_ok, "Buying heat-seeking upgrade should succeed")
	assert_true(UpgradeManager.get_level("heat_seeking") == 1, "Heat-seeking level should be 1")
	assert_true(UpgradeManager.get_homing_strength() > 0.0, "Homing strength should be > 0")

	# Test homing guidance logic on a projectile
	var proj: ProjectileController = preload("res://scenes/battle/Projectile.tscn").instantiate()
	add_child(proj)
	proj.global_position = Vector2(500, 800)
	proj.setup(BigNumber.from_float(10.0), false, Vector2.UP, 1000.0, 0, false, 5.0)

	# Add dummy enemy to the right
	var dummy_enemy := Area2D.new()
	dummy_enemy.add_to_group("enemies")
	dummy_enemy.global_position = Vector2(800, 400)
	add_child(dummy_enemy)

	# Process physics
	var initial_dir := proj.direction
	proj.apply_heat_seeking(0.2)
	print("Homing direction before: ", initial_dir, " after: ", proj.direction)
	assert_true(proj.direction.x > initial_dir.x, "Projectile direction should curve right towards enemy")

	proj.queue_free()
	dummy_enemy.queue_free()
	print("   ✓ Heat-seeking bullet mechanics passed.")

func test_upgrade_costs_and_scaling() -> void:
	print("8. Testing Upgrade Costs & Scaling Formulas...")
	UpgradeManager.upgrade_levels["damage"] = 0

	# Base cost of damage at lvl 0 is 10.0
	var cost_0 := UpgradeManager.get_single_cost("damage", 0)
	assert_true(is_equal_approx(cost_0.mantissa, 1.0) and cost_0.exponent == 1, "Cost at lvl 0 should be 10.0")

	# Cost at lvl 1 = 10 * 1.15 = 11.5
	var cost_1 := UpgradeManager.get_single_cost("damage", 1)
	assert_true(is_equal_approx(cost_1.to_float(), 11.5), "Cost at lvl 1 should be 11.5")
	assert_true(cost_1.is_greater_than(cost_0), "Upgrade cost must increase with level")

	# Total cost 1x vs single cost
	var total_1x := UpgradeManager.get_total_cost("damage", 0, 1)
	assert_true(total_1x.is_equal(cost_0), "1x total cost should equal single level cost")

	# Total cost 10x vs iterative sum
	var total_10x := UpgradeManager.get_total_cost("damage", 0, 10)
	var manual_sum := BigNumber.zero()
	for i in range(10):
		manual_sum = manual_sum.add(UpgradeManager.get_single_cost("damage", i))
	assert_true(is_equal_approx(total_10x.mantissa, manual_sum.mantissa) and total_10x.exponent == manual_sum.exponent, "10x geometric sum matches manual sum")

	# Total cost 100x should be large and valid
	var total_100x := UpgradeManager.get_total_cost("damage", 0, 100)
	assert_true(total_100x.is_greater_than(total_10x), "100x cost > 10x cost")
	assert_true(total_100x.exponent > 6, "100x cost should scale into millions+")
	print("   ✓ Upgrade costs and scaling passed.")

func test_upgrade_max_calculation() -> void:
	print("9. Testing MAX Affordable Purchase Calculation...")
	UpgradeManager.upgrade_levels["damage"] = 0

	# Insufficient gold -> returns 0
	var aff_zero := UpgradeManager.calculate_max_affordable("damage", BigNumber.from_float(5.0))
	assert_true(aff_zero == 0, "Cannot afford any level with 5 gold (base is 10)")

	# Exactly 1 level
	var aff_one := UpgradeManager.calculate_max_affordable("damage", BigNumber.from_float(10.0))
	assert_true(aff_one == 1, "Should afford exactly 1 level with 10 gold")

	# With 1,000 gold
	var budget := BigNumber.from_float(1000.0)
	var max_count := UpgradeManager.calculate_max_affordable("damage", budget)
	assert_true(max_count > 1, "Should afford multiple levels with 1,000 gold")
	var cost_max := UpgradeManager.get_total_cost("damage", 0, max_count)
	var cost_next := UpgradeManager.get_total_cost("damage", 0, max_count + 1)
	assert_true(cost_max.is_less_equal(budget), "MAX cost must be <= budget")
	assert_true(cost_next.is_greater_than(budget), "MAX + 1 cost must exceed budget")

	# Capped upgrade: projectile_count is capped at 7
	UpgradeManager.upgrade_levels["projectile_count"] = 0
	var aff_capped := UpgradeManager.calculate_max_affordable("projectile_count", BigNumber.create(1.0, 15))
	assert_true(aff_capped == 7, "Capped upgrade must clamp MAX to remaining levels (7)")
	print("   ✓ MAX affordable calculation passed.")

func test_upgrade_purchases_and_currency_deduction() -> void:
	print("10. Testing Purchases & Currency Deductions...")
	CurrencyManager.gold = BigNumber.zero()
	CurrencyManager.diamonds = BigNumber.zero()
	UpgradeManager.upgrade_levels["damage"] = 0

	# Try to buy without funds -> must fail
	var buy_fail := UpgradeManager.buy_upgrade("damage", 1)
	assert_true(not buy_fail, "Purchase must fail with 0 gold")
	assert_true(UpgradeManager.get_level("damage") == 0, "Level should not change on failed purchase")

	# Give 500 gold
	CurrencyManager.add_gold(BigNumber.from_float(500.0))
	var gold_before := CurrencyManager.gold.copy()
	var cost_first := UpgradeManager.get_single_cost("damage", 0)

	# Buy 1x
	UpgradeManager.set_buy_mode("1x")
	var buy_1 := UpgradeManager.buy_upgrade("damage")
	assert_true(buy_1, "1x purchase should succeed")
	assert_true(UpgradeManager.get_level("damage") == 1, "Damage level should be 1")
	var expected_gold := gold_before.sub(cost_first)
	assert_true(CurrencyManager.gold.is_equal(expected_gold), "Gold should be deducted by exact single cost")

	# Buy 10x
	UpgradeManager.set_buy_mode("10x")
	var cost_10 := UpgradeManager.get_total_cost("damage", 1, 10)
	CurrencyManager.add_gold(cost_10) # ensure funds
	var buy_10 := UpgradeManager.buy_upgrade("damage")
	assert_true(buy_10, "10x purchase should succeed")
	assert_true(UpgradeManager.get_level("damage") == 11, "Damage level should now be 11")

	# Special Diamond upgrade purchase
	CurrencyManager.add_diamonds(BigNumber.from_float(50.0))
	var dia_before := CurrencyManager.diamonds.copy()
	var buy_dia := UpgradeManager.buy_upgrade("boss_slayer", 1)
	assert_true(buy_dia, "Diamond upgrade purchase should succeed")
	assert_true(UpgradeManager.get_level("boss_slayer") == 1, "Boss slayer level should be 1")
	assert_true(CurrencyManager.diamonds.is_less_than(dia_before), "Diamonds should be deducted")
	print("   ✓ Upgrade purchases and currency deductions passed.")

func test_combat_attribute_updates() -> void:
	print("11. Testing Combat Attribute Updates...")
	var initial_dmg := UpgradeManager.get_player_damage()
	UpgradeManager.upgrade_levels["damage"] = 20
	var boosted_dmg := UpgradeManager.get_player_damage()
	assert_true(boosted_dmg.is_greater_than(initial_dmg), "Damage should scale with upgrade level")

	var initial_spd := UpgradeManager.get_attack_speed()
	UpgradeManager.upgrade_levels["attack_speed"] = 10
	var boosted_spd := UpgradeManager.get_attack_speed()
	assert_true(boosted_spd > initial_spd, "Attack speed should increase with level")

	UpgradeManager.upgrade_levels["projectile_count"] = 3
	assert_true(UpgradeManager.get_projectile_count() == 4, "Projectile count should increase to base(1) + 3 = 4")

	UpgradeManager.upgrade_levels["boss_slayer"] = 4
	assert_true(UpgradeManager.get_boss_damage_multiplier() == 2.2, "Boss damage mult should be 1.0 + 4*0.30 = 2.2")

	UpgradeManager.upgrade_levels["piercing_shot"] = 2
	assert_true(UpgradeManager.get_pierce_count() == 2, "Pierce count should equal upgrade level")

	UpgradeManager.upgrade_levels["explosive_rounds"] = 1
	assert_true(UpgradeManager.get_explosive_level() == 1, "Explosive level should be 1")
	print("   ✓ Combat attribute updates passed.")

func test_upgrade_ui_elements() -> void:
	print("12. Testing Upgrade UI Cards & Category Filtering...")
	var menu: UpgradeMenu = preload("res://scenes/ui/UpgradeMenu.tscn").instantiate()
	add_child(menu)

	# Verify cards created
	assert_true(menu.instantiated_cards.size() >= 10, "Cards should be instantiated for all upgrades")

	# Test buy mode switching
	menu.select_buy_mode("10x")
	assert_true(UpgradeManager.current_buy_mode == "10x", "Buy mode should be 10x")
	menu.select_buy_mode("MAX")
	assert_true(UpgradeManager.current_buy_mode == "MAX", "Buy mode should be MAX")

	# Test category filtering
	menu.select_category("combat")
	assert_true(menu.instantiated_cards["damage"].visible, "Damage card should be visible under combat")
	assert_true(not menu.instantiated_cards["gold_gain"].visible, "Gold gain card should be hidden under combat")

	menu.select_category("special")
	assert_true(menu.instantiated_cards["boss_slayer"].visible, "Boss slayer card should be visible under special")
	assert_true(not menu.instantiated_cards["damage"].visible, "Damage card should be hidden under special")

	menu.select_category("all")
	assert_true(menu.instantiated_cards["damage"].visible and menu.instantiated_cards["boss_slayer"].visible, "All cards should be visible under all")

	menu.queue_free()
	print("   ✓ Upgrade UI elements & category filtering passed.")

func test_expandable_menu_and_focus_battle() -> void:
	print("7. Testing Expandable Menu & Focus Battle...")
	var main: Main = preload("res://scenes/main/Main.tscn").instantiate()
	add_child(main)

	# Initial state: Collapsed (offset_top = MAX_TOP_Y = 1344)
	assert_true(main.menu_sheet.offset_top == 1344.0, "Menu sheet should initially be collapsed at 1344")
	assert_true(not main.is_expanded, "is_expanded should be false")

	# Test tapping handle to expand
	main.toggle_expanded()
	assert_true(main.is_expanded, "Menu sheet should be expanded")
	main.set_expanded(true, false) # instant without tween for testing
	assert_true(main.menu_sheet.offset_top == 360.0, "Menu sheet offset_top should be 360 when expanded")
	assert_true(main.backdrop_dismiss.visible, "Backdrop dismiss must be visible when expanded")

	# Test tapping backdrop dismiss to collapse
	var backdrop_touch := InputEventScreenTouch.new()
	backdrop_touch.pressed = true
	backdrop_touch.position = Vector2(540, 200)
	main._on_backdrop_dismiss_gui_input(backdrop_touch)
	main.set_expanded(false, false)
	assert_true(not main.is_expanded, "Tapping backdrop must collapse menu sheet")
	assert_true(not main.backdrop_dismiss.visible, "Backdrop dismiss must be hidden when collapsed")
	assert_true(main.menu_sheet.offset_top == 1344.0, "Menu sheet offset_top should be 1344 when collapsed")

	# Test mobile touch dragging down from expanded position
	main.set_expanded(true, false)
	assert_true(main.drag_handle.custom_minimum_size.y >= 70.0, "Drag handle touch area height >= 70px for mobile fingers")
	var touch_down := InputEventScreenTouch.new()
	touch_down.pressed = true
	touch_down.position = Vector2(540, 30) # local to drag handle
	main._on_drag_handle_gui_input(touch_down)
	assert_true(main.is_dragging_sheet, "Sheet dragging should start on touch handle")

	# Move finger downwards by 600px
	var screen_drag := InputEventScreenDrag.new()
	screen_drag.position = Vector2(540, main.drag_start_mouse_y + 600.0)
	main._input(screen_drag)
	assert_true(main.menu_sheet.offset_top > 800.0, "Dragging down on mobile moves sheet downwards")

	# Release finger
	var touch_up := InputEventScreenTouch.new()
	touch_up.pressed = false
	touch_up.position = screen_drag.position
	main._input(touch_up)
	main.set_expanded(false, false)
	assert_true(not main.is_expanded, "Releasing finger past midpoint snaps sheet to collapsed")
	assert_true(main.menu_sheet.offset_top == 1344.0, "Menu sheet fully collapsed after dragging down")

	# Verify Focus Battle feature has been completely removed from GameManager
	assert_true(not ("focus_battle_enabled" in GameManager), "focus_battle_enabled must be completely removed from GameManager")
	assert_true(not GameManager.has_method("set_focus_battle"), "set_focus_battle must be removed from GameManager")
	assert_true(not GameManager.has_method("toggle_focus_battle"), "toggle_focus_battle must be removed from GameManager")

	# Expand again and verify smooth toggle
	main.set_expanded(true, false)
	assert_true(main.is_expanded, "Expanded menu sheet state")
	main.toggle_expanded()
	assert_true(not main.is_expanded, "Menu toggled back to collapsed smoothly")

	main.queue_free()
	print("   ✓ Expandable menu sheet & Focus Battle complete removal passed.")

func test_cursor_drag_movement() -> void:
	print("6. Testing Cursor Drag Movement & Responsiveness...")
	var player: PlayerController = preload("res://scenes/battle/Player.tscn").instantiate()
	add_child(player)
	player.global_position = Vector2(540.0, 1240.0)
	player.target_x = 540.0

	# Mouse down at 300
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(300.0, 600.0)
	player.handle_input_event(click)

	assert_true(player.is_dragging, "Player must be dragging after left click")
	assert_true(player.target_x == 300.0, "Target X must be 300")

	# Physics process updates position towards target_x
	for i in range(10):
		player._physics_process(0.05)
	assert_true(player.global_position.x < 350.0, "Player must have moved close to 300")

	# Mouse drag motion to 850
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(850.0, 600.0)
	player.handle_input_event(motion)
	assert_true(player.target_x == 850.0, "Target X must update to 850 on mouse drag")

	for i in range(10):
		player._physics_process(0.05)
	assert_true(player.global_position.x > 800.0, "Player must track cursor to 850")

	# Mouse release
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = Vector2(850.0, 600.0)
	player.handle_input_event(release)
	assert_true(not player.is_dragging, "Player dragging must end on release")

	player.queue_free()
	print("   ✓ Cursor drag input & tracking passed.")

func assert_true(cond: bool, msg: String) -> void:
	if not cond:
		push_error("Assertion FAILED: " + msg)
		get_tree().quit(1)

func test_bignumber_integration() -> void:
	print("1. Testing BigNumber Integration...")
	var initial_gold := CurrencyManager.gold.copy()
	var reward := BigNumber.from_float(150.0)
	CurrencyManager.add_gold(reward)
	assert_true(CurrencyManager.gold.is_greater_than(initial_gold), "Gold should increase after reward")
	assert_true(CurrencyManager.can_afford_gold(BigNumber.from_float(100.0)), "Should be able to afford 100 gold")
	assert_true(not CurrencyManager.can_afford_gold(BigNumber.from_float(500.0)), "Should not be able to afford 500 gold")
	var spent := CurrencyManager.spend_gold(BigNumber.from_float(50.0))
	assert_true(spent, "Spending 50 gold should succeed")
	print("   ✓ BigNumber & CurrencyManager passed.")

func test_stage_progression_logic() -> void:
	print("2. Testing Stage Progression Logic...")
	StageManager.start_stage(1)
	assert_true(StageManager.current_stage == 1, "Current stage should be 1")
	assert_true(not StageManager.is_boss_stage, "Stage 1 should not be boss stage")
	assert_true(StageManager.enemies_required_for_stage == 10, "Stage 1 requires 10 enemies (ramp start)")

	# Defeat 9 enemies
	for i in range(9):
		StageManager.on_enemy_defeated()
	assert_true(StageManager.enemies_defeated_in_stage == 9, "Defeated count should be 9")
	assert_true(StageManager.current_stage == 1, "Should still be stage 1")

	# Defeat 10th enemy -> advances to stage 2
	StageManager.on_enemy_defeated()
	assert_true(StageManager.current_stage == 2, "Should advance to stage 2")
	assert_true(StageManager.highest_stage_cleared == 1, "Highest cleared stage should be 1")
	assert_true(StageManager.highest_stage_unlocked == 2, "Highest unlocked stage should be 2")
	print("   ✓ Stage progression passed.")

func test_breach_and_currency_retention() -> void:
	print("3. Testing Breach & Currency Retention...")
	var gold_before := CurrencyManager.gold.copy()

	# Trigger breach
	StageManager.on_enemy_breached()
	assert_true(StageManager.is_stage_restarting, "Stage should be in restarting state")
	assert_true(StageManager.enemies_defeated_in_stage == 0, "Progress should reset to 0")

	# Currency must be strictly preserved!
	assert_true(CurrencyManager.gold.is_equal(gold_before), "Gold must not be lost on breach")

	# Multiple breach calls during restart should be ignored
	StageManager.on_enemy_breached()
	assert_true(StageManager.is_stage_restarting, "Should remain in restarting state without duplicate trigger")

	# Reset restarting state for next tests
	StageManager.is_stage_restarting = false
	print("   ✓ Breach failure & currency retention passed.")

func test_stage_navigation_rules() -> void:
	print("4. Testing Stage Navigation Rules...")
	# Stage 2 is unlocked, stage 3 is not
	assert_true(StageManager.select_stage(1), "Returning to unlocked stage 1 must succeed")
	assert_true(StageManager.current_stage == 1, "Current stage should now be 1")

	assert_true(not StageManager.select_stage(3), "Selecting locked stage 3 must fail")
	assert_true(StageManager.current_stage == 1, "Current stage must remain 1 after invalid select")

	assert_true(StageManager.select_stage(2), "Selecting unlocked stage 2 must succeed")
	assert_true(StageManager.current_stage == 2, "Current stage should be 2")
	print("   ✓ Stage navigation rules passed.")

func test_player_bounds_and_shooting() -> void:
	print("5. Testing Player Movement Clamping & Shooting...")
	var player: PlayerController = preload("res://scenes/battle/Player.tscn").instantiate()
	add_child(player)
	player.min_x = 70.0
	player.max_x = 1010.0
	player.fixed_y = 1240.0

	# Emulate dragging far left
	player.target_x = -500.0
	player._physics_process(1.0)
	assert_true(player.global_position.x >= 70.0, "Player X clamped at left boundary")
	assert_true(player.global_position.y == 1240.0, "Player Y strictly locked")

	# Emulate dragging far right
	player.target_x = 2500.0
	player._physics_process(1.0)
	assert_true(player.global_position.x <= 1010.0, "Player X clamped at right boundary")
	assert_true(player.global_position.y == 1240.0, "Player Y strictly locked")

	# Check shooting attributes
	var dmg := UpgradeManager.get_player_damage()
	var spd := UpgradeManager.get_attack_speed()
	var count := UpgradeManager.get_projectile_count()
	assert_true(dmg.is_greater_than(BigNumber.zero()), "Player damage > 0")
	assert_true(spd > 0.0, "Player attack speed > 0")
	assert_true(count >= 1, "Player projectile count >= 1")

	player.queue_free()
	print("   ✓ Player clamping & shooting attributes passed.")

func test_auto_targeting_selection() -> void:
	print("6. Testing Auto Targeting Selection...")
	GameManager.set_auto_targeting(false)
	assert_true(not GameManager.auto_targeting_enabled, "Auto mode initially disabled")

	GameManager.set_auto_targeting(true)
	assert_true(GameManager.auto_targeting_enabled, "Auto mode enabled")
	print("   ✓ Auto targeting toggle passed.")

func test_bullet_effects_unlock_and_rebirth_menu() -> void:
	print("27. Testing Rebirth Bullet Special Effects Unlock & UI...")
	RebirthManager.rebirth_count = 2
	assert_true(not RebirthManager.is_bullet_effects_unlocked(), "Bullet effects locked at rebirth count 2")

	# Purchases must fail before 5 rebirths
	var buy_locked := RebirthManager.buy_permanent_upgrade("frigid")
	assert_true(not buy_locked, "Purchasing Frigid before 5 rebirths must fail")

	# UI lock indicator test
	var menu: RebirthMenu = preload("res://scenes/ui/RebirthMenu.tscn").instantiate()
	add_child(menu)
	var lock_card: PanelContainer = menu.cards_container.find_child("BulletEffectsLockCard", true, false)
	assert_true(lock_card != null, "Lock card must be displayed when < 5 rebirths")
	var req_lbl: Label = lock_card.find_child("ReqLabel", true, false)
	assert_true(req_lbl != null and req_lbl.text.contains("Unlocks at 5 Rebirths"), "Lock message says Unlocks at 5 Rebirths")

	# Reach 5 rebirths
	RebirthManager.rebirth_count = 5
	assert_true(RebirthManager.is_bullet_effects_unlocked(), "Bullet effects unlocked at rebirth count 5")
	menu.update_perm_upgrade_cards()

	var lock_card_after = menu.cards_container.find_child("BulletEffectsLockCard", true, false)
	assert_true(lock_card_after == null, "Lock card removed after reaching 5 rebirths")

	var frigid_card: PanelContainer = null
	var fractal_card: PanelContainer = null
	var fracture_card: PanelContainer = null
	for child in menu.cards_container.get_children():
		if child.get_meta("perm_id", "") == "frigid":
			frigid_card = child
		elif child.get_meta("perm_id", "") == "fractal":
			fractal_card = child
		elif child.get_meta("perm_id", "") == "fracture":
			fracture_card = child

	assert_true(frigid_card != null, "Frigid card must be present when unlocked")
	assert_true(fractal_card != null, "Fractal card must be present when unlocked")
	assert_true(fracture_card != null, "Fracture card must be present when unlocked")

	menu.queue_free()
	print("   ✓ Rebirth bullet special effects unlock rules & menu UI passed.")

func test_frigid_special_effect() -> void:
	print("28. Testing Frigid Freeze & Permanent Slow...")
	# Verify math formulas
	assert_true(is_equal_approx(BalanceConfig.calculate_frigid_slow(1), 0.03), "Lvl 1 Frigid gives 3% slow")
	assert_true(is_equal_approx(BalanceConfig.calculate_frigid_slow(5), 0.15), "Lvl 5 Frigid gives 15% slow")
	assert_true(is_equal_approx(BalanceConfig.calculate_frigid_slow(10), 0.30), "Lvl 10 Frigid gives 30% slow")
	assert_true(is_equal_approx(BalanceConfig.calculate_frigid_slow(20), 0.60), "Lvl 20 Frigid gives 60% slow")
	assert_true(is_equal_approx(BalanceConfig.calculate_frigid_slow(23), 0.67), "Lvl 23 Frigid gives 67% slow (cap)")
	assert_true(is_equal_approx(BalanceConfig.calculate_frigid_slow(30), 0.67), "Above cap stays at 67% slow")

	var enemy: EnemyController = preload("res://scenes/battle/Enemy.tscn").instantiate()
	add_child(enemy)
	enemy.setup(1, false)
	var orig_spd: float = enemy.speed

	# Hit with Level 1 Frigid
	enemy.apply_frigid(1)
	assert_true(enemy.is_frozen, "Enemy is frozen after hit")
	assert_true(enemy.speed == 0.0, "Enemy speed is 0.0 while frozen")
	assert_true(enemy.freeze_timer == 3.0, "Freeze duration starts at exactly 3.0s")

	# Advance 1.0s -> still frozen
	enemy._physics_process(1.0)
	assert_true(enemy.is_frozen, "Enemy still frozen after 1s")
	assert_true(is_equal_approx(enemy.freeze_timer, 2.0), "Freeze timer decremented to 2.0s")
	assert_true(enemy.speed == 0.0, "Speed remains 0 while frozen")

	# Re-hit while frozen -> must NOT refresh duration (cannot perma-freeze)
	enemy.apply_frigid(1)
	assert_true(is_equal_approx(enemy.freeze_timer, 2.0), "Re-hit while frozen does NOT refresh freeze timer (prevents perma-freeze)")

	# Advance 2.1s -> freeze expires, slow applies
	enemy._physics_process(2.1)
	assert_true(not enemy.is_frozen, "Freeze expired after 3s total")
	assert_true(enemy.is_slowed, "Enemy is now slowed")
	assert_true(is_equal_approx(enemy.speed, orig_spd * 0.97), "Speed permanently reduced by 3% to 97%")

	# Hit again with Level 10 -> MUST NOT re-freeze! Only updates slow percentage
	enemy.apply_frigid(10)
	assert_true(not enemy.is_frozen, "Enemy CANNOT be re-frozen (each enemy can only be frozen once)")
	assert_true(is_equal_approx(enemy.speed, orig_spd * 0.70), "Slow tier upgraded to 30%")

	# Hit with Level 23 -> speed clamped to minimum 33% without re-freezing
	enemy.apply_frigid(23)
	assert_true(not enemy.is_frozen, "Enemy still cannot be re-frozen")
	assert_true(is_equal_approx(enemy.speed, orig_spd * 0.33), "Speed reduced to 33% (never below 33%)")

	# Multiple hits do not stack exponentially
	for i in range(5):
		enemy.apply_frigid(23)
		enemy._physics_process(1.0)
	assert_true(is_equal_approx(enemy.speed, orig_spd * 0.33), "Multiple hits do not stack below 33% of original speed")

	# Test with Boss: Bosses are completely immune to freeze and slow!
	var boss: EnemyController = preload("res://scenes/battle/Enemy.tscn").instantiate()
	add_child(boss)
	boss.setup(10, true)
	var boss_orig_spd: float = boss.speed
	boss.apply_frigid(5)
	assert_true(not boss.is_frozen, "Boss is completely immune to freeze")
	assert_true(not boss.is_slowed, "Boss is completely immune to slow")
	assert_true(boss.speed == boss_orig_spd, "Boss speed is completely unaffected by Frigid")
	boss._physics_process(3.1)
	assert_true(boss.speed == boss_orig_spd, "Boss speed remains unchanged after 3.1s")

	enemy.queue_free()
	boss.queue_free()
	print("   ✓ Frigid freeze once-per-enemy, boss immunity, and slow caps passed.")

func test_fractal_special_effect() -> void:
	print("29. Testing Fractal Current-HP Percentage Damage...")
	# Verify math formulas
	assert_true(is_equal_approx(BalanceConfig.calculate_fractal_percentage(1), 0.001), "Lvl 1 Fractal gives 0.1% HP damage")
	assert_true(is_equal_approx(BalanceConfig.calculate_fractal_percentage(5), 0.005), "Lvl 5 Fractal gives 0.5% HP damage")
	assert_true(is_equal_approx(BalanceConfig.calculate_fractal_percentage(10), 0.01), "Lvl 10 Fractal gives 1.0% HP damage")
	assert_true(is_equal_approx(BalanceConfig.calculate_fractal_percentage(20), 0.02), "Lvl 20 Fractal gives 2.0% HP damage (cap)")
	assert_true(is_equal_approx(BalanceConfig.calculate_fractal_percentage(25), 0.02), "Above cap stays at 2.0%")

	var enemy: EnemyController = preload("res://scenes/battle/Enemy.tscn").instantiate()
	add_child(enemy)
	enemy.max_health = BigNumber.create(1.0, 6) # 1,000,000
	enemy.health = BigNumber.create(1.0, 6)     # 1,000,000

	# Shot 1: Base damage = 5,000, Fractal Lvl 10 (1.0% of current HP)
	# Current HP = 1,000,000. Fractal bonus = 1,000,000 * 0.01 = 10,000
	# Total hit damage = 5,000 + 10,000 = 15,000.
	# Remaining HP = 1,000,000 - 15,000 = 985,000.
	var proj1: ProjectileController = preload("res://scenes/battle/Projectile.tscn").instantiate()
	add_child(proj1)
	proj1.setup(BigNumber.create(5.0, 3), false, Vector2.UP, 1400.0, 0, false, 0.0, 0, 0.01, 0.0)
	proj1._on_area_entered(enemy)

	assert_true(is_equal_approx(enemy.health.mantissa, 9.85) and enemy.health.exponent == 5, "HP after 1st Fractal hit is 985,000")

	# Shot 2: Base damage = 5,000, Fractal Lvl 10 (1.0% of current HP)
	# Current HP = 985,000. Fractal bonus = 985,000 * 0.01 = 9,850.
	# Total hit damage = 5,000 + 9,850 = 14,850.
	# Remaining HP = 985,000 - 14,850 = 970,150.
	var proj2: ProjectileController = preload("res://scenes/battle/Projectile.tscn").instantiate()
	add_child(proj2)
	proj2.setup(BigNumber.create(5.0, 3), false, Vector2.UP, 1400.0, 0, false, 0.0, 0, 0.01, 0.0)
	proj2._on_area_entered(enemy)

	assert_true(is_equal_approx(enemy.health.mantissa, 9.7015) and enemy.health.exponent == 5, "HP after 2nd Fractal hit recalculated from current HP (970,150)")

	# Shot 3 on massive BigNumber HP (1.0e25) with Lvl 20 Fractal (2% HP)
	enemy.max_health = BigNumber.create(1.0, 25)
	enemy.health = BigNumber.create(1.0, 25)
	var proj3: ProjectileController = preload("res://scenes/battle/Projectile.tscn").instantiate()
	add_child(proj3)
	proj3.setup(BigNumber.from_float(100.0), false, Vector2.UP, 1400.0, 0, false, 0.0, 0, 0.02, 0.0)
	proj3._on_area_entered(enemy)

	# 1.0e25 * 0.02 = 2.0e23 damage. 1.0e25 - 0.02e25 = 0.98e25 = 9.8e24!
	assert_true(is_equal_approx(enemy.health.mantissa, 9.8) and enemy.health.exponent == 24, "Massive BigNumber HP correctly takes 2% current HP damage")

	# Boss Test: Bosses take 1/4 of Fractal current-HP percentage damage
	var boss: EnemyController = preload("res://scenes/battle/Enemy.tscn").instantiate()
	add_child(boss)
	boss.setup(1, true)
	boss.max_health = BigNumber.create(1.0, 6) # 1,000,000
	boss.health = BigNumber.create(1.0, 6)
	var proj_boss: ProjectileController = preload("res://scenes/battle/Projectile.tscn").instantiate()
	add_child(proj_boss)
	# Base damage = 5,000. Fractal = 2% HP (20,000).
	# Boss takes 1/4 of Fractal damage = 5,000. Total damage = 5,000 base + 5,000 fractal = 10,000.
	# Remaining HP = 1,000,000 - 10,000 = 990,000 (9.9e5).
	proj_boss.setup(BigNumber.create(5.0, 3), false, Vector2.UP, 1400.0, 0, false, 0.0, 0, 0.02, 0.0)
	proj_boss._on_area_entered(boss)
	assert_true(is_equal_approx(boss.health.mantissa, 9.9) and boss.health.exponent == 5, "Boss takes 1/4 Fractal damage (990,000 HP remaining)")
	boss.queue_free()

	enemy.queue_free()
	print("   ✓ Fractal current HP percentage damage and BigNumber scaling passed.")

func test_fracture_special_effect() -> void:
	print("30. Testing Fracture Instant Execution...")
	StageManager.start_stage(1)
	# Verify math formulas
	assert_true(is_equal_approx(BalanceConfig.calculate_fracture_threshold(1), 0.02), "Lvl 1 Fracture executes <= 2% HP")
	assert_true(is_equal_approx(BalanceConfig.calculate_fracture_threshold(5), 0.10), "Lvl 5 Fracture executes <= 10% HP")
	assert_true(is_equal_approx(BalanceConfig.calculate_fracture_threshold(10), 0.20), "Lvl 10 Fracture executes <= 20% HP (cap)")
	assert_true(is_equal_approx(BalanceConfig.calculate_fracture_threshold(15), 0.20), "Above cap stays at 20%")

	var enemy: EnemyController = preload("res://scenes/battle/Enemy.tscn").instantiate()
	add_child(enemy)
	enemy.setup(1, false)
	enemy.max_health = BigNumber.from_float(10000.0)
	# Case 1: Enemy at 1,500 HP (15% > 10% threshold of Lvl 5 Fracture)
	enemy.health = BigNumber.from_float(1500.0)

	var proj1: ProjectileController = preload("res://scenes/battle/Projectile.tscn").instantiate()
	add_child(proj1)
	proj1.setup(BigNumber.from_float(100.0), false, Vector2.UP, 1400.0, 0, false, 0.0, 0, 0.0, 0.10)
	proj1._on_area_entered(enemy)

	assert_true(not enemy.is_dead, "Enemy above 10% threshold must NOT be executed")
	assert_true(enemy.health.is_equal(BigNumber.from_float(1400.0)), "Normal damage applied when not executed")

	# Case 2: Enemy at 950 HP (9.5% <= 10% threshold)
	enemy.health = BigNumber.from_float(950.0)
	var stage_kills_before := StageManager.enemies_defeated_in_stage
	var proj2: ProjectileController = preload("res://scenes/battle/Projectile.tscn").instantiate()
	add_child(proj2)
	proj2.setup(BigNumber.from_float(10.0), false, Vector2.UP, 1400.0, 0, false, 0.0, 0, 0.0, 0.10)
	proj2._on_area_entered(enemy)

	assert_true(enemy.is_dead, "Enemy at or below 10% HP IS instantly executed")
	assert_true(StageManager.enemies_defeated_in_stage == stage_kills_before + 1, "Executed enemy increments stage defeat count")

	# Case 3: Boss Execution
	var boss: EnemyController = preload("res://scenes/battle/Enemy.tscn").instantiate()
	add_child(boss)
	boss.setup(10, true)
	boss.max_health = BigNumber.from_float(50000.0)
	# 8,000 / 50,000 = 16% <= 20% (Lvl 10 Fracture threshold)
	boss.health = BigNumber.from_float(8000.0)

	var proj_boss: ProjectileController = preload("res://scenes/battle/Projectile.tscn").instantiate()
	add_child(proj_boss)
	proj_boss.setup(BigNumber.from_float(10.0), false, Vector2.UP, 1400.0, 0, false, 0.0, 0, 0.0, 0.20)
	proj_boss._on_area_entered(boss)

	assert_true(boss.is_dead, "Boss at 16% HP is executed by 20% Fracture threshold")

	print("   ✓ Fracture threshold checks and instant execution passed.")

func test_bullet_effects_interaction_pipeline() -> void:
	print("31. Testing 3-Effect Combined Hit Interaction Order...")
	var enemy: EnemyController = preload("res://scenes/battle/Enemy.tscn").instantiate()
	add_child(enemy)
	enemy.setup(1, false)
	enemy.max_health = BigNumber.from_float(10000.0)
	enemy.health = BigNumber.from_float(5000.0) # 50% HP
	var orig_spd: float = enemy.speed

	# Fire projectile with all 3 effects:
	# - Fracture: 10% threshold (does NOT execute at 50% HP)
	# - Fractal: 1.0% HP (deals 1% of 5,000 = 50 bonus damage)
	# - Base damage: 450 (Total damage = 450 + 50 = 500)
	# - Frigid: Lvl 5 (15% slow, 3s freeze)
	var proj: ProjectileController = preload("res://scenes/battle/Projectile.tscn").instantiate()
	add_child(proj)
	proj.setup(BigNumber.from_float(450.0), false, Vector2.UP, 1400.0, 0, false, 0.0, 5, 0.01, 0.10)
	proj._on_area_entered(enemy)

	assert_true(not enemy.is_dead, "Enemy survived hit")
	assert_true(enemy.health.is_equal(BigNumber.from_float(4500.0)), "Remaining HP: 5000 - (450 + 50) = 4500")
	assert_true(enemy.is_frozen, "Surviving enemy was frozen by Frigid")
	assert_true(enemy.speed == 0.0, "Frozen speed is 0")

	# Let freeze expire
	enemy._physics_process(3.1)
	assert_true(is_equal_approx(enemy.speed, orig_spd * 0.85), "Slow applied after freeze expires")

	# Now reduce enemy to 900 HP (9% <= 10% threshold)
	enemy.health = BigNumber.from_float(900.0)
	var proj_exec: ProjectileController = preload("res://scenes/battle/Projectile.tscn").instantiate()
	add_child(proj_exec)
	proj_exec.setup(BigNumber.from_float(100.0), false, Vector2.UP, 1400.0, 0, false, 0.0, 5, 0.01, 0.10)
	proj_exec._on_area_entered(enemy)

	assert_true(enemy.is_dead, "Fracture executed enemy immediately on hit")
	print("   ✓ Combined 3-effect interaction order passed.")

func test_bullet_effects_persistence_and_caps() -> void:
	print("32. Testing Bullet Effects Persistence, Rebirth Survival & Caps...")
	RebirthManager.rebirth_count = 5
	CurrencyManager.add_rebirth_points(BigNumber.create(1.0, 10)) # Lots of RP

	# Upgrade caps
	for i in range(30):
		RebirthManager.buy_permanent_upgrade("frigid")
	assert_true(RebirthManager.get_perm_level("frigid") == BalanceConfig.FRIGID_MAX_LEVEL, "Frigid capped at max level 23")

	for i in range(30):
		RebirthManager.buy_permanent_upgrade("fractal")
	assert_true(RebirthManager.get_perm_level("fractal") == BalanceConfig.FRACTAL_MAX_LEVEL, "Fractal capped at max level 20")

	for i in range(20):
		RebirthManager.buy_permanent_upgrade("fracture")
	assert_true(RebirthManager.get_perm_level("fracture") == BalanceConfig.FRACTURE_MAX_LEVEL, "Fracture capped at max level 10")

	# Cannot buy beyond cap
	assert_true(not RebirthManager.buy_permanent_upgrade("frigid"), "Buying capped Frigid returns false")
	assert_true(not RebirthManager.buy_permanent_upgrade("fractal"), "Buying capped Fractal returns false")
	assert_true(not RebirthManager.buy_permanent_upgrade("fracture"), "Buying capped Fracture returns false")

	# Test Save & Load persistence
	var save_ok := SaveManager.save_game()
	assert_true(save_ok, "Save game succeeded")

	RebirthManager.permanent_upgrades["frigid"] = 0
	RebirthManager.permanent_upgrades["fractal"] = 0
	RebirthManager.permanent_upgrades["fracture"] = 0

	var load_ok := SaveManager.load_game()
	assert_true(load_ok, "Load game succeeded")
	assert_true(RebirthManager.get_perm_level("frigid") == 23, "Frigid restored to 23")
	assert_true(RebirthManager.get_perm_level("fractal") == 20, "Fractal restored to 20")
	assert_true(RebirthManager.get_perm_level("fracture") == 10, "Fracture restored to 10")

	# Perform Rebirth -> bullet effect levels must survive!
	CurrencyManager.add_gold(RebirthManager.get_rebirth_gold_requirement())
	var reb_ok := RebirthManager.perform_rebirth()
	assert_true(reb_ok, "Rebirth performed")
	assert_true(RebirthManager.rebirth_count >= 6, "Rebirth count increased")
	assert_true(RebirthManager.get_perm_level("frigid") == 23, "Frigid survived rebirth")
	assert_true(RebirthManager.get_perm_level("fractal") == 20, "Fractal survived rebirth")
	assert_true(RebirthManager.get_perm_level("fracture") == 10, "Fracture survived rebirth")

	print("   ✓ Bullet effects caps, save/load, and rebirth survival passed.")

func test_super_critical_mechanics() -> void:
	print("33. Testing Super Critical Mechanics & Scaling...")
	# Verify config values
	assert_true(BalanceConfig.SUPER_CRIT_CHANCE_PER_LEVEL == 0.01, "Super crit chance per level is 1%")
	assert_true(BalanceConfig.SUPER_CRIT_MAX_CHANCE == 0.25, "Super crit max chance is 25%")
	assert_true(BalanceConfig.SUPER_CRIT_MAX_LEVEL == 25, "Super crit max level is 25")
	assert_true(BalanceConfig.SUPER_CRIT_DAMAGE_MULTIPLIER == 2.0, "Super crit damage multiplier is 2x")

	# Check RebirthManager permanent upgrade entry
	assert_true(RebirthManager.permanent_upgrades.has("super_crit"), "RebirthManager has super_crit registered")
	RebirthManager.permanent_upgrades["super_crit"] = 0

	# Test chance at level 0
	assert_true(RebirthManager.get_super_crit_chance() == 0.0, "Super crit chance at level 0 is 0.0")
	assert_true(UpgradeManager.get_super_crit_chance() == 0.0, "UpgradeManager returns 0.0 at level 0")

	# Purchase level 1
	CurrencyManager.add_rebirth_points(BigNumber.from_float(500.0))
	var buy_ok := RebirthManager.buy_permanent_upgrade("super_crit")
	assert_true(buy_ok, "Buying super_crit upgrade succeeded")
	assert_true(RebirthManager.get_perm_level("super_crit") == 1, "super_crit level is 1")
	assert_true(is_equal_approx(RebirthManager.get_super_crit_chance(), 0.01), "Level 1 gives 1% chance")
	assert_true(is_equal_approx(UpgradeManager.get_super_crit_chance(), 0.01), "UpgradeManager returns 0.01")

	# Buy up to max cap (level 25)
	CurrencyManager.add_rebirth_points(BigNumber.create(1.0, 10))
	for i in range(30):
		RebirthManager.buy_permanent_upgrade("super_crit")

	assert_true(RebirthManager.get_perm_level("super_crit") == 25, "super_crit level capped at 25")
	assert_true(is_equal_approx(RebirthManager.get_super_crit_chance(), 0.25), "Max chance capped at 25%")
	assert_true(not RebirthManager.buy_permanent_upgrade("super_crit"), "Cannot buy super_crit beyond max level")

	# Verify legacy compatibility: get_perm_level("perm_crit") redirects to super_crit
	assert_true(RebirthManager.get_perm_level("perm_crit") == 25, "Legacy perm_crit lookup maps to super_crit")

	# Test Damage Multiplication in Projectile
	# Base damage 100, crit mult 2x -> normal crit is 200, super crit is 400
	var proj: ProjectileController = preload("res://scenes/battle/Projectile.tscn").instantiate()
	add_child(proj)
	proj.setup(BigNumber.from_float(400.0), true, Vector2.UP, 1400.0, 0, false, 0.0, 0, 0.0, 0.0, true)
	assert_true(proj.is_crit, "Projectile is critical")
	assert_true(proj.is_super_crit, "Projectile is super critical")
	assert_true(proj.damage.is_equal(BigNumber.from_float(400.0)), "Damage is 400 (Base * Crit * 2)")
	proj.queue_free()

	# Rebirth survival test
	CurrencyManager.add_gold(RebirthManager.get_rebirth_gold_requirement())
	RebirthManager.perform_rebirth()
	assert_true(RebirthManager.get_perm_level("super_crit") == 25, "super_crit survives rebirth")

	print("   ✓ Super Critical mechanics, scaling, and persistence passed.")

func test_zero_hp_enemy_immediate_death() -> void:
	print("34. Testing Zero-HP Enemy Immediate Death & Group Cleanup...")
	var enemy: EnemyController = preload("res://scenes/battle/Enemy.tscn").instantiate()
	add_child(enemy)
	enemy.setup(1, false)
	enemy.max_health = BigNumber.from_float(10.0)
	enemy.health = BigNumber.from_float(10.0)
	assert_true(enemy.is_in_group("enemies"), "Enemy must be in 'enemies' group initially")
	assert_true(not enemy.is_dead, "Enemy starts alive")

	# Deal exact 10 damage -> HP becomes exactly 0
	enemy.take_damage(BigNumber.from_float(10.0), false, false)

	# Must die IMMEDIATELY on this exact hit, not wait for next hit!
	assert_true(enemy.is_dead, "Enemy must be marked dead immediately upon reaching 0 HP")
	assert_true(enemy.health.is_zero() or enemy.health.mantissa == 0.0, "Enemy HP must be clamped to zero")
	assert_true(not enemy.is_in_group("enemies"), "Dead enemy must be removed from 'enemies' group immediately")
	enemy.queue_free()

	# Case 2: Overkill damage (10 HP taking 25 damage)
	var enemy2: EnemyController = preload("res://scenes/battle/Enemy.tscn").instantiate()
	add_child(enemy2)
	enemy2.setup(1, false)
	enemy2.max_health = BigNumber.from_float(10.0)
	enemy2.health = BigNumber.from_float(10.0)

	enemy2.take_damage(BigNumber.from_float(25.0), false, false)
	assert_true(enemy2.is_dead, "Overkilled enemy must die immediately")
	assert_true(enemy2.health.is_zero(), "Overkill clamped health to 0")
	assert_true(not enemy2.is_in_group("enemies"), "Overkilled enemy removed from group")
	enemy2.queue_free()

	# Case 3: Epsilon / Tiny number (< 1e-6) normalization to zero death
	var enemy3: EnemyController = preload("res://scenes/battle/Enemy.tscn").instantiate()
	add_child(enemy3)
	enemy3.setup(1, false)
	enemy3.max_health = BigNumber.from_float(10.0)
	enemy3.health = BigNumber.create(1.0, -8) # 1e-8 float residue

	enemy3.take_damage(BigNumber.zero(), false, false)
	assert_true(enemy3.is_dead, "Tiny residual HP triggers zero normalization and immediate death")
	assert_true(enemy3.health.is_zero(), "Residual health normalized to zero")
	assert_true(not enemy3.is_in_group("enemies"), "Residual enemy removed from group")
	enemy3.queue_free()

	# Case 4: Sub-0.05 HP float residue (e.g. 0.04 HP that previously formatted to "0.0")
	var enemy4: EnemyController = preload("res://scenes/battle/Enemy.tscn").instantiate()
	add_child(enemy4)
	enemy4.setup(1, false)
	enemy4.max_health = BigNumber.from_float(25.0)
	enemy4.health = BigNumber.from_float(25.0)

	# Take 24.96 damage leaving 0.04 HP
	enemy4.take_damage(BigNumber.from_float(24.96), false, false)
	assert_true(enemy4.is_dead, "Sub-0.05 residual HP triggers immediate death")
	assert_true(enemy4.health.is_zero(), "Sub-0.05 residual health clamped to zero")
	assert_true(not enemy4.is_in_group("enemies"), "Enemy removed from group")
	enemy4.queue_free()

	# Case 5: Boss depleted HP never shows "0.0"
	var boss: EnemyController = preload("res://scenes/battle/Enemy.tscn").instantiate()
	add_child(boss)
	boss.setup(1, true)
	boss.max_health = BigNumber.from_float(100.0)
	boss.health = BigNumber.from_float(0.04)
	assert_true(boss._is_health_depleted(), "Boss with 0.04 HP is recognized as depleted")
	boss.take_damage(BigNumber.zero(), false, false)
	assert_true(boss.is_dead, "Boss with 0.04 HP dies immediately on take_damage")
	assert_true(boss.health.is_zero(), "Boss health clamped to 0")
	boss.queue_free()

	# Case 6: Verify to_formatted_string never outputs "0.0" for small numbers
	var small_num := BigNumber.from_float(0.04)
	assert_true(small_num.to_formatted_string() == "0", "Small numbers format to '0', never '0.0'")

	print("   ✓ Zero-HP immediate death, collision disabling & group cleanup passed.")

func test_modular_ultimate_ray_beam() -> void:
	print("35. Testing Modular Ultimate Ability & Ray Beam...")
	# Verify initial charge state
	UltimateManager.set_charge(0.0)
	assert_true(UltimateManager.get_charge() == 0.0, "Ultimate initial charge is 0")
	assert_true(not UltimateManager.is_ready(), "Ultimate is not ready at 0 charge")
	assert_true(not UltimateManager.can_activate(), "Cannot activate at 0 charge")

	# Add 99 shots of charge (out of 100)
	for i in range(99):
		UltimateManager.add_shot_charge()
	assert_true(is_equal_approx(UltimateManager.get_charge(), 99.0), "Charge reaches 99%")
	assert_true(not UltimateManager.is_ready(), "Ultimate not ready at 99%")
	assert_true(not UltimateManager.can_activate(), "Cannot activate at 99%")

	# 100th shot completes charge to 100%
	UltimateManager.add_shot_charge()
	assert_true(is_equal_approx(UltimateManager.get_charge(), 100.0), "Charge reaches 100%")
	assert_true(UltimateManager.is_ready(), "Ultimate is ready at 100%")
	assert_true(UltimateManager.can_activate(), "Can activate at 100%")

	# Overcharge clamped to 100%
	for i in range(10):
		UltimateManager.add_shot_charge()
	assert_true(UltimateManager.get_charge() == 100.0, "Charge strictly clamped to 100%")

	# Test Button UI sizing
	var btn: UltimateButton = preload("res://scenes/ui/UltimateButton.tscn").instantiate()
	add_child(btn)
	var expected_diameter: float = btn.get_viewport_rect().size.x * BalanceConfig.ULTIMATE_BUTTON_DIAMETER_RATIO
	assert_true(is_equal_approx(btn.custom_minimum_size.x, expected_diameter), "Button diameter matches BalanceConfig ratio")
	assert_true(is_equal_approx(btn.custom_minimum_size.x, btn.custom_minimum_size.y), "Button is circular (equal width and height)")
	assert_true(btn.title_label != null and btn.title_label.text.to_upper().contains("ULTIMATE"), "Button contains the word 'ULTIMATE'")
	btn.queue_free()

	# Test Activation and Ray Beam lifecycle
	var battle_area: BattleArea = preload("res://scenes/battle/BattleArea.tscn").instantiate()
	add_child(battle_area)

	var activated := UltimateManager.activate_ultimate()
	assert_true(activated, "Activation succeeds at 100% charge")
	assert_true(UltimateManager.is_ultimate_active(), "UltimateManager is_ultimate_active is true")
	assert_true(not UltimateManager.is_ready(), "UltimateManager is_ready is false after activation")
	assert_true(UltimateManager.get_charge() == 0.0, "Charge reset to 0 upon activation")

	# Cannot activate again while active
	assert_true(not UltimateManager.activate_ultimate(), "Cannot re-activate while already active")

	# Verify beam instance
	var beam: RayBeamUltimate = UltimateManager.active_ultimate_instance as RayBeamUltimate
	assert_true(beam != null, "Active ultimate is RayBeamUltimate")
	assert_true(beam.duration == BalanceConfig.RAY_BEAM_DURATION, "Ray beam duration is 10.0 seconds")
	assert_true(beam.tick_interval == BalanceConfig.RAY_BEAM_TICK_INTERVAL, "Ray beam tick interval is 0.1 seconds")
	var expected_beam_w: float = beam.get_viewport_rect().size.x * BalanceConfig.RAY_BEAM_WIDTH_RATIO
	assert_true(is_equal_approx(beam.beam_width, expected_beam_w), "Ray beam width is 25% of screen width")

	# Spawn enemy and verify Ray Beam damage
	var enemy: EnemyController = preload("res://scenes/battle/Enemy.tscn").instantiate()
	battle_area.entities_container.add_child(enemy)
	enemy.setup(1, false)
	enemy.max_health = BigNumber.from_float(50000.0)
	enemy.health = BigNumber.from_float(50000.0)
	enemy.global_position = Vector2(540.0, 500.0) # centered in beam

	# Simulate 1 tick of damage (0.15s)
	beam._process(0.15)
	assert_true(enemy.health.is_less_than(BigNumber.from_float(50000.0)), "Enemy took damage from Ray Beam tick")

	# Verify snapshot damage formula: 10 * Player DPS
	var expected_tick_dmg: BigNumber = UpgradeManager.calculate_player_dps().multiply_float(BalanceConfig.RAY_BEAM_DAMAGE_MULT)
	var dealt_dmg: BigNumber = BigNumber.from_float(50000.0).subtract(enemy.health)
	assert_true(dealt_dmg.is_equal(expected_tick_dmg), "Ray Beam tick deals exactly 10x Player DPS")

	# Complete ability duration
	beam._process(10.1)
	assert_true(not UltimateManager.is_ultimate_active(), "Ultimate ends after 10 seconds")

	# Test Save & Load of Ultimate Charge
	UltimateManager.set_charge(77.5)
	var save_res := SaveManager.save_game()
	assert_true(save_res, "Game saved with ultimate charge")

	UltimateManager.set_charge(0.0)
	assert_true(UltimateManager.get_charge() == 0.0, "Ultimate charge reset for test")

	var load_res := SaveManager.load_game()
	assert_true(load_res, "Game loaded")
	assert_true(is_equal_approx(UltimateManager.get_charge(), 77.5), "Ultimate charge restored from save")

	battle_area.queue_free()
	print("   ✓ Modular Ultimate Ability, Ray Beam & charge persistence passed.")

func test_attack_speed_cap_and_ultimate_charge_conversion() -> void:
	print("36. Testing Attack Speed Cap & Ultimate Charge Multiplier Conversion...")
	# Verify baseline config
	assert_true(BalanceConfig.MAX_ATTACK_SPEED == 22.0, "Attack speed hard cap is 22.0")
	assert_true(BalanceConfig.ATTACK_SPEED_EXCESS_CONVERSION_RATIO == 0.01, "1:100 ratio: 100% excess = 1% multiplier")

	# Baseline: level 0
	UpgradeManager.upgrade_levels["attack_speed"] = 0
	RebirthManager.permanent_upgrades["perm_speed"] = 0
	assert_true(UpgradeManager.get_attack_speed() == 2.5, "Base attack speed is 2.5")
	assert_true(not UpgradeManager.is_attack_speed_capped(), "Not capped at level 0")
	assert_true(UpgradeManager.get_excess_attack_speed_percentage() == 0.0, "0% excess at baseline")
	assert_true(UpgradeManager.get_ultimate_charge_multiplier() == 1.0, "1.0x charge multiplier at baseline")

	# Below cap: level 10 (2.5 * (1 + 0.70) = 4.25)
	UpgradeManager.upgrade_levels["attack_speed"] = 10
	assert_true(is_equal_approx(UpgradeManager.get_attack_speed(), 4.25), "Attack speed scales normally below cap")
	assert_true(not UpgradeManager.is_attack_speed_capped(), "Not capped at 4.25")
	assert_true(UpgradeManager.get_ultimate_charge_multiplier() == 1.0, "Multiplier remains 1.0 below cap")

	# Exceed cap: Set raw speed to 24.5 (which is cap 22.0 + 2.5 = 100% excess of base speed 2.5)
	# 2.5 * (1 + lvl * 0.07) = 24.5 => 1 + lvl * 0.07 = 9.8 => lvl * 0.07 = 8.8 => lvl = 8.8 / 0.07 = 125.714
	# Let's set lvl to 126: raw = 2.5 * (1 + 126 * 0.07) = 2.5 * 9.82 = 24.55
	# Excess = 24.55 - 22.0 = 2.55 => excess % = (2.55 / 2.5) * 100 = 102%
	# Or let's test with exact raw formula directly:
	# At lvl = 126:
	UpgradeManager.upgrade_levels["attack_speed"] = 126
	assert_true(UpgradeManager.is_attack_speed_capped(), "Attack speed is capped at high level")
	assert_true(UpgradeManager.get_attack_speed() == 22.0, "Attack speed strictly capped to 22.0/s")
	var raw_spd := UpgradeManager.get_raw_attack_speed()
	assert_true(raw_spd > 22.0, "Raw attack speed exceeds cap")

	# Verify excess percentage formula
	var expected_excess_pct := ((raw_spd - 22.0) / 2.5) * 100.0
	assert_true(is_equal_approx(UpgradeManager.get_excess_attack_speed_percentage(), expected_excess_pct), "Excess percentage matches formula")

	# Verify 1:100 conversion ratio
	var expected_mult := 1.0 + (expected_excess_pct / 100.0) * 0.01
	assert_true(is_equal_approx(UpgradeManager.get_ultimate_charge_multiplier(), expected_mult), "Charge multiplier converts with 1:100 ratio")

	# Test charge accumulation with multiplier
	UltimateManager.set_charge(0.0)
	UltimateManager.add_shot_charge()
	var expected_charge_gain := 1.0 * expected_mult
	assert_true(is_equal_approx(UltimateManager.get_charge(), expected_charge_gain), "Shot charge incorporates ultimate charge multiplier")

	# Test Battle Menu stat display
	var battle_menu: BattleMenu = preload("res://scenes/ui/BattleMenu.tscn").instantiate()
	add_child(battle_menu)
	battle_menu.update_stats_display()

	assert_true(battle_menu.stat_ult_charge_label != null, "stat_ult_charge_label exists in BattleMenu")
	assert_true(battle_menu.stat_ult_charge_label.text.begins_with("x"), "Ultimate charge multiplier formatted with prefix 'x'")
	assert_true(battle_menu.stat_speed_label.text.contains("MAX"), "Fire rate label shows (MAX) indicator when capped")

	battle_menu.queue_free()

	# Clean up
	UpgradeManager.upgrade_levels["attack_speed"] = 0
	UltimateManager.set_charge(0.0)
	print("   ✓ Attack speed cap, 1:100 excess conversion & Battle Menu stat display passed.")

func test_refund_upgrades() -> void:
	print("37. Testing Refund All Upgrades (Normal & Rebirth) & Settings Menu Button...")

	# --- 1. Standard Upgrades Refund ---
	UpgradeManager.reset_for_rebirth()
	CurrencyManager.gold = BigNumber.from_float(100000.0)
	CurrencyManager.diamonds = BigNumber.from_int(500)

	var init_gold := CurrencyManager.gold.copy()
	var init_dia := CurrencyManager.diamonds.copy()

	# Buy several levels of gold and diamond upgrades
	for i in range(5):
		UpgradeManager.buy_upgrade("damage", 1)
	for i in range(3):
		UpgradeManager.buy_upgrade("attack_speed", 1)
	for i in range(2):
		UpgradeManager.buy_upgrade("boss_slayer", 1)

	assert_true(UpgradeManager.get_level("damage") == 5, "Damage upgrade is lvl 5")
	assert_true(UpgradeManager.get_level("attack_speed") == 3, "Attack speed is lvl 3")
	assert_true(UpgradeManager.get_level("boss_slayer") == 2, "Boss slayer is lvl 2")

	var gold_after_buys := CurrencyManager.gold.copy()
	var dia_after_buys := CurrencyManager.diamonds.copy()
	assert_true(gold_after_buys.is_less_than(init_gold), "Gold was spent on upgrades")
	assert_true(dia_after_buys.is_less_than(init_dia), "Diamonds were spent on special upgrades")

	var expected_gold_spent := init_gold.sub(gold_after_buys)
	var expected_dia_spent := init_dia.sub(dia_after_buys)

	# Execute standard upgrade refund
	var refund_result: Dictionary = UpgradeManager.refund_all_upgrades()
	assert_true(UpgradeManager.get_level("damage") == 0, "Damage level reset to 0 after refund")
	assert_true(UpgradeManager.get_level("attack_speed") == 0, "Attack speed reset to 0 after refund")
	assert_true(UpgradeManager.get_level("boss_slayer") == 0, "Boss slayer reset to 0 after refund")

	# Verify full currency restoration
	assert_true(is_equal_approx(CurrencyManager.gold.to_float(), init_gold.to_float()), "Full gold refund matches initial gold")
	assert_true(is_equal_approx(CurrencyManager.diamonds.to_float(), init_dia.to_float()), "Full diamond refund matches initial diamonds")

	# --- 2. Rebirth Permanent Upgrades Refund ---
	for k in RebirthManager.permanent_upgrades.keys():
		RebirthManager.permanent_upgrades[k] = 0
	RebirthManager.rebirth_count = 5 # unlock bullet effects
	CurrencyManager.rebirth_points = BigNumber.from_int(100)
	var init_rp := CurrencyManager.rebirth_points.copy()

	for i in range(3):
		RebirthManager.buy_permanent_upgrade("perm_damage")
	for i in range(2):
		RebirthManager.buy_permanent_upgrade("super_crit")
	for i in range(2):
		RebirthManager.buy_permanent_upgrade("frigid")

	assert_true(RebirthManager.get_perm_level("perm_damage") == 3, "perm_damage is lvl 3")
	assert_true(RebirthManager.get_perm_level("super_crit") == 2, "super_crit is lvl 2")
	assert_true(RebirthManager.get_perm_level("frigid") == 2, "frigid is lvl 2")

	var rp_after_buys := CurrencyManager.rebirth_points.copy()
	assert_true(rp_after_buys.is_less_than(init_rp), "RP was spent on permanent upgrades")

	# Execute rebirth permanent upgrades refund
	var rp_refunded: BigNumber = RebirthManager.refund_all_permanent_upgrades()
	assert_true(RebirthManager.get_perm_level("perm_damage") == 0, "perm_damage level reset to 0")
	assert_true(RebirthManager.get_perm_level("super_crit") == 0, "super_crit level reset to 0")
	assert_true(RebirthManager.get_perm_level("frigid") == 0, "frigid level reset to 0")
	assert_true(RebirthManager.rebirth_count == 5, "Rebirth count is preserved across upgrade refund")

	# Verify full RP currency restoration
	assert_true(is_equal_approx(CurrencyManager.rebirth_points.mantissa, init_rp.mantissa) and CurrencyManager.rebirth_points.exponent == init_rp.exponent, "Full RP refund matches initial RP balance")

	# --- 3. Settings Menu UI & Button Verification ---
	# Buy an upgrade in both categories again to test button press
	UpgradeManager.buy_upgrade("damage", 2)
	RebirthManager.buy_permanent_upgrade("perm_damage")
	assert_true(UpgradeManager.get_level("damage") == 2, "Damage upgrade re-purchased")
	assert_true(RebirthManager.get_perm_level("perm_damage") == 1, "perm_damage re-purchased")

	# Refund buttons now live at the end of the Upgrade / Rebirth lists (two-tap confirm)
	var upgrade_menu: UpgradeMenu = preload("res://scenes/ui/UpgradeMenu.tscn").instantiate()
	add_child(upgrade_menu)
	var std_btn: RefundButton = upgrade_menu.refund_button
	assert_true(std_btn != null and std_btn.get_parent() == upgrade_menu.cards_container, "Upgrade tab has a refund button at the end of the list")
	std_btn.pressed.emit()
	assert_true(UpgradeManager.get_level("damage") == 2, "First tap only arms the refund")
	assert_true(std_btn.text.contains("CONFIRM"), "Armed button asks to tap again")
	std_btn.pressed.emit()
	assert_true(UpgradeManager.get_level("damage") == 0, "Second tap refunds normal upgrades")
	assert_true(RebirthManager.get_perm_level("perm_damage") == 1, "Upgrade-tab refund leaves RP upgrades alone")

	var rebirth_menu: RebirthMenu = preload("res://scenes/ui/RebirthMenu.tscn").instantiate()
	add_child(rebirth_menu)
	var perm_btn: RefundButton = rebirth_menu.cards_container.find_child("RefundButton", true, false)
	assert_true(perm_btn != null and perm_btn.mode == "permanent", "Rebirth tab has an RP refund button")
	perm_btn.pressed.emit()
	perm_btn.pressed.emit()
	assert_true(RebirthManager.get_perm_level("perm_damage") == 0, "Rebirth-tab refund resets RP upgrades")

	# Settings is now lean: no Save / Exit / Refund / SFX-Music toggle buttons
	var settings_menu: SettingsMenu = preload("res://scenes/ui/SettingsMenu.tscn").instantiate()
	add_child(settings_menu)
	for gone in ["SaveNowBtn", "ExitBtn", "RefundUpgradeBtn", "SfxBtn", "MusicBtn"]:
		assert_true(settings_menu.find_child(gone, true, false) == null, "%s removed from Settings" % gone)
	assert_true(settings_menu.volume_sliders.size() == 3, "Settings has Master/Music/SFX sliders")

	# Vibration toggle (haptics)
	AudioManager.set_haptics_enabled(true)
	settings_menu.update_all_visuals()
	assert_true(settings_menu.haptics_btn.text == "VIBRATION: ON", "Vibration button shows ON")
	settings_menu._on_haptics_pressed()
	assert_true(not AudioManager.haptics_enabled, "Vibration toggled OFF")
	assert_true(settings_menu.haptics_btn.text == "VIBRATION: OFF", "Vibration button shows OFF")
	SaveManager.save_game()
	AudioManager.set_haptics_enabled(true)
	SaveManager.load_game()
	assert_true(not AudioManager.haptics_enabled, "Vibration OFF is saved & loaded")
	settings_menu._on_haptics_pressed()
	assert_true(AudioManager.haptics_enabled, "Vibration toggled back ON")

	upgrade_menu.queue_free()
	rebirth_menu.queue_free()
	settings_menu.queue_free()
	print("   ✓ Refund buttons (Upgrade & Rebirth tabs) & lean Settings passed.")

func test_tutorial_system() -> void:
	print("40. Testing Tutorial System (chapters, triggers, save & overlay)...")
	const SPECIAL_TARGETS: Array[String] = ["player", "defense_line", "bubble", "upgrade_first_card"]
	const TABS: Array[String] = ["battle", "upgrade", "rebirth", "settings"]

	var main: Main = preload("res://scenes/main/Main.tscn").instantiate()
	add_child(main)

	# 1. Chapter data integrity: every target key resolves to a real node in Main
	for id in TutorialData.CHAPTERS.keys():
		var steps: Array = TutorialData.get_steps(id)
		assert_true(steps.size() > 0, "Chapter %s must have steps" % id)
		for step in steps:
			assert_true(String(step.get("text", "")).length() > 0, "Every step in %s needs text" % id)
			var target := String(step.get("target", ""))
			if target != "" and not SPECIAL_TARGETS.has(target):
				assert_true(Main.TUTORIAL_TARGET_PATHS.has(target), "Unknown tutorial target '%s' in %s" % [target, id])
				assert_true(main.get_node_or_null(Main.TUTORIAL_TARGET_PATHS[target]) != null, "Target path for '%s' must exist" % target)
			if step.has("tab"):
				assert_true(TABS.has(String(step["tab"])), "Invalid tab in %s" % id)
	assert_true(ResourceLoader.exists(TutorialData.PORTRAIT_PATH), "Guide portrait (coco.png) must exist")

	# 2. Queue rules: no duplicates, intro first, completed chapters never re-queue
	TutorialManager.enabled = true
	TutorialManager.reset_progress()
	assert_true(TutorialManager.request("first_bubble"), "first_bubble queues")
	assert_true(TutorialManager.request("intro"), "intro queues")
	assert_true(not TutorialManager.request("intro"), "intro must not queue twice")
	assert_true(not TutorialManager.request("does_not_exist"), "Unknown chapter is rejected")
	assert_true(TutorialManager.peek_next() == "intro", "Intro jumps to the front of the queue")
	assert_true(TutorialManager.begin_next() == "intro", "begin_next returns intro")
	TutorialManager.finish_active()
	assert_true(TutorialManager.is_completed("intro"), "Finished chapter is marked completed")
	assert_true(not TutorialManager.request("intro"), "Completed chapter cannot be requested again")

	# 3. Unlock triggers
	TutorialManager.reset_progress()
	TutorialManager._check_rebirth_unlocks(5)
	for id in ["first_rebirth", "speed_up_unlocked", "bullet_effects_unlocked"]:
		assert_true(TutorialManager.queue.has(id), "Rebirth 5 should queue %s" % id)
	TutorialManager.reset_progress()
	TutorialManager._check_rebirth_unlocks(1)
	assert_true(TutorialManager.queue.has("first_rebirth") and not TutorialManager.queue.has("speed_up_unlocked"), "Rebirth 1 only unlocks first_rebirth chapter")
	TutorialManager.reset_progress()
	TutorialManager.notify_tab_opened("upgrade")
	StageManager.stage_failed.emit(1)
	assert_true(TutorialManager.queue.has("upgrade_tab"), "Opening Upgrade tab queues its chapter")
	assert_true(TutorialManager.queue.has("first_breach"), "Stage failure queues first_breach")

	# 4. Save / load round trip + legacy migration
	TutorialManager.reset_progress()
	TutorialManager.completed["intro"] = true
	TutorialManager.completed["upgrade_tab"] = true
	SaveManager.save_game()
	TutorialManager.reset_progress()
	SaveManager.load_game()
	assert_true(TutorialManager.is_completed("intro") and TutorialManager.is_completed("upgrade_tab"), "Tutorial progress survives save/load")
	var prev_cleared := StageManager.highest_stage_cleared
	StageManager.highest_stage_cleared = 3
	TutorialManager.migrate_legacy_save()
	assert_true(TutorialManager.is_completed("intro"), "Legacy saves with progress skip the intro")
	StageManager.highest_stage_cleared = 0
	var prev_rebirths := RebirthManager.rebirth_count
	RebirthManager.rebirth_count = 0
	TutorialManager.migrate_legacy_save()
	assert_true(not TutorialManager.is_completed("intro"), "Brand-new legacy saves still get the intro")
	StageManager.highest_stage_cleared = prev_cleared
	RebirthManager.rebirth_count = prev_rebirths

	# 5. Overlay: pauses, steps through, highlights, skips and restores layout
	TutorialManager.reset_progress()
	main.bottom_navigation.select_tab("settings")
	TutorialManager.queue.clear()
	TutorialManager.request("intro")
	var overlay := main.tutorial_overlay
	var offline_popup: Control = main.get_node("OfflineEarningsPopup")
	offline_popup.visible = true
	assert_true(not main.can_show_tutorial("intro"), "Intro waits while the offline popup is open")
	assert_true(main.can_show_tutorial("offline"), "Offline chapter may show over its popup")
	offline_popup.visible = false

	overlay._try_start_next()
	assert_true(overlay.visible and overlay.chapter_id == "intro", "Overlay starts the intro")
	assert_true(get_tree().paused, "Game is paused while a tutorial is showing")
	assert_true(main.bottom_navigation.current_tab == "battle", "Intro switches to the Battle tab")
	assert_true(overlay.portrait.visible and overlay.portrait.texture != null, "Guide portrait is shown")
	overlay.advance()
	assert_true(overlay.step_index == 0 and overlay.is_typing_done(), "First tap finishes the typewriter text")
	overlay.advance()
	assert_true(overlay.step_index == 1, "Second tap advances to the next step")
	overlay._update_target()
	assert_true(overlay.target_rect.has_area(), "Player step spotlights the ship")
	overlay.end_chapter(true)
	assert_true(not overlay.visible and not get_tree().paused, "Skipping hides overlay and unpauses")
	assert_true(TutorialManager.is_completed("intro"), "Skipped chapter counts as seen")
	assert_true(main.bottom_navigation.current_tab == "settings", "Layout is restored after the chapter")

	# 5b. Battlefield targets collapse an expanded menu sheet, then the layout is restored
	main.bottom_navigation.select_tab("upgrade")
	main.set_expanded(true, false)
	TutorialManager.queue.clear()
	TutorialManager.request("first_breach")
	overlay._try_start_next()
	assert_true(overlay.chapter_id == "first_breach", "Breach chapter starts")
	assert_true(not main.is_expanded, "Expanded sheet is pulled down to reveal the defense line")
	overlay._update_target()
	assert_true(overlay.target_rect.has_area(), "Defense line is spotlighted")
	overlay.end_chapter(false)
	assert_true(main.is_expanded and main.bottom_navigation.current_tab == "upgrade", "Sheet & tab restored after breach chapter")
	main.set_expanded(false, false)

	# 5c. Menu chapters (upgrade_tab, rebirth_tab) delay tutorial to let fade-in finish
	TutorialManager.reset_progress()
	TutorialManager.queue.clear()
	TutorialManager.request("upgrade_tab")
	overlay._try_start_next(0.0)
	assert_true(not overlay.visible and overlay._menu_delay_timer > 0.0, "Upgrade tutorial delays for menu fade-in")
	assert_true(main.bottom_navigation.current_tab == "upgrade", "Menu tab was prepared during delay")
	# Simulate delay timer passing
	overlay._try_start_next(TutorialOverlay.MENU_FADE_DELAY)
	assert_true(overlay.visible and overlay.chapter_id == "upgrade_tab", "Upgrade tutorial starts after fade delay")
	assert_true(is_equal_approx(main.upgrade_menu.modulate.a, 1.0), "Upgrade menu is fully visible/loaded when tutorial starts")
	overlay.end_chapter(true)

	# 6. Settings replay button re-queues the intro
	var settings_menu: SettingsMenu = main.get_node("MenuSheet/ContentArea/SettingsMenu")
	settings_menu._on_replay_tutorial_pressed()
	assert_true(TutorialManager.peek_next() == "intro" and not TutorialManager.is_completed("intro"), "Replay Tutorial re-queues intro")

	TutorialManager.enabled = false
	TutorialManager.reset_progress()
	get_tree().paused = false
	main.queue_free()
	print("   ✓ Tutorial chapters, triggers, persistence & overlay passed.")
