class_name UIStyle
extends RefCounted

## Single source of truth for Gala's sci-fi neon look (mobile, 1080x1920 base).
##
## - Scenes pick styles via `theme_type_variation` (e.g. "BuyButton", "GlassCard").
## - Scripts that build UI in code use the helpers below (panel(), color tokens...).
## - The project theme file is generated from build_theme():
##     Godot --headless --path . -s res://tools/build_theme.gd
##   Re-run it after changing anything here.
##
## Mobile rules baked in: touch targets >= 88px tall, body text >= 24px, no hover-only cues,
## chamfered corners via corner_detail = 1 (cheap to render, reads as "HUD").

# ── Colour tokens ───────────────────────────────────────────────────
const BG_DEEP := Color("070b18")
const BG_SHEET := Color("0b1226")
const PANEL := Color(0.075, 0.115, 0.22, 0.88)
const PANEL_RAISED := Color(0.10, 0.16, 0.29, 0.94)
const PANEL_SUNKEN := Color(0.035, 0.06, 0.13, 0.9)
const LINE := Color(0.22, 0.42, 0.70, 0.55)

const CYAN := Color("38e1ff")
const VIOLET := Color("9b6bff")
const GOLD := Color("ffc940")
const DIAMOND := Color("6fe7ff")
const GREEN := Color("39f29a")
const RED := Color("ff4d6d")
const ORANGE := Color("ff9a3c")
const PINK := Color("ff7ac8")
const RP := Color("c38bff")

const TEXT := Color("eaf2ff")
const TEXT_MUTED := Color("8fa3c8")
const TEXT_DIM := Color("5a6b8f")

# ── Metrics ─────────────────────────────────────────────────────────
const CHAMFER := 14
const CHAMFER_SMALL := 9
const TOUCH_MIN := 88
const FONT_BODY := 26
const FONT_SMALL := 22
const FONT_TITLE := 30

# ── Fonts ───────────────────────────────────────────────────────────
const EXO2 := preload("res://assets/fonts/Exo2-Variable.ttf")
const ORBITRON := preload("res://assets/fonts/Orbitron-Variable.ttf")

static var _font_cache: Dictionary = {}

## Exo 2 at a given weight (100-900). Used for body text and numbers.
static func font_body(weight: int = 600) -> FontVariation:
	return _variation(EXO2, weight, 0)

## Orbitron for headings / big numbers, with slight letter spacing.
static func font_display(weight: int = 800) -> FontVariation:
	return _variation(ORBITRON, weight, 2)

static func _variation(base: Font, weight: int, spacing: int) -> FontVariation:
	var key := "%s_%d_%d" % [base.resource_path, weight, spacing]
	if _font_cache.has(key):
		return _font_cache[key]
	var fv := FontVariation.new()
	fv.base_font = base
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	fv.spacing_glyph = spacing
	_font_cache[key] = fv
	return fv

# ── StyleBox factories ──────────────────────────────────────────────

## Chamfered panel. `glow` adds a soft coloured shadow (keep small on mobile).
static func panel(bg: Color, border: Color = LINE, border_w: int = 2, chamfer: int = CHAMFER,
		glow: float = 0.0, pad: Vector4 = Vector4(20, 16, 20, 16)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(chamfer)
	s.corner_detail = 1 if chamfer > 0 else 8
	s.anti_aliasing = true
	s.content_margin_left = pad.x
	s.content_margin_top = pad.y
	s.content_margin_right = pad.z
	s.content_margin_bottom = pad.w
	if glow > 0.0:
		s.shadow_color = Color(border.r, border.g, border.b, glow)
		s.shadow_size = 10
	return s

## Accent-tinted card (gold box, diamond box, ...): dark fill with a coloured edge.
static func accent_card(accent: Color, chamfer: int = CHAMFER) -> StyleBoxFlat:
	var bg := PANEL.lerp(accent, 0.08)
	bg.a = 0.92
	var s := panel(bg, Color(accent.r, accent.g, accent.b, 0.6), 2, chamfer, 0.18, Vector4(18, 10, 18, 10))
	return s

## Full button state set for an accent colour.
## filled = solid accent (primary actions); otherwise dark with an accent border.
static func button_states(accent: Color, filled: bool, chamfer: int = CHAMFER_SMALL) -> Dictionary:
	var pad := Vector4(18, 10, 18, 10)
	var normal: StyleBoxFlat
	var pressed: StyleBoxFlat
	if filled:
		normal = panel(accent.darkened(0.45), accent, 2, chamfer, 0.35, pad)
		normal.bg_color.a = 0.95
		pressed = panel(accent.darkened(0.25), accent.lightened(0.3), 3, chamfer, 0.55, pad)
	else:
		normal = panel(PANEL_RAISED, Color(accent.r, accent.g, accent.b, 0.7), 2, chamfer, 0.0, pad)
		pressed = panel(PANEL_RAISED.lerp(accent, 0.25), accent, 2, chamfer, 0.3, pad)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.border_color = hover.border_color.lightened(0.2)
	var disabled := panel(PANEL_SUNKEN, Color(0.3, 0.36, 0.5, 0.45), 2, chamfer, 0.0, pad)
	var focus := StyleBoxEmpty.new()
	return {"normal": normal, "hover": hover, "pressed": pressed, "hover_pressed": pressed,
		"disabled": disabled, "focus": focus}

static func apply_button_states(btn: Button, accent: Color, filled: bool, chamfer: int = CHAMFER_SMALL) -> void:
	var states := button_states(accent, filled, chamfer)
	for k in states.keys():
		btn.add_theme_stylebox_override(k, states[k])

## Label helper for code-built UI.
static func style_label(lbl: Label, size: int, color: Color = TEXT, display: bool = false, weight: int = 600) -> void:
	lbl.add_theme_font_override("font", font_display(weight) if display else font_body(weight))
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)

# ── Theme ───────────────────────────────────────────────────────────

static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font_body(600)
	t.default_font_size = FONT_BODY

	# Base controls
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "Panel", panel(PANEL, LINE))
	t.set_stylebox("panel", "PanelContainer", panel(PANEL, LINE))
	_set_button(t, "Button", CYAN, false)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_hover_color", "Button", TEXT)
	t.set_color("font_hover_pressed_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", TEXT_DIM)
	t.set_font("font", "Button", font_body(700))

	# Progress bars: sunken track + glowing fill
	t.set_stylebox("background", "ProgressBar", panel(PANEL_SUNKEN, Color(CYAN.r, CYAN.g, CYAN.b, 0.35), 2, 6, 0.0, Vector4.ZERO))
	t.set_stylebox("fill", "ProgressBar", panel(CYAN.darkened(0.15), CYAN, 0, 6, 0.4, Vector4.ZERO))
	t.set_color("font_color", "ProgressBar", TEXT)

	# Sliders (volume): sunken track, glowing cyan fill, big round thumb for fingers.
	var track := panel(PANEL_SUNKEN, Color(CYAN.r, CYAN.g, CYAN.b, 0.35), 2, 8, 0.0, Vector4(0, 10, 0, 10))
	track.content_margin_top = 10
	track.content_margin_bottom = 10
	t.set_stylebox("slider", "HSlider", track)
	var fill := panel(CYAN.darkened(0.2), CYAN, 0, 8, 0.35, Vector4(0, 10, 0, 10))
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", _knob_texture(44, CYAN))
	t.set_icon("grabber_highlight", "HSlider", _knob_texture(48, CYAN.lightened(0.3)))
	t.set_icon("grabber_disabled", "HSlider", _knob_texture(44, TEXT_DIM))
	t.set_constant("center_grabber", "HSlider", 1)

	# Thin, finger-friendly scrollbars (visual only; content scrolls by drag)
	var grabber := panel(Color(CYAN.r, CYAN.g, CYAN.b, 0.45), CYAN, 0, 4, 0.0, Vector4.ZERO)
	t.set_stylebox("grabber", "VScrollBar", grabber)
	t.set_stylebox("grabber_highlight", "VScrollBar", grabber)
	t.set_stylebox("grabber_pressed", "VScrollBar", grabber)
	t.set_stylebox("scroll", "VScrollBar", panel(Color(1, 1, 1, 0.04), LINE, 0, 4, 0.0, Vector4(6, 0, 6, 0)))

	# ── Panel variations ──
	_variation_panel(t, "BackgroundPanel", "Panel", panel(BG_DEEP, BG_DEEP, 0, 0))
	var sheet := panel(BG_SHEET, CYAN, 0, 0, 0.0)
	sheet.border_width_top = 3
	sheet.border_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.8)
	sheet.set_corner_radius_all(0)
	sheet.corner_radius_top_left = 28
	sheet.corner_radius_top_right = 28
	sheet.shadow_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.22)
	sheet.shadow_size = 14
	_variation_panel(t, "SheetPanel", "Panel", sheet)
	var nav := panel(Color("060a16"), CYAN, 0, 0)
	nav.border_width_top = 2
	nav.border_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.45)
	_variation_panel(t, "NavBarPanel", "Panel", nav)
	_variation_panel(t, "GlassCard", "PanelContainer", panel(PANEL, LINE, 2, CHAMFER, 0.0, Vector4(22, 16, 22, 16)))
	_variation_panel(t, "GlassCardPanel", "Panel", panel(PANEL, LINE, 2, CHAMFER))
	_variation_panel(t, "HighlightCard", "PanelContainer", panel(PANEL_RAISED, CYAN, 2, CHAMFER, 0.3, Vector4(24, 18, 24, 18)))
	_variation_panel(t, "RebirthCard", "PanelContainer", panel(PANEL.lerp(VIOLET, 0.12), Color(RP.r, RP.g, RP.b, 0.75), 2, CHAMFER, 0.3, Vector4(24, 18, 24, 18)))
	_variation_panel(t, "GoldCard", "PanelContainer", accent_card(GOLD))
	_variation_panel(t, "DiamondCard", "PanelContainer", accent_card(DIAMOND))
	_variation_panel(t, "DialogPanel", "PanelContainer", panel(Color(0.05, 0.08, 0.17, 0.97), CYAN, 3, 20, 0.35, Vector4(36, 30, 36, 30)))
	_variation_panel(t, "DangerDialogPanel", "PanelContainer", panel(Color(0.10, 0.04, 0.08, 0.97), RED, 3, 20, 0.35, Vector4(36, 30, 36, 30)))
	_variation_panel(t, "HudChip", "PanelContainer", panel(Color(0.03, 0.06, 0.14, 0.72), Color(CYAN.r, CYAN.g, CYAN.b, 0.35), 2, CHAMFER_SMALL, 0.0, Vector4(16, 8, 16, 8)))
	var pill := panel(CYAN, CYAN, 0, 6, 0.5, Vector4.ZERO)
	pill.corner_detail = 6
	_variation_panel(t, "DragPill", "Panel", pill)
	_variation_panel(t, "ClearPanel", "Panel", StyleBoxEmpty.new())
	_variation_panel(t, "VictoryCard", "PanelContainer", panel(Color(0.12, 0.10, 0.04, 0.95), GOLD, 3, 20, 0.45, Vector4(36, 24, 36, 24)))
	_variation_panel(t, "WarningCard", "PanelContainer", panel(Color(0.12, 0.07, 0.03, 0.95), ORANGE, 2, CHAMFER, 0.35, Vector4(28, 16, 28, 16)))

	# Rebirth progress: violet variant.
	t.set_type_variation("RebirthBar", "ProgressBar")
	t.set_stylebox("background", "RebirthBar", panel(Color(0.08, 0.04, 0.16, 0.95), Color(RP.r, RP.g, RP.b, 0.5), 2, 6, 0.0, Vector4.ZERO))
	t.set_stylebox("fill", "RebirthBar", panel(VIOLET, RP, 0, 6, 0.45, Vector4.ZERO))

	# Boss health bar: red variant of the progress bar.
	t.set_type_variation("BossBar", "ProgressBar")
	t.set_stylebox("background", "BossBar", panel(Color(0.12, 0.03, 0.07, 0.95), Color(RED.r, RED.g, RED.b, 0.7), 2, 6, 0.0, Vector4.ZERO))
	t.set_stylebox("fill", "BossBar", panel(RED.darkened(0.1), RED, 0, 6, 0.45, Vector4.ZERO))
	var dim := StyleBoxFlat.new()
	dim.bg_color = Color(0.01, 0.02, 0.06, 0.78)
	_variation_panel(t, "DimPanel", "Panel", dim)

	# ── Button variations ──
	_set_button(t, "PrimaryButton", CYAN, true)
	_set_button(t, "BuyButton", GREEN, true)
	_set_button(t, "GoldButton", GOLD, true)
	_set_button(t, "RebirthButton", RP, true)
	_set_button(t, "DangerButton", RED, false)
	_set_button(t, "SecondaryButton", CYAN, false)
	_set_button(t, "ToggleOnButton", GREEN, false)
	for v in ["PrimaryButton", "BuyButton", "GoldButton", "RebirthButton", "DangerButton", "SecondaryButton", "ToggleOnButton"]:
		t.set_type_variation(v, "Button")
	t.set_color("font_color", "DangerButton", RED.lightened(0.25))
	t.set_color("font_color", "GoldButton", GOLD.lightened(0.4))
	t.set_color("font_color", "ToggleOnButton", GREEN.lightened(0.3))

	# Chip toggles (buy qty / categories): dim when off, filled cyan when pressed.
	t.set_type_variation("ChipButton", "Button")
	var chip_off := panel(PANEL_SUNKEN, Color(LINE.r, LINE.g, LINE.b, 0.6), 2, CHAMFER_SMALL, 0.0, Vector4(10, 6, 10, 6))
	var chip_on := panel(CYAN.darkened(0.55), CYAN, 2, CHAMFER_SMALL, 0.35, Vector4(10, 6, 10, 6))
	for k in ["normal", "hover", "disabled"]:
		t.set_stylebox(k, "ChipButton", chip_off)
	for k in ["pressed", "hover_pressed"]:
		t.set_stylebox(k, "ChipButton", chip_on)
	t.set_stylebox("focus", "ChipButton", StyleBoxEmpty.new())
	t.set_color("font_color", "ChipButton", TEXT_MUTED)
	t.set_color("font_hover_color", "ChipButton", TEXT_MUTED)
	t.set_color("font_pressed_color", "ChipButton", Color.WHITE)
	t.set_color("font_hover_pressed_color", "ChipButton", Color.WHITE)
	t.set_font_size("font_size", "ChipButton", FONT_SMALL)

	# Bottom navigation tabs: flat, active tab gets an underline glow (toggle pressed).
	t.set_type_variation("NavButton", "Button")
	var nav_off := StyleBoxFlat.new()
	nav_off.bg_color = Color(0, 0, 0, 0)
	var nav_on := StyleBoxFlat.new()
	nav_on.bg_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.10)
	nav_on.border_width_top = 4
	nav_on.border_color = CYAN
	nav_on.shadow_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.25)
	nav_on.shadow_size = 8
	for k in ["normal", "hover", "disabled"]:
		t.set_stylebox(k, "NavButton", nav_off)
	for k in ["pressed", "hover_pressed"]:
		t.set_stylebox(k, "NavButton", nav_on)
	t.set_stylebox("focus", "NavButton", StyleBoxEmpty.new())
	t.set_color("font_color", "NavButton", TEXT_MUTED)
	t.set_color("font_hover_color", "NavButton", TEXT_MUTED)
	t.set_color("font_pressed_color", "NavButton", CYAN.lightened(0.3))
	t.set_color("font_hover_pressed_color", "NavButton", CYAN.lightened(0.3))
	t.set_font_size("font_size", "NavButton", 24)

	# Invisible button (Ultimate uses custom drawing).
	t.set_type_variation("BareButton", "Button")
	for k in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		t.set_stylebox(k, "BareButton", StyleBoxEmpty.new())

	# ── Label variations ──
	_label(t, "TitleLabel", FONT_TITLE, TEXT, font_display(800))
	_label(t, "HeaderLabel", FONT_SMALL, CYAN.lightened(0.2), font_display(700))
	_label(t, "CaptionLabel", FONT_SMALL, TEXT_MUTED, font_body(600))
	_label(t, "ValueLabel", FONT_BODY, TEXT, font_body(800))
	_label(t, "GoldValueLabel", 34, GOLD, font_body(800))
	_label(t, "DiamondValueLabel", 34, DIAMOND, font_body(800))
	_label(t, "SuccessLabel", FONT_SMALL, GREEN, font_body(700))
	# HUD text drawn over the battlefield needs an outline to stay readable.
	_label(t, "HudLabel", FONT_BODY, TEXT, font_display(800))
	t.set_color("font_outline_color", "HudLabel", Color(0, 0, 0, 0.85))
	t.set_constant("outline_size", "HudLabel", 6)
	return t

## Round slider thumb: dark core, accent ring, soft outer glow (generated, no image files).
static func _knob_texture(d: int, accent: Color) -> ImageTexture:
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var c := (d - 1) * 0.5
	for y in d:
		for x in d:
			var r := Vector2(x - c, y - c).length()
			var col := Color(0, 0, 0, 0)
			if r <= c * 0.55:
				col = Color.WHITE.lerp(accent, 0.25)
			elif r <= c * 0.8:
				col = accent
			elif r <= c:
				col = Color(accent.r, accent.g, accent.b, 0.35 * (1.0 - (r - c * 0.8) / (c * 0.2)))
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

static func _set_button(t: Theme, type_name: String, accent: Color, filled: bool) -> void:
	var states := button_states(accent, filled)
	for k in states.keys():
		t.set_stylebox(k, type_name, states[k])

static func _variation_panel(t: Theme, name: String, base: String, box: StyleBox) -> void:
	t.set_type_variation(name, base)
	t.set_stylebox("panel", name, box)

static func _label(t: Theme, name: String, size: int, color: Color, font: Font) -> void:
	t.set_type_variation(name, "Label")
	t.set_font_size("font_size", name, size)
	t.set_color("font_color", name, color)
	t.set_font("font", name, font)
