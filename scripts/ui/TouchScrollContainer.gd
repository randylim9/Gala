class_name TouchScrollContainer
extends ScrollContainer

## Mobile touch scroll container with swipe gesture detection, threshold gating, and inertia.
## Allows swiping anywhere over cards and buttons to scroll smoothly without unintentionally triggering buttons.

@export var swipe_threshold: float = 12.0
@export var inertia_friction: float = 8.0

var _touch_active: bool = false
var _touch_index: int = -1
var _touch_start_pos: Vector2 = Vector2.ZERO
var _scroll_start_y: int = 0
var _is_swiping: bool = false
var _velocity_y: float = 0.0
var _last_touch_y: float = 0.0
var _last_touch_time: int = 0

func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Ensure the container passes input if needed
	mouse_filter = Control.MOUSE_FILTER_PASS

func _process(delta: float) -> void:
	# Momentum/inertia decay when touch is released
	if not _touch_active and absf(_velocity_y) > 15.0:
		var v_bar := get_v_scroll_bar()
		var max_scroll := maxf(0.0, v_bar.max_value - v_bar.page)
		var next_val := clampf(float(scroll_vertical) - _velocity_y * delta, 0.0, max_scroll)
		scroll_vertical = int(next_val)
		_velocity_y = lerpf(_velocity_y, 0.0, delta * inertia_friction)
		if absf(_velocity_y) < 15.0:
			_velocity_y = 0.0

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		if _touch_active:
			_cancel_touch()
		return

	# Handle mobile touch events
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if get_global_rect().has_point(st.position):
				_start_tracking(st.index, st.position)
		else:
			if _touch_active and st.index == _touch_index:
				_end_tracking(st.position)

	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _touch_active and sd.index == _touch_index:
			_process_drag(sd.position)

	# Handle desktop / editor mouse events for debugging
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if get_global_rect().has_point(mb.global_position):
					_start_tracking(-99, mb.global_position)
			else:
				if _touch_active and _touch_index == -99:
					_end_tracking(mb.global_position)

	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _touch_active and _touch_index == -99:
			_process_drag(mm.global_position)

func _start_tracking(idx: int, pos: Vector2) -> void:
	_touch_active = true
	_touch_index = idx
	_touch_start_pos = pos
	_scroll_start_y = scroll_vertical
	_is_swiping = false
	_velocity_y = 0.0
	_last_touch_y = pos.y
	_last_touch_time = Time.get_ticks_msec()

func _process_drag(current_pos: Vector2) -> void:
	var delta_y: float = current_pos.y - _touch_start_pos.y
	var delta_x: float = current_pos.x - _touch_start_pos.x

	if not _is_swiping:
		if absf(delta_y) > swipe_threshold and absf(delta_y) > absf(delta_x):
			_is_swiping = true
			_scroll_start_y = scroll_vertical
			_touch_start_pos.y = current_pos.y
			delta_y = 0.0

	if _is_swiping:
		var now := Time.get_ticks_msec()
		var dt := float(now - _last_touch_time) / 1000.0
		if dt > 0.001:
			_velocity_y = (current_pos.y - _last_touch_y) / dt
		_last_touch_y = current_pos.y
		_last_touch_time = now

		var v_bar := get_v_scroll_bar()
		var max_scroll := maxf(0.0, v_bar.max_value - v_bar.page)
		var target_scroll := clampf(float(_scroll_start_y) - delta_y, 0.0, max_scroll)
		scroll_vertical = int(target_scroll)
		get_viewport().set_input_as_handled()

func _end_tracking(_end_pos: Vector2) -> void:
	_touch_active = false
	if _is_swiping:
		_is_swiping = false
		# Consume release event so buttons under the finger don't trigger
		get_viewport().set_input_as_handled()
	else:
		_velocity_y = 0.0

func _cancel_touch() -> void:
	_touch_active = false
	_is_swiping = false
	_velocity_y = 0.0
