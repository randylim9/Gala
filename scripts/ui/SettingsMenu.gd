class_name SettingsMenu
extends Control

## Settings menu managing SFX, Music, Auto Rebirth, Manual Save, Reset, and Safe Exit.

@onready var sfx_toggle_btn: Button = $Margin/VBox/Scroll/ContentVBox/AudioBox/Margin/VBox/SfxBtn
@onready var music_toggle_btn: Button = $Margin/VBox/Scroll/ContentVBox/AudioBox/Margin/VBox/MusicBtn

@onready var auto_rebirth_btn: Button = $Margin/VBox/Scroll/ContentVBox/AutomationBox/Margin/VBox/AutoRebirthBtn

@onready var save_now_btn: Button = $Margin/VBox/Scroll/ContentVBox/DataBox/Margin/VBox/SaveNowBtn
@onready var save_feedback_label: Label = $Margin/VBox/Scroll/ContentVBox/DataBox/Margin/VBox/SaveFeedbackLabel
@onready var replay_tutorial_btn: Button = $Margin/VBox/Scroll/ContentVBox/DataBox/Margin/VBox/ReplayTutorialBtn
@onready var refund_upgrade_btn: Button = $Margin/VBox/Scroll/ContentVBox/DataBox/Margin/VBox/RefundUpgradeBtn
@onready var refund_feedback_label: Label = $Margin/VBox/Scroll/ContentVBox/DataBox/Margin/VBox/RefundFeedbackLabel
@onready var debug_bubble_btn: Button = $Margin/VBox/Scroll/ContentVBox/DataBox/Margin/VBox/DebugBubbleBtn
@onready var reset_data_btn: Button = $Margin/VBox/Scroll/ContentVBox/DataBox/Margin/VBox/ResetDataBtn

@onready var exit_game_btn: Button = $Margin/VBox/Scroll/ContentVBox/ExitBox/Margin/VBox/ExitBtn

@onready var confirm_overlay: Control = $ConfirmOverlay
@onready var confirm_yes_btn: Button = $ConfirmOverlay/Dialog/Margin/VBox/HBox/BtnYes
@onready var confirm_cancel_btn: Button = $ConfirmOverlay/Dialog/Margin/VBox/HBox/BtnCancel

func _ready() -> void:
	sfx_toggle_btn.pressed.connect(_on_sfx_toggle_pressed)
	music_toggle_btn.pressed.connect(_on_music_toggle_pressed)
	auto_rebirth_btn.pressed.connect(_on_auto_rebirth_pressed)
	save_now_btn.pressed.connect(_on_save_now_pressed)
	replay_tutorial_btn.pressed.connect(_on_replay_tutorial_pressed)
	refund_upgrade_btn.pressed.connect(_on_refund_upgrade_pressed)
	debug_bubble_btn.pressed.connect(_on_debug_bubble_pressed)
	reset_data_btn.pressed.connect(_on_reset_data_pressed)
	exit_game_btn.pressed.connect(_on_exit_game_pressed)

	confirm_yes_btn.pressed.connect(_on_confirm_reset_yes)
	confirm_cancel_btn.pressed.connect(_on_confirm_reset_cancel)

	confirm_overlay.visible = false
	save_feedback_label.visible = false
	refund_feedback_label.visible = false
	update_all_visuals()

func update_all_visuals() -> void:
	# Audio
	sfx_toggle_btn.text = "SOUND EFFECTS: %s" % ("ON" if AudioManager.sfx_enabled else "OFF")
	sfx_toggle_btn.modulate = Color(0.3, 1.0, 0.6) if AudioManager.sfx_enabled else Color(0.7, 0.7, 0.7)

	music_toggle_btn.text = "BACKGROUND MUSIC: %s" % ("ON" if AudioManager.music_enabled else "OFF")
	music_toggle_btn.modulate = Color(0.3, 1.0, 0.6) if AudioManager.music_enabled else Color(0.7, 0.7, 0.7)

	# Automation
	auto_rebirth_btn.text = "AUTO REBIRTH: %s" % ("ON" if GameManager.auto_rebirth_enabled else "OFF")
	auto_rebirth_btn.modulate = Color(1.0, 0.85, 0.3) if GameManager.auto_rebirth_enabled else Color(0.7, 0.7, 0.7)

func _on_sfx_toggle_pressed() -> void:
	AudioManager.play_sfx("click")
	AudioManager.set_sfx_enabled(not AudioManager.sfx_enabled)
	update_all_visuals()

func _on_music_toggle_pressed() -> void:
	AudioManager.play_sfx("click")
	AudioManager.set_music_enabled(not AudioManager.music_enabled)
	update_all_visuals()

func _on_auto_rebirth_pressed() -> void:
	AudioManager.play_sfx("click")
	GameManager.toggle_auto_rebirth()
	update_all_visuals()

func _on_save_now_pressed() -> void:
	AudioManager.play_sfx("click")
	SaveManager.save_game()
	save_feedback_label.visible = true
	save_feedback_label.text = "✓ Game Saved Successfully!"
	get_tree().create_timer(2.0).timeout.connect(func():
		if is_instance_valid(save_feedback_label):
			save_feedback_label.visible = false
	)

func _on_refund_upgrade_pressed() -> void:
	AudioManager.play_sfx("upgrade")
	UpgradeManager.refund_all_upgrades()
	RebirthManager.refund_all_permanent_upgrades()
	SaveManager.save_game()

	refund_feedback_label.visible = true
	refund_feedback_label.text = "✓ Upgrades Refunded Successfully!"
	get_tree().create_timer(2.5).timeout.connect(func():
		if is_instance_valid(refund_feedback_label):
			refund_feedback_label.visible = false
	)

func _on_debug_bubble_pressed() -> void:
	AudioManager.play_sfx("click")
	var battle_area := get_tree().root.find_child("BattleArea", true, false)
	if battle_area and is_instance_valid(battle_area.buff_bubble_spawner):
		battle_area.buff_bubble_spawner.force_spawn()

func _on_replay_tutorial_pressed() -> void:
	AudioManager.play_sfx("click")
	# Forget every seen chapter: the intro plays now, the rest re-appear as their features come up.
	TutorialManager.reset_progress()
	TutorialManager.request("intro")
	TutorialManager.check_progress_unlocks()
	SaveManager.save_game()

func _on_reset_data_pressed() -> void:
	AudioManager.play_sfx("click")
	confirm_overlay.visible = true

func _on_confirm_reset_yes() -> void:
	AudioManager.play_sfx("click")
	confirm_overlay.visible = false
	SaveManager.reset_all_data()
	update_all_visuals()

func _on_confirm_reset_cancel() -> void:
	AudioManager.play_sfx("click")
	confirm_overlay.visible = false

func _on_exit_game_pressed() -> void:
	SaveManager.save_game()
	get_tree().quit()
