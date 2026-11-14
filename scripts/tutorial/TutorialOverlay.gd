class_name TutorialOverlay
extends Control

## Full-screen tutorial layer: dims the game, spotlights one UI element, and shows the
## guide character with a typewriter dialogue box. Tap anywhere to continue.
##
## The game tree is paused while a chapter is on screen; this node keeps processing.
## `host` (Main) supplies target rects and prepares tabs, see Main.gd "Tutorial host API".

const DIM_COLOR := Color(0.02, 0.03, 0.08, 0.74)
const HIGHLIGHT_COLOR := UIStyle.CYAN
const HOLE_PADDING: float = 14.0
const CHARS_PER_SECOND: float = 55.0
const PANEL_HEIGHT: float = 330.0
const PANEL_MARGIN: float = 28.0
const PORTRAIT_SIZE := Vector2(440, 530)  # matches TutorialData.PORTRAIT_REGION aspect (746x900)
const PORTRAIT_OVERLAP: float = 60.0  # how far the dialog box covers the bottom of the portrait
const INPUT_COOLDOWN: float = 0.25

var host: Node = null

var chapter_id: String = ""
var steps: Array = []
var step_index: int = -1
var target_rect: Rect2 = Rect2()
var was_tree_paused: bool = false

const MENU_FADE_DELAY: float = 0.35  # Delay tutorial so menus with fade-in effect finish animating & loading

var _char_progress: float = 0.0
var _pulse: float = 0.0
var _cooldown: float = 0.0
var _portrait_cache: Dictionary = {}
var _menu_delay_timer: float = 0.0
var _pending_delayed_chapter: String = ""

var portrait: TextureRect
var panel: PanelContainer
var name_label: Label
var text_label: Label
var counter_label: Label
var hint_label: Label
var skip_button: Button

func _ready() -> void:
	name = "TutorialOverlay"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()

func _build_ui() -> void:
	portrait = TextureRect.new()
	portrait.name = "Portrait"
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.size = PORTRAIT_SIZE
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(portrait)

	panel = PanelContainer.new()
	panel.name = "DialogPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Same chamfered glass dialog as the rest of the UI, slightly tighter vertical padding.
	var style := UIStyle.panel(Color(0.05, 0.08, 0.17, 0.97), HIGHLIGHT_COLOR, 3, 20, 0.35, Vector4(34, 22, 34, 18))
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	name_label = Label.new()
	name_label.text = TutorialData.GUIDE_NAME
	UIStyle.style_label(name_label, 28, UIStyle.PINK, true, 800)
	vbox.add_child(name_label)

	text_label = Label.new()
	text_label.name = "DialogText"
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIStyle.style_label(text_label, 32, UIStyle.TEXT, false, 600)
	vbox.add_child(text_label)

	var footer := HBoxContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(footer)

	counter_label = Label.new()
	UIStyle.style_label(counter_label, 22, UIStyle.TEXT_MUTED, true, 700)
	footer.add_child(counter_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(spacer)

	hint_label = Label.new()
	hint_label.text = "TAP TO CONTINUE ▶"
	UIStyle.style_label(hint_label, 20, HIGHLIGHT_COLOR, true, 700)
	footer.add_child(hint_label)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(24, 0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(gap)

	skip_button = Button.new()
	skip_button.name = "SkipButton"
	skip_button.text = "SKIP ⏭"
	skip_button.focus_mode = Control.FOCUS_NONE
	skip_button.theme_type_variation = &"SecondaryButton"
	skip_button.add_theme_font_size_override("font_size", 22)
	skip_button.custom_minimum_size = Vector2(140, 64)
	skip_button.pressed.connect(func(): end_chapter(true))
	footer.add_child(skip_button)

# ── Lifecycle ───────────────────────────────────────────────────────

func _process(delta: float) -> void:
	if not visible:
		_try_start_next(delta)
		return

	_pulse += delta
	_cooldown -= delta

	if text_label.visible_characters >= 0:
		_char_progress += delta * CHARS_PER_SECOND
		var total := text_label.get_total_character_count()
		if _char_progress >= total:
			text_label.visible_characters = -1
		else:
			var shown := int(_char_progress)
			# Soft "voice" blip every few letters while Coco is talking
			if shown / 3 != text_label.visible_characters / 3:
				AudioManager.play_sfx("dialog_blip")
			text_label.visible_characters = shown

	hint_label.modulate.a = 0.45 + 0.55 * absf(sin(_pulse * 3.0)) if is_typing_done() else 0.0

	# Targets can move (sheet tween, floating bubble), so track them every frame.
	_update_target()
	_layout()
	queue_redraw()

func _is_fade_menu_chapter(id: String) -> bool:
	if id in ["upgrade_tab", "rebirth_tab"]:
		return true
	var chapter_steps := TutorialData.get_steps(id)
	if chapter_steps.is_empty():
		return false
	var first_tab := String(chapter_steps[0].get("tab", ""))
	return first_tab in ["upgrade", "rebirth", "settings"]

func _try_start_next(delta: float = 0.0) -> void:
	if host == null or not is_instance_valid(host):
		return
	if not TutorialManager.enabled or not TutorialManager.has_pending():
		_menu_delay_timer = 0.0
		_pending_delayed_chapter = ""
		return

	var next_id := TutorialManager.peek_next()
	if host.has_method("can_show_tutorial") and not host.can_show_tutorial(next_id):
		_menu_delay_timer = 0.0
		_pending_delayed_chapter = ""
		return

	# Delay tutorial on menus that have a fade-in effect (e.g. Upgrade, Rebirth) so the menu
	# finishes its fade-in animation and loads its UI cards before the tutorial starts.
	if _is_fade_menu_chapter(next_id):
		if _pending_delayed_chapter != next_id:
			_pending_delayed_chapter = next_id
			_menu_delay_timer = MENU_FADE_DELAY
			# If the chapter requires a tab that isn't active yet, switch to it now so it can fade in during the delay
			var chapter_steps := TutorialData.get_steps(next_id)
			if not chapter_steps.is_empty() and host and host.has_method("prepare_tutorial_step"):
				host.prepare_tutorial_step(chapter_steps[0])
			return
		_menu_delay_timer -= delta
		if _menu_delay_timer > 0.0:
			return

	_menu_delay_timer = 0.0
	_pending_delayed_chapter = ""
	start_chapter(TutorialManager.begin_next())

func start_chapter(id: String) -> void:
	steps = TutorialData.get_steps(id)
	if steps.is_empty():
		TutorialManager.finish_active(true)
		return
	chapter_id = id
	was_tree_paused = get_tree().paused
	get_tree().paused = true
	visible = true
	move_to_front()
	if host and host.has_method("ensure_active_menu_visible"):
		host.ensure_active_menu_visible()
	show_step(0)

func show_step(index: int) -> void:
	step_index = index
	var step: Dictionary = steps[index]
	if host and host.has_method("prepare_tutorial_step"):
		host.prepare_tutorial_step(step)

	text_label.text = String(step.get("text", ""))
	text_label.visible_characters = 0
	_char_progress = 0.0
	counter_label.text = "%d / %d" % [index + 1, steps.size()]
	_cooldown = INPUT_COOLDOWN

	var tex := _load_portrait(String(step.get("portrait", TutorialData.PORTRAIT_PATH)))
	portrait.texture = tex
	portrait.visible = tex != null

	_update_target()
	_layout()
	queue_redraw()

func advance() -> void:
	if not visible:
		return
	if not is_typing_done():
		text_label.visible_characters = -1  # first tap reveals the full line
		return
	AudioManager.play_sfx("dialog_next")
	if step_index + 1 < steps.size():
		show_step(step_index + 1)
	else:
		end_chapter(false)

func end_chapter(skipped: bool) -> void:
	if not visible:
		return
	visible = false
	target_rect = Rect2()
	get_tree().paused = was_tree_paused
	var id := chapter_id
	chapter_id = ""
	steps = []
	step_index = -1
	_menu_delay_timer = 0.0
	_pending_delayed_chapter = ""
	if TutorialManager.active_chapter == id:
		TutorialManager.finish_active(skipped)

func is_typing_done() -> bool:
	return text_label.visible_characters < 0

# ── Input ───────────────────────────────────────────────────────────

func _gui_input(event: InputEvent) -> void:
	# Touch is converted to mouse (emulate_mouse_from_touch), so mouse covers both.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		if _cooldown <= 0.0:
			advance()

# ── Layout & drawing ────────────────────────────────────────────────

func _update_target() -> void:
	target_rect = Rect2()
	if step_index < 0 or step_index >= steps.size():
		return
	var key := String(steps[step_index].get("target", ""))
	if key != "" and host and host.has_method("get_tutorial_target_rect"):
		target_rect = host.get_tutorial_target_rect(key)

func _layout() -> void:
	var vp := get_viewport_rect().size
	# Must cover the whole screen to catch taps (anchors alone don't size it under a CanvasLayer).
	if size != vp:
		position = Vector2.ZERO
		size = vp
	var has_target := target_rect.has_area()

	# The character always stands on top of the dialog box; the pair moves as one unit
	# into whichever free space (below or above the spotlight) can hold it.
	var unit_h := PORTRAIT_SIZE.y - PORTRAIT_OVERLAP + PANEL_HEIGHT
	var top_limit := 30.0
	var bottom_limit := vp.y - 130.0
	var show_portrait := portrait.texture != null
	var panel_y: float

	if not has_target:
		panel_y = bottom_limit - PANEL_HEIGHT
	else:
		var hole := target_rect.grow(HOLE_PADDING)
		var space_above := hole.position.y - top_limit
		var space_below := bottom_limit - hole.end.y
		var prefer_below := target_rect.get_center().y < vp.y * 0.5
		if prefer_below and space_below >= unit_h:
			panel_y = bottom_limit - PANEL_HEIGHT
		elif space_above >= unit_h:
			panel_y = top_limit + unit_h - PANEL_HEIGHT
		elif space_below >= unit_h:
			panel_y = bottom_limit - PANEL_HEIGHT
		else:
			# Not enough room for her: show only the dialog box in the larger gap.
			show_portrait = false
			if space_below >= space_above:
				panel_y = maxf(hole.end.y + 10.0, bottom_limit - PANEL_HEIGHT)
				panel_y = minf(panel_y, vp.y - PANEL_HEIGHT - 10.0)
			else:
				panel_y = maxf(top_limit, hole.position.y - PANEL_HEIGHT - 10.0)

	panel.size = Vector2(vp.x - PANEL_MARGIN * 2.0, PANEL_HEIGHT)
	panel.position = Vector2(PANEL_MARGIN, panel_y)

	# Character stands on the side away from the spotlight.
	var on_right := has_target and target_rect.get_center().x < vp.x * 0.5
	portrait.visible = show_portrait
	portrait.size = PORTRAIT_SIZE
	portrait.position = Vector2(vp.x - PORTRAIT_SIZE.x - 10.0 if on_right else 10.0, panel_y - PORTRAIT_SIZE.y + PORTRAIT_OVERLAP)
	# Coco presents with her open hand on the image's left; flip so it always points toward screen centre.
	portrait.flip_h = not on_right
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if on_right and show_portrait else HORIZONTAL_ALIGNMENT_LEFT

func _draw() -> void:
	var full := Rect2(Vector2.ZERO, get_viewport_rect().size)
	if not target_rect.has_area():
		draw_rect(full, DIM_COLOR)
		return
	var hole := target_rect.grow(HOLE_PADDING).intersection(full)
	# Four rects around the hole leave the target fully visible.
	draw_rect(Rect2(0, 0, full.size.x, hole.position.y), DIM_COLOR)
	draw_rect(Rect2(0, hole.end.y, full.size.x, full.size.y - hole.end.y), DIM_COLOR)
	draw_rect(Rect2(0, hole.position.y, hole.position.x, hole.size.y), DIM_COLOR)
	draw_rect(Rect2(hole.end.x, hole.position.y, full.size.x - hole.end.x, hole.size.y), DIM_COLOR)
	var glow := HIGHLIGHT_COLOR
	glow.a = 0.55 + 0.45 * absf(sin(_pulse * 3.0))
	draw_rect(hole, glow, false, 5.0)

func _load_portrait(path: String) -> Texture2D:
	if _portrait_cache.has(path):
		return _portrait_cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
		# Crop the default guide art to head-and-torso so her face reads at dialog size.
		if tex and path == TutorialData.PORTRAIT_PATH and TutorialData.PORTRAIT_REGION.has_area():
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = TutorialData.PORTRAIT_REGION
			tex = atlas
	_portrait_cache[path] = tex
	return tex
