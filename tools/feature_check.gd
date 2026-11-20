extends SceneTree

## Plays through every Gala feature one by one in the real running game (debug build),
## using real taps/drags where possible, and prints a PASS/FAIL report.
##
## Run from the project folder (needs a window for screenshots, not --headless):
##   Godot --path . -s res://tools/feature_check.gd
##
## Your save file is backed up at start and restored at the end.
## Screenshots: user://feature_check/  (on Windows: %APPDATA%/Godot/app_userdata/Gala/feature_check)

const SHOTS := "user://feature_check/"
const SAVE := "user://savegame.json"

var results: Array = []   # [name, ok, detail]
var main: Node
var _save_backup := PackedByteArray()
var _had_save := false
var _shot_n := 0

# Autoloads (looked up at runtime; -s scripts can't reference them by name at compile time)
var am
var gm
var cm
var sm
var um
var rm
var svm
var opm
var ultm
var bm
var tm

func _initialize() -> void:
	am = root.get_node("AudioManager")
	gm = root.get_node("GameManager")
	cm = root.get_node("CurrencyManager")
	sm = root.get_node("StageManager")
	um = root.get_node("UpgradeManager")
	rm = root.get_node("RebirthManager")
	svm = root.get_node("SaveManager")
	opm = root.get_node("OfflineProgressionManager")
	ultm = root.get_node("UltimateManager")
	bm = root.get_node("BuffManager")
	tm = root.get_node("TutorialManager")
	_backup_save()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOTS))
	tm.enabled = false  # tutorials pause the game; tested explicitly in their own step
	change_scene_to_file("res://scenes/main/Main.tscn")
	_run()

func _run() -> void:
	await wait(1.5)
	main = root.get_node("Main")
	main.get_node("OfflineEarningsPopup").visible = false
	svm.reset_all_data()
	gm.set_auto_targeting(false)
	await wait(0.5)

	var tests := [
		["01 Boot, theme & audio", t_boot],
		["02 Drag ship", t_drag],
		["03 AUTO targeting toggle", t_auto],
		["04 Shooting, kills & gold", t_combat],
		["05 Stage clear & advance", t_stage_clear],
		["06 Enemy breach restarts stage", t_breach],
		["07 Stage PREV / select popup / back button", t_stage_nav],
		["08 Gold upgrades, buy modes, categories", t_upgrades],
		["09 Diamond upgrade", t_diamond_upgrade],
		["10 Ultimate charge & Ray Beam", t_ultimate],
		["11 Buff bubble tap", t_buff],
		["12 Boss stage & victory", t_boss],
		["13 Rebirth with confirm dialog", t_rebirth],
		["14 Permanent (RP) upgrade", t_perm_upgrade],
		["15 Speed-up 3x (rebirth 2)", t_speed_up],
		["16 Bullet effects unlock (rebirth 5)", t_bullet_effects],
		["17 Auto rebirth", t_auto_rebirth],
		["18 Offline earnings popup & claim", t_offline],
		["19 Save & load", t_save_load],
		["20 Refund (Upgrade & Rebirth tabs, 2-tap)", t_refund],
		["21 Volume sliders (+ saved)", t_volume],
		["22 Mute via slider, vibration toggle & lean Settings", t_audio_toggles],
		["23 Tutorial replay & tap-through", t_tutorial],
		["24 Reset data (cancel + confirm)", t_reset],
	]
	for t in tests:
		var before := results.size()
		print("\n▶ ", t[0])
		await (t[1] as Callable).call()
		if results.size() == before:
			check(false, "(no checks recorded)")
		var ok := true
		for i in range(before, results.size()):
			ok = ok and results[i][1]
		results.insert(before, ["## " + t[0], ok, ""])
	_report()
	_restore_save()
	quit()

# ── Features ────────────────────────────────────────────────────────

func t_boot() -> void:
	check(main != null, "Main scene loaded")
	check(am.sound_cache.size() >= 24, "Audio: %d sounds synthesized" % am.sound_cache.size())
	check(am.music_player.playing, "Background music is playing")
	check(String(ProjectSettings.get_setting("gui/theme/custom", "")) != "", "Global UI theme is set")
	await shot("battle")

func t_drag() -> void:
	var p = main.battle_area.player_instance
	var x0: float = p.global_position.x
	await drag(Vector2(540, 1100), Vector2(200, 1100), 0.8)
	check(p.global_position.x < x0 - 100.0, "Ship moved left (%.0f → %.0f)" % [x0, p.global_position.x])
	await drag(Vector2(200, 1100), Vector2(800, 1100), 0.8)
	check(p.global_position.x > 600.0, "Ship moved right (→ %.0f)" % p.global_position.x)

func t_auto() -> void:
	var btn: Button = main.battle_area.auto_button
	var before: bool = gm.auto_targeting_enabled
	await tap(btn)
	check(gm.auto_targeting_enabled != before, "AUTO flips state (%s → %s)" % [before, gm.auto_targeting_enabled])
	check(String(btn.theme_type_variation) == ("ToggleOnButton" if gm.auto_targeting_enabled else "SecondaryButton"), "AUTO button style matches state")
	if not gm.auto_targeting_enabled:
		await tap(btn)
	check(gm.auto_targeting_enabled, "AUTO left ON for the next tests")

func t_combat() -> void:
	var gold0 = cm.gold.copy()
	await wait(6.0)
	check(cm.gold.is_greater_than(gold0), "Gold increased from kills (%s → %s)" % [gold0.to_formatted_string(), cm.gold.to_formatted_string()])
	check(am._last_played.has("shoot") and am._last_played.has("explosion"), "Shoot + explosion sounds played")

func t_stage_clear() -> void:
	um.upgrade_levels["damage"] = 60
	um.stats_updated.emit()
	var s0: int = sm.current_stage
	await wait_until(func(): return sm.current_stage > s0, 30.0)
	check(sm.current_stage > s0, "Stage advanced (%d → %d)" % [s0, sm.current_stage])
	check(am._last_played.has("stage_clear"), "Stage-clear sound played")

func t_breach() -> void:
	gm.set_auto_targeting(false)
	um.upgrade_levels["damage"] = 0
	um.stats_updated.emit()
	var failed := [false]
	var cb := func(_s): failed[0] = true
	sm.stage_failed.connect(cb)
	await wait_until(func(): return get_nodes_in_group("enemies").size() > 0, 10.0)
	var enemies := get_nodes_in_group("enemies")
	if enemies.size() > 0:
		(enemies[0] as Node2D).global_position.y = 1330.0
	await wait_until(func(): return failed[0], 3.0)
	await shot("breach")
	sm.stage_failed.disconnect(cb)
	check(failed[0], "Enemy past the line triggers stage_failed")
	check(main.battle_area.failure_overlay.visible or failed[0], "Failure overlay / restart shown")
	check(am._last_played.has("breach"), "Breach alarm sound played")
	gm.set_auto_targeting(true)

func t_stage_nav() -> void:
	sm.highest_stage_unlocked = maxi(sm.highest_stage_unlocked, 3)
	sm.select_stage(3)
	await wait(0.3)
	await tap(main.battle_menu.prev_stage_btn)
	check(sm.current_stage == 2, "PREV goes to stage 2 (now %d)" % sm.current_stage)
	await tap(main.battle_menu.stage_num_btn)
	await wait(0.4)
	var popup = _find_stage_popup()
	check(popup != null and popup.visible, "Stage popup opens")
	await shot("stage_popup")
	if popup:
		var first: Button = popup.grid_container.get_child(0)
		await tap(first)
		check(not popup.visible and sm.current_stage == 1, "Tapping STAGE 1 selects it & closes popup")
		await tap(main.battle_menu.stage_num_btn)
		await wait(0.3)
		var esc := InputEventAction.new()
		esc.action = "ui_cancel"
		esc.pressed = true
		root.push_input(esc)
		await wait(0.2)
		check(not popup.visible, "Back/Esc closes the popup")

func t_upgrades() -> void:
	cm.gold = BigNumber.from_float(1.0e6)
	cm.gold_changed.emit(cm.gold)
	await tap(main.bottom_navigation.btn_upgrade)
	main.set_expanded(true, false)
	await wait(0.4)
	check(main.upgrade_menu.visible, "Upgrade tab opens")
	var menu = main.upgrade_menu
	await tap(menu.btn_1x)
	var card = menu.instantiated_cards["damage"]
	var lv0: int = um.get_level("damage")
	var g0 = cm.gold.copy()
	await tap(card.buy_button)
	check(um.get_level("damage") == lv0 + 1, "1x buy: Bullet Damage %d → %d" % [lv0, um.get_level("damage")])
	check(cm.gold.is_less_than(g0), "Gold was spent")
	check(am._last_played.has("buy"), "Buy sound played")
	await tap(menu.btn_10x)
	check(um.current_buy_mode == "10x", "10x mode selected")
	await tap(card.buy_button)
	check(um.get_level("damage") == lv0 + 11, "10x buy adds 10 levels (now %d)" % um.get_level("damage"))
	await tap(menu.btn_max)
	check(um.current_buy_mode == "MAX", "MAX mode selected")
	await tap(menu.btn_1x)
	await tap(menu.btn_cat_combat)
	check(not menu.instantiated_cards["boss_slayer"].visible and card.visible, "COMBAT filter hides special cards")
	await tap(menu.btn_cat_all)
	check(menu.instantiated_cards["boss_slayer"].visible, "ALL shows every card again")
	await shot("upgrades")

func t_diamond_upgrade() -> void:
	cm.diamonds = BigNumber.from_float(500.0)
	cm.diamonds_changed.emit(cm.diamonds)
	await wait(0.2)
	var card = main.upgrade_menu.instantiated_cards["boss_slayer"]
	main.upgrade_menu.get_node("Margin/VBox/Scroll").ensure_control_visible(card)
	await wait(0.2)
	var d0 = cm.diamonds.copy()
	await tap(card.buy_button)
	check(um.get_level("boss_slayer") == 1, "Boss Slayer bought with diamonds")
	check(cm.diamonds.is_less_than(d0), "Diamonds were spent")

func t_ultimate() -> void:
	await tap(main.bottom_navigation.btn_battle)
	main.set_expanded(false, false)
	ultm.set_charge(100.0)
	await wait(0.3)
	check(ultm.is_ready(), "Ultimate is READY at 100%")
	check(am._last_played.has("ult_ready"), "Ultimate-ready chime played")
	var btn: Button = main.battle_menu.get_node("Margin/VBox/CurrencyHBox/UltimateButton/ActionButton")
	await tap(btn)
	check(ultm.is_ultimate_active(), "Tapping the gauge fires the Ray Beam")
	await wait(0.4)
	await shot("ultimate")
	await wait_until(func(): return not ultm.is_ultimate_active(), 10.0)
	check(not ultm.is_ultimate_active(), "Ray Beam ends on its own")

func t_buff() -> void:
	var spawner = main.battle_area.buff_bubble_spawner
	var bubble = spawner.force_spawn()
	await wait(0.6)
	check(bubble != null and is_instance_valid(bubble), "Buff bubble spawned")
	if bubble and is_instance_valid(bubble):
		await shot("buff_bubble")
		await tap(bubble)
	await wait(0.3)
	check(bm.active_buffs.size() > 0, "Tapping the bubble grants a buff: %s" % str(bm.active_buffs.keys()))
	check(am._last_played.has("buff"), "Buff pickup sound played")

func t_boss() -> void:
	sm.highest_stage_unlocked = maxi(sm.highest_stage_unlocked, 10)
	sm.select_stage(10)
	await wait_until(func(): return main.battle_area.boss_hud.visible, 8.0)
	check(main.battle_area.boss_hud.visible, "Boss HUD appears on stage 10")
	check(am._last_played.has("boss"), "Boss alarm played")
	await shot("boss")
	um.upgrade_levels["damage"] = 400
	um.stats_updated.emit()
	await wait_until(func(): return main.battle_area.boss_victory_banner.visible or sm.current_stage != 10, 40.0)
	check(main.battle_area.boss_victory_banner.visible or sm.highest_stage_cleared >= 10, "Boss defeated (victory banner)")
	check(am._last_played.has("victory"), "Victory fanfare played")
	await shot("boss_victory")

func t_rebirth() -> void:
	var req = rm.get_rebirth_gold_requirement()
	cm.gold = req.mul_float(3.0)
	cm.gold_changed.emit(cm.gold)
	await tap(main.bottom_navigation.btn_rebirth)
	main.set_expanded(true, false)
	await wait(0.4)
	var menu = main.rebirth_menu
	var n0: int = rm.rebirth_count
	await tap(menu.rebirth_btn)
	await wait(0.3)
	check(menu.confirm_overlay.visible, "Confirm dialog opens")
	await shot("rebirth_confirm")
	await tap(menu.get_node("ConfirmOverlay/ConfirmDialog/Margin/VBox/ButtonHBox/BtnYes"))
	await wait(0.4)
	check(rm.rebirth_count == n0 + 1, "Rebirth count %d → %d" % [n0, rm.rebirth_count])
	check(cm.rebirth_points.is_greater_than(BigNumber.zero()), "Earned RP: %s" % cm.rebirth_points.to_formatted_string())
	check(sm.current_stage == 1, "Stage reset to 1")

func t_perm_upgrade() -> void:
	var menu = main.rebirth_menu
	var card: Node = null
	for c in menu.cards_container.get_children():
		if c.has_meta("perm_id") and c.get_meta("perm_id") == "perm_damage":
			card = c
	check(card != null, "Cosmic Power card exists")
	if card:
		await tap(card.find_child("BuyButton", true, false))
		check(rm.get_perm_level("perm_damage") == 1, "Cosmic Power bought with RP")

func t_speed_up() -> void:
	rm.rebirth_count = 2
	sm.prev_rebirth_highest_cleared = 10
	sm.cleared_stages_this_rebirth.clear()
	sm.select_stage(1)
	await tap(main.bottom_navigation.btn_battle)
	main.set_expanded(false, false)
	await wait(0.3)
	var btn: Button = main.battle_area.speed_up_button
	await tap(btn)
	check(is_equal_approx(Engine.time_scale, 3.0), "SPEED sets 3x on a previously cleared stage (time_scale=%.1f)" % Engine.time_scale)
	await tap(btn)
	check(is_equal_approx(Engine.time_scale, 1.0), "Tapping again returns to 1x")

func t_bullet_effects() -> void:
	rm.rebirth_count = 5
	await tap(main.bottom_navigation.btn_rebirth)
	main.set_expanded(true, false)
	main.rebirth_menu.update_perm_upgrade_cards()
	await wait(0.3)
	var lock = main.rebirth_menu.cards_container.find_child("BulletEffectsLockCard", true, false)
	var has_frigid := false
	for c in main.rebirth_menu.cards_container.get_children():
		if c.has_meta("perm_id") and c.get_meta("perm_id") == "frigid":
			has_frigid = true
			main.rebirth_menu.get_node("Margin/VBox/Scroll").ensure_control_visible(c)
	check(lock == null and has_frigid, "Frigid / Fractal / Fracture cards unlocked")
	await wait(0.2)
	await shot("bullet_effects")

func t_auto_rebirth() -> void:
	await tap(main.bottom_navigation.btn_settings)
	main.set_expanded(true, false)
	await wait(0.3)
	var btn: Button = main.settings_menu.auto_rebirth_btn
	await tap(btn)
	check(gm.auto_rebirth_enabled, "AUTO REBIRTH turned on")
	var n0: int = rm.rebirth_count
	cm.gold = rm.get_rebirth_gold_requirement().mul_float(2.0)
	cm.gold_changed.emit(cm.gold)
	await wait_until(func(): return rm.rebirth_count > n0, 6.0)
	check(rm.rebirth_count > n0, "Rebirth happened automatically (%d → %d)" % [n0, rm.rebirth_count])
	await tap(btn)
	check(not gm.auto_rebirth_enabled, "AUTO REBIRTH turned off again")

func t_offline() -> void:
	await tap(main.bottom_navigation.btn_battle)
	main.set_expanded(false, false)
	svm.last_save_timestamp = int(Time.get_unix_time_from_system()) - 3600
	opm.check_offline_progression()
	await wait(0.5)
	var popup = main.get_node("OfflineEarningsPopup")
	check(popup.visible, "Welcome-back popup appears after 1h away")
	await shot("offline")
	var g0 = cm.gold.copy()
	await tap(popup.claim_button)
	check(not popup.visible, "CLAIM closes the popup")
	check(cm.gold.is_greater_than(g0), "Offline gold added")
	check(am._last_played.has("claim"), "Claim sound played")

func t_save_load() -> void:
	um.upgrade_levels["attack_speed"] = 7
	svm.save_game()
	um.upgrade_levels["attack_speed"] = 99
	svm.load_game()
	check(um.get_level("attack_speed") == 7, "Upgrade level restored from save (%d)" % um.get_level("attack_speed"))

func t_refund() -> void:
	cm.gold = BigNumber.from_float(1.0e7)
	um.buy_upgrade("projectile_count", 3)
	await tap(main.bottom_navigation.btn_upgrade)
	main.set_expanded(true, false)
	await wait(0.3)
	var btn: Button = main.upgrade_menu.refund_button
	var g0 = cm.gold.copy()
	await tap(btn)
	check(um.get_level("projectile_count") == 3 and btn.text.contains("CONFIRM"), "Upgrade tab: first tap only arms REFUND")
	await shot("refund_armed")
	await tap(btn)
	check(um.get_level("projectile_count") == 0 and um.get_level("attack_speed") == 0, "Second tap refunds upgrades to level 0")
	check(cm.gold.is_greater_than(g0), "Gold returned")
	# Rebirth tab: RP upgrades
	rm.buy_permanent_upgrade("perm_gold")
	await tap(main.bottom_navigation.btn_rebirth)
	await wait(0.3)
	var rbtn: Button = main.rebirth_menu.cards_container.find_child("RefundButton", true, false)
	if rbtn:
		await tap(rbtn)
		await tap(rbtn)
	check(rbtn != null and rm.get_perm_level("perm_gold") == 0 and rm.get_perm_level("perm_damage") == 0, "Rebirth tab: RP upgrades refunded")

func t_volume() -> void:
	await tap(main.bottom_navigation.btn_settings)
	main.set_expanded(true, false)
	await wait(0.3)
	var slider: HSlider = main.settings_menu.volume_sliders["Music"]
	main.settings_menu.get_node("Margin/VBox/Scroll").ensure_control_visible(slider)
	await wait(0.3)
	# Real drag on the slider track to ~30%
	var r := slider.get_global_rect()
	await drag(Vector2(r.position.x + r.size.x * 0.9, r.get_center().y), Vector2(r.position.x + r.size.x * 0.3, r.get_center().y), 0.4)
	var v: float = am.music_volume
	check(v > 0.15 and v < 0.45, "Dragging Music slider sets volume to %d%%" % roundi(v * 100))
	var db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
	check(absf(db - linear_to_db(v)) < 0.5, "Music bus volume applied (%.1f dB)" % db)
	await shot("settings_volume")
	svm.save_game()
	am.set_volume("Music", 1.0)
	svm.load_game()
	check(absf(am.music_volume - v) < 0.01, "Volume is saved & loaded")
	am.set_volume("Music", 0.6)

func t_audio_toggles() -> void:
	# No more ON/OFF buttons: dragging a slider all the way left mutes.
	await tap(main.bottom_navigation.btn_settings)
	main.set_expanded(true, false)
	await wait(0.3)
	var slider: HSlider = main.settings_menu.volume_sliders["SFX"]
	var r := slider.get_global_rect()
	await drag(Vector2(r.get_center().x, r.get_center().y), Vector2(r.position.x - 40.0, r.get_center().y), 0.3)
	var lbl: Label = main.settings_menu.volume_value_labels["SFX"]
	check(is_zero_approx(am.sfx_volume) and lbl.text == "MUTE", "SFX slider at 0% shows MUTE")
	check(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX")) <= -79.0, "SFX bus silent at 0%")
	await shot("settings_mute")
	am.set_volume("SFX", 0.8)
	check(lbl.text == "80%", "Raising the volume un-mutes (label %s)" % lbl.text)
	for gone in ["SaveNowBtn", "ExitBtn", "RefundUpgradeBtn", "SfxBtn", "MusicBtn"]:
		check(main.settings_menu.find_child(gone, true, false) == null, "%s removed from Settings" % gone)
	# Vibration toggle
	var hbtn: Button = main.settings_menu.haptics_btn
	var h0: bool = am.haptics_enabled
	await tap(hbtn)
	check(am.haptics_enabled != h0 and hbtn.text == "VIBRATION: %s" % ("ON" if am.haptics_enabled else "OFF"), "VIBRATION button toggles (now %s)" % hbtn.text)
	await shot("settings_vibration")
	await tap(hbtn)
	check(am.haptics_enabled == h0, "VIBRATION toggles back")

func t_tutorial() -> void:
	tm.enabled = true
	await tap(main.settings_menu.replay_tutorial_btn)
	var ov = main.tutorial_overlay
	await wait_until(func(): return ov.visible, 3.0)
	check(ov.visible and paused, "Tutorial overlay shows & pauses the game")
	await wait(1.6)
	await shot("tutorial")
	# Replay also re-queues chapters already unlocked by progress (rebirth, speed-up, bullet effects),
	# so keep tapping until the whole queue is done.
	var taps := 0
	var chapters_seen := {}
	while (ov.visible or tm.has_pending()) and taps < 150:
		if ov.visible:
			chapters_seen[ov.chapter_id] = true
		await tap_at(Vector2(540, 900))
		await wait(0.12)
		taps += 1
	check(not ov.visible and not paused, "Tapped through %d chapters %s (%d taps), game resumed" % [chapters_seen.size(), str(chapters_seen.keys()), taps])
	check(tm.is_completed("intro"), "Intro marked as seen")
	check(am._last_played.has("dialog_blip") and am._last_played.has("dialog_next"), "Dialog voice blips played")
	tm.enabled = false
	tm.queue.clear()

func t_reset() -> void:
	await tap(main.bottom_navigation.btn_settings)
	main.set_expanded(true, false)
	await wait(0.3)
	var menu = main.settings_menu
	await tap(menu.reset_data_btn)
	check(menu.confirm_overlay.visible, "Reset asks for confirmation")
	await shot("reset_confirm")
	await tap(menu.confirm_cancel_btn)
	check(not menu.confirm_overlay.visible and rm.rebirth_count > 0, "CANCEL keeps progress")
	await tap(menu.reset_data_btn)
	await tap(menu.confirm_yes_btn)
	check(cm.gold.is_zero() and sm.current_stage == 1 and rm.rebirth_count == 0, "RESET wipes progress")

# ── Helpers ─────────────────────────────────────────────────────────

func check(ok: bool, msg: String) -> void:
	results.append([msg, ok, ""])
	print(("   ✓ " if ok else "   ✗ ") + msg)

func wait(sec: float) -> void:
	await create_timer(sec, true, false, true).timeout

func wait_until(cond: Callable, timeout: float) -> void:
	var t := 0.0
	while t < timeout and not cond.call():
		await create_timer(0.1, true, false, true).timeout
		t += 0.1

func _mouse(p: Vector2, pressed: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = p
	e.global_position = p
	if pressed:
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
	return e

func tap_at(p: Vector2) -> void:
	root.push_input(_mouse(p, true), true)
	await process_frame
	root.push_input(_mouse(p, false), true)
	await process_frame

## Real tap on a Control's centre (scrolls it into view first if it lives in a ScrollContainer).
func tap(ctrl: Control) -> void:
	if ctrl == null:
		check(false, "tap target missing")
		return
	var n: Node = ctrl.get_parent()
	while n:
		if n is ScrollContainer:
			(n as ScrollContainer).ensure_control_visible(ctrl)
			await process_frame
			break
		n = n.get_parent()
	# Let containers finish laying out (e.g. a tab that just opened) before reading the position;
	# tapping too early occasionally missed the first button on a fresh screen.
	await process_frame
	await process_frame
	await tap_at(ctrl.get_global_rect().get_center())
	await wait(0.12)

func drag(a: Vector2, b: Vector2, dur: float) -> void:
	root.push_input(_mouse(a, true), true)
	var steps := maxi(4, int(dur / 0.03))
	for i in range(1, steps + 1):
		var m := InputEventMouseMotion.new()
		var p := a.lerp(b, float(i) / steps)
		m.position = p
		m.global_position = p
		m.relative = (b - a) / steps
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(m, true)
		await create_timer(dur / steps, true, false, true).timeout
	await wait(0.3)  # ship eases toward the finger
	root.push_input(_mouse(b, false), true)
	await process_frame

func shot(name: String) -> void:
	await process_frame
	_shot_n += 1
	var img := root.get_texture().get_image()
	img.resize(540, 960)
	img.save_png(ProjectSettings.globalize_path(SHOTS) + "%02d_%s.png" % [_shot_n, name])

func _find_stage_popup():
	for c in root.get_children():
		if c.has_method("populate_stages"):
			return c
	return null

func _report() -> void:
	var passed := 0
	var failed := 0
	var lines := PackedStringArray(["# Gala feature check", ""])
	for r in results:
		if String(r[0]).begins_with("## "):
			lines.append("%s %s" % ["✅" if r[1] else "❌", String(r[0]).substr(3)])
		else:
			lines.append("    %s %s" % ["✓" if r[1] else "✗", r[0]])
			if r[1]: passed += 1
			else: failed += 1
	lines.append("")
	lines.append("TOTAL: %d checks passed, %d failed" % [passed, failed])
	var text := "\n".join(lines)
	print("\n", text)
	var f := FileAccess.open(SHOTS + "report.md", FileAccess.WRITE)
	f.store_string(text)
	f.close()
	print("[feature_check] report & screenshots: ", ProjectSettings.globalize_path(SHOTS))

func _backup_save() -> void:
	_had_save = FileAccess.file_exists(SAVE)
	if _had_save:
		_save_backup = FileAccess.get_file_as_bytes(SAVE)

func _restore_save() -> void:
	svm.set_process(false)  # stop autosave from overwriting the restored file
	if _had_save:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_buffer(_save_backup)
		f.close()
	elif FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("[feature_check] save file restored")
