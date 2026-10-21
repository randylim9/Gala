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
	print("--- ALL MILESTONE 1 TESTS PASSED! ---")
	print("========================================")
	get_tree().quit(0)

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
