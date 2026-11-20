class_name SettingsMenu
extends Control

## Mobile settings: volume sliders, Auto Rebirth, Replay Tutorial and Reset.
## (Saving is automatic; refunds live in the Upgrade / Rebirth tabs; no Exit button on mobile.)

@onready var audio_vbox: VBoxContainer = $Margin/VBox/Scroll/ContentVBox/AudioBox/Margin/VBox
@onready var haptics_btn: Button = $Margin/VBox/Scroll/ContentVBox/AudioBox/Margin/VBox/HapticsBtn
@onready var auto_rebirth_btn: Button = $Margin/VBox/Scroll/ContentVBox/AutomationBox/Margin/VBox/AutoRebirthBtn
@onready var replay_tutorial_btn: Button = $Margin/VBox/Scroll/ContentVBox/DataBox/Margin/VBox/ReplayTutorialBtn
@onready var reset_data_btn: Button = $Margin/VBox/Scroll/ContentVBox/DataBox/Margin/VBox/ResetDataBtn

@onready var confirm_overlay: Control = $ConfirmOverlay
@onready var confirm_yes_btn: Button = $ConfirmOverlay/Dialog/Margin/VBox/HBox/BtnYes
@onready var confirm_cancel_btn: Button = $ConfirmOverlay/Dialog/Margin/VBox/HBox/BtnCancel

func _ready() -> void:
	haptics_btn.pressed.connect(_on_haptics_pressed)
	auto_rebirth_btn.pressed.connect(_on_auto_rebirth_pressed)
	replay_tutorial_btn.pressed.connect(_on_replay_tutorial_pressed)
	reset_data_btn.pressed.connect(_on_reset_data_pressed)
	confirm_yes_btn.pressed.connect(_on_confirm_reset_yes)
	confirm_cancel_btn.pressed.connect(_on_confirm_reset_cancel)

	confirm_overlay.visible = false
	_build_volume_sliders()
	audio_vbox.move_child(haptics_btn, -1)  # vibration toggle sits under the volume sliders
	AudioManager.volumes_changed.connect(sync_volume_sliders)
	update_all_visuals()

func update_all_visuals() -> void:
	haptics_btn.text = "VIBRATION: %s" % ("ON" if AudioManager.haptics_enabled else "OFF")
	haptics_btn.theme_type_variation = &"ToggleOnButton" if AudioManager.haptics_enabled else &"SecondaryButton"
	auto_rebirth_btn.text = "AUTO REBIRTH: %s" % ("ON" if GameManager.auto_rebirth_enabled else "OFF")
	auto_rebirth_btn.theme_type_variation = &"ToggleOnButton" if GameManager.auto_rebirth_enabled else &"SecondaryButton"

## Turns all vibration (hits, explosions, boss, rebirth...) on/off. Saved with the game settings.
func _on_haptics_pressed() -> void:
	AudioManager.set_haptics_enabled(not AudioManager.haptics_enabled)
	AudioManager.play_sfx("toggle_on" if AudioManager.haptics_enabled else "toggle_off")
	if AudioManager.haptics_enabled:
		AudioManager.play_haptic(40)  # short buzz so the player feels it's back on
	SaveManager.save_game()
	update_all_visuals()

func _on_auto_rebirth_pressed() -> void:
	GameManager.toggle_auto_rebirth()
	AudioManager.play_sfx("toggle_on" if GameManager.auto_rebirth_enabled else "toggle_off")
	update_all_visuals()

# ── Volume sliders (0% = muted) ─────────────────────────────────────

const VOLUME_BUSES: Array[String] = ["Master", "Music", "SFX"]
const VOLUME_LABELS: Dictionary = {"Master": "MASTER", "Music": "MUSIC", "SFX": "EFFECTS"}
var volume_sliders: Dictionary = {}   # bus -> HSlider
var volume_value_labels: Dictionary = {}

## Built in code so every row (label, slider, %) stays consistent.
func _build_volume_sliders() -> void:
	for bus in VOLUME_BUSES:
		var row := HBoxContainer.new()
		row.name = "Volume" + bus
		row.add_theme_constant_override("separation", 14)
		row.custom_minimum_size = Vector2(0, 76)

		var lbl := Label.new()
		lbl.text = VOLUME_LABELS[bus]
		lbl.custom_minimum_size = Vector2(230, 0)
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(lbl)

		var slider := HSlider.new()
		slider.name = "Slider"
		slider.min_value = 0.0
		slider.max_value = 100.0
		slider.step = 5.0
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.custom_minimum_size = Vector2(0, 64)  # tall hit area for thumbs
		slider.focus_mode = Control.FOCUS_NONE
		slider.value = AudioManager.get_volume(bus) * 100.0
		slider.value_changed.connect(_on_volume_changed.bind(bus))
		# Short preview blip when the finger lifts, so the player hears the new level.
		slider.drag_ended.connect(func(_changed: bool): AudioManager.play_sfx("tap"))
		row.add_child(slider)

		var val := Label.new()
		val.custom_minimum_size = Vector2(110, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		val.theme_type_variation = &"ValueLabel"
		row.add_child(val)

		audio_vbox.add_child(row)
		volume_sliders[bus] = slider
		volume_value_labels[bus] = val
	_refresh_volume_labels()

func _on_volume_changed(value: float, bus: String) -> void:
	AudioManager.set_volume(bus, value / 100.0)
	_refresh_volume_labels()

func _refresh_volume_labels() -> void:
	for bus in volume_value_labels.keys():
		var v := roundi(AudioManager.get_volume(bus) * 100.0)
		var lbl: Label = volume_value_labels[bus]
		lbl.text = "MUTE" if v == 0 else "%d%%" % v
		if v == 0:
			lbl.add_theme_color_override("font_color", UIStyle.TEXT_DIM)
		else:
			lbl.remove_theme_color_override("font_color")

## Keep sliders in sync if volumes change elsewhere (e.g. loading a save).
func sync_volume_sliders() -> void:
	for bus in volume_sliders.keys():
		(volume_sliders[bus] as HSlider).set_value_no_signal(AudioManager.get_volume(bus) * 100.0)
	_refresh_volume_labels()

# ── Other ───────────────────────────────────────────────────────────

func _on_replay_tutorial_pressed() -> void:
	AudioManager.play_sfx("click")
	# Forget every seen chapter: the intro plays now, the rest re-appear as their features come up.
	TutorialManager.reset_progress()
	TutorialManager.request("intro")
	TutorialManager.check_progress_unlocks()
	SaveManager.save_game()

func _on_reset_data_pressed() -> void:
	AudioManager.play_sfx("popup")
	confirm_overlay.visible = true
	UIFx.popup_in($ConfirmOverlay/Dialog)

func _on_confirm_reset_yes() -> void:
	AudioManager.play_sfx("click")
	confirm_overlay.visible = false
	SaveManager.reset_all_data()
	update_all_visuals()

func _on_confirm_reset_cancel() -> void:
	AudioManager.play_sfx("click")
	confirm_overlay.visible = false

## Android back button closes the reset dialog instead of leaving the app.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and confirm_overlay and confirm_overlay.visible:
		confirm_overlay.visible = false
