class_name RefundButton
extends Button

## Refund button that lives at the end of an upgrade list.
## Mobile-friendly safety: first tap arms it ("TAP AGAIN TO CONFIRM", red, 3 s), second tap refunds.
##   mode "standard"  -> gold/diamond upgrades (Upgrade tab)
##   mode "permanent" -> Rebirth Point upgrades (Rebirth tab)

signal refunded(mode: String)

const ARM_SECONDS := 3.0

var mode: String = "standard"
var _armed := false
var _arm_timer: SceneTreeTimer = null

static func create(p_mode: String) -> RefundButton:
	var b := RefundButton.new()
	b.mode = p_mode
	b.name = "RefundButton"
	return b

func _ready() -> void:
	custom_minimum_size = Vector2(0, 88)
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_PASS  # let drags scroll the list
	pressed.connect(_on_pressed)
	_reset_look()

func _idle_text() -> String:
	return "🔄 REFUND ALL UPGRADES" if mode == "standard" else "🔄 REFUND ALL RP UPGRADES"

func _reset_look() -> void:
	_armed = false
	text = _idle_text()
	theme_type_variation = &"SecondaryButton"

func _on_pressed() -> void:
	if not _armed:
		_armed = true
		text = "⚠️ TAP AGAIN TO CONFIRM"
		theme_type_variation = &"DangerButton"
		AudioManager.play_sfx("popup")
		_arm_timer = get_tree().create_timer(ARM_SECONDS)
		_arm_timer.timeout.connect(func():
			if _armed and is_instance_valid(self):
				_reset_look()
		)
		return
	do_refund()

## Performs the refund immediately (also used by tests).
func do_refund() -> void:
	if mode == "standard":
		UpgradeManager.refund_all_upgrades()
	else:
		RebirthManager.refund_all_permanent_upgrades()
	SaveManager.save_game()
	AudioManager.play_sfx("claim")
	_armed = false
	text = "✓ REFUNDED!"
	theme_type_variation = &"ToggleOnButton"
	refunded.emit(mode)
	get_tree().create_timer(1.6).timeout.connect(func():
		if is_instance_valid(self) and not _armed:
			_reset_look()
	)
