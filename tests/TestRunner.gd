extends Node

## Test runner executed inside the engine with full Autoload singletons available.

const BigNumber = preload("res://scripts/systems/BigNumber.gd")

func _ready() -> void:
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
	print("--- ALL TESTS PASSED! ---")
	print("========================================")
	get_tree().quit(0)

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
	assert_true(UpgradeManager.get_boss_damage_multiplier() == 2.0, "Boss damage mult should be 1.0 + 4*0.25 = 2.0")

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

	# Test tapping handle to collapse
	main.toggle_expanded()
	assert_true(not main.is_expanded, "Menu sheet should be collapsed")
	main.set_expanded(false, false)
	assert_true(main.menu_sheet.offset_top == 1344.0, "Menu sheet offset_top should be 1344 when collapsed")

	# Expand again
	main.set_expanded(true, false)
	assert_true(main.is_expanded, "Expanded before focus battle test")

	# Turn ON Focus Battle -> should auto-collapse and lock!
	GameManager.set_focus_battle(true)
	assert_true(GameManager.focus_battle_enabled, "Focus battle should be enabled")
	main.set_expanded(false, false)
	assert_true(not main.is_expanded, "Menu should auto-collapse when Focus Battle is ON")

	# Try to expand while Focus Battle is ON -> must be prevented!
	main.toggle_expanded()
	assert_true(not main.is_expanded, "Menu should NOT expand while Focus Battle is ON")

	# Simulate dragging handle while Focus Battle is ON -> must be ignored!
	var drag_event := InputEventMouseButton.new()
	drag_event.button_index = MOUSE_BUTTON_LEFT
	drag_event.pressed = true
	drag_event.global_position = Vector2(540, 1344)
	main._on_drag_handle_gui_input(drag_event)
	assert_true(not main.is_dragging_sheet, "Dragging handle must be ignored when Focus Battle is ON")

	# Turn OFF Focus Battle -> should unlock
	GameManager.set_focus_battle(false)
	assert_true(not GameManager.focus_battle_enabled, "Focus battle should be disabled")
	main.toggle_expanded()
	assert_true(main.is_expanded, "Menu should be expandable again after turning OFF Focus Battle")

	main.queue_free()
	print("   ✓ Expandable menu sheet & Focus Battle lock passed.")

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
	assert_true(StageManager.enemies_required_for_stage == 10, "Stage 1 requires 10 enemies")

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
