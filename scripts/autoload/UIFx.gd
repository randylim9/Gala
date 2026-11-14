extends Node

## Small, cheap UI "juice" shared by every screen:
##  - every Button squashes slightly while pressed and springs back on release
##  - pop(): quick scale bump (currency gains, purchases)
##  - popup_in(): zoom + fade entrance for dialogs
##  - fade_in(): soft fade for tab switches
## Uses scale/modulate only, so container layouts are never disturbed.

const PRESS_SCALE := Vector2(0.95, 0.95)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # also animates tutorial buttons while paused
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.has_meta("uifx_wired"):
		var btn := node as BaseButton
		btn.set_meta("uifx_wired", true)
		btn.button_down.connect(_on_button_down.bind(btn))
		btn.button_up.connect(_on_button_up.bind(btn))

func _on_button_down(btn: BaseButton) -> void:
	if btn.disabled:
		return
	btn.pivot_offset = btn.size * 0.5
	_tween_scale(btn, PRESS_SCALE, 0.06, Tween.TRANS_QUAD)

func _on_button_up(btn: BaseButton) -> void:
	btn.pivot_offset = btn.size * 0.5
	_tween_scale(btn, Vector2.ONE, 0.22, Tween.TRANS_BACK)

func _tween_scale(ctrl: Control, target: Vector2, dur: float, trans: Tween.TransitionType) -> void:
	if not is_instance_valid(ctrl) or not ctrl.is_inside_tree():
		return
	var prev: Tween = ctrl.get_meta("uifx_tween") if ctrl.has_meta("uifx_tween") else null
	if prev and prev.is_valid():
		prev.kill()
	var tw := ctrl.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(ctrl, "scale", target, dur).set_trans(trans).set_ease(Tween.EASE_OUT)
	ctrl.set_meta("uifx_tween", tw)

## Quick bump, e.g. when gold increases. `amount` = peak extra scale.
func pop(ctrl: Control, amount: float = 0.08) -> void:
	if not is_instance_valid(ctrl) or not ctrl.is_inside_tree():
		return
	ctrl.pivot_offset = ctrl.size * 0.5
	var prev: Tween = ctrl.get_meta("uifx_tween") if ctrl.has_meta("uifx_tween") else null
	if prev and prev.is_valid():
		return  # already animating; avoid jitter from rapid gains
	var tw := ctrl.create_tween()
	tw.tween_property(ctrl, "scale", Vector2.ONE * (1.0 + amount), 0.06).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ctrl.set_meta("uifx_tween", tw)

## Dialog entrance: starts small and transparent, springs to full size.
func popup_in(panel: Control) -> void:
	if not is_instance_valid(panel) or not panel.is_inside_tree():
		return
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.88, 0.88)
	panel.modulate.a = 0.0
	var tw := panel.create_tween().set_parallel(true)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.16)

## Soft fade for content that just became visible (tab switches).
func fade_in(ctrl: Control, dur: float = 0.18) -> void:
	if not is_instance_valid(ctrl) or not ctrl.is_inside_tree():
		return
	var prev: Tween = ctrl.get_meta("uifx_tween") if ctrl.has_meta("uifx_tween") else null
	if prev and prev.is_valid():
		prev.kill()
	ctrl.modulate.a = 0.0
	var tw := ctrl.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(ctrl, "modulate:a", 1.0, dur)
	ctrl.set_meta("uifx_tween", tw)
