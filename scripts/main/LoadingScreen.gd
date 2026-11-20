class_name LoadingScreen
extends Control

## Full-screen loading screen with mascot GIF animation.
## Sleeping mascot loops while Main.tscn loads in background.
## On completion: sleeping → waking (plays once) → "TAP TO CONTINUE" → game.

const MAIN_SCENE_PATH: String = "res://scenes/main/Main.tscn"
const SLEEPING_DIR: String = "res://assets/mascot/sleeping/"
const WAKING_DIR: String = "res://assets/mascot/waking/"
const FRAME_COUNT: int = 30
const FRAME_FPS: float = 10.0   # 100 ms per frame = 10 fps
const WAKING_DURATION: float = 3.0  # 30 frames × 0.1s

# ── Node refs ──────────────────────────────────────────────────────────────────
@onready var title_label: Label               = $UI/TopArea/TitleLabel
@onready var subtitle_label: Label            = $UI/TopArea/SubtitleLabel
@onready var sleeping_sprite: AnimatedSprite2D = $MascotLayer/SleepingSprite
@onready var waking_sprite: AnimatedSprite2D   = $MascotLayer/WakingSprite
@onready var progress_bar: ProgressBar        = $UI/BottomArea/ProgressBar
@onready var progress_label: Label            = $UI/BottomArea/ProgressLabel
@onready var status_label: Label              = $UI/BottomArea/StatusLabel
@onready var tap_label: Label                 = $UI/TapLabel
@onready var glow_rect: ColorRect             = $GlowRect
@onready var scanlines: Control               = $Scanlines
@onready var particle_container: Control      = $ParticleContainer

# ── State ──────────────────────────────────────────────────────────────────────
var _load_done: bool = false
var _transition_started: bool = false
var _waking_done: bool = false          # waking anim finished, awaiting tap
var _tap_accepted: bool = false         # user has tapped
var _displayed_progress: float = 0.0
var _load_done_timer: float = 0.0

var _sleeping_mat: ShaderMaterial = null
var _waking_mat: ShaderMaterial = null

# Particle system
var _time: float = 0.0
var _particles: Array = []
const PARTICLE_COUNT: int = 24

# ── Particle inner class ───────────────────────────────────────────────────────
class Particle:
	var pos: Vector2
	var vel: Vector2
	var radius: float
	var alpha: float
	var color: Color
	var life: float
	var max_life: float

# ── Ready ──────────────────────────────────────────────────────────────────────
func _ready() -> void:
	# Build SpriteFrames for both mascot animations
	var sf_sleeping := _build_sprite_frames("sleeping", SLEEPING_DIR, true)
	var sf_waking   := _build_sprite_frames("waking",   WAKING_DIR,  false)

	sleeping_sprite.sprite_frames = sf_sleeping
	sleeping_sprite.animation = "sleeping"
	sleeping_sprite.play("sleeping")
	sleeping_sprite.frame_changed.connect(_on_sleeping_frame_changed)

	waking_sprite.sprite_frames = sf_waking
	waking_sprite.animation = "waking"
	waking_sprite.modulate.a = 0.0
	waking_sprite.stop()
	waking_sprite.animation_finished.connect(_on_waking_animation_finished)

	var shader := load("res://shaders/mascot_glow.gdshader") as Shader
	if shader != null:
		_sleeping_mat = ShaderMaterial.new()
		_sleeping_mat.shader = shader
		_sleeping_mat.set_shader_parameter("glow_intensity", 0.0)
		_sleeping_mat.set_shader_parameter("glow_color", Color(0.3756, 0.9058, 1.0, 1.0))
		sleeping_sprite.material = _sleeping_mat

		_waking_mat = ShaderMaterial.new()
		_waking_mat.shader = shader
		_waking_mat.set_shader_parameter("glow_intensity", 0.0)
		_waking_mat.set_shader_parameter("glow_color", Color(0.3756, 0.9058, 1.0, 1.0))
		waking_sprite.material = _waking_mat

	# Center mascot sprites at screen mid-width, vertically ~52% down
	var vp := get_viewport_rect()
	var cx: float = vp.size.x * 0.5
	var cy: float = vp.size.y * 0.52
	sleeping_sprite.position = Vector2(cx, cy)
	waking_sprite.position   = Vector2(cx, cy)

	# Scale mascots to fit ~55% of screen width preserving aspect ratio
	# Shared canvas after normalization: 360x598
	var target_w: float = vp.size.x * 0.55
	var gif_scale: float = target_w / 360.0
	sleeping_sprite.scale = Vector2(gif_scale, gif_scale)
	waking_sprite.scale   = Vector2(gif_scale, gif_scale)

	# "Tap to continue" label — hidden until waking anim finishes
	tap_label.modulate.a = 0.0

	# Kick off background threaded load immediately
	var err := ResourceLoader.load_threaded_request(MAIN_SCENE_PATH)
	if err != OK:
		push_error("LoadingScreen: failed to request threaded load of " + MAIN_SCENE_PATH)

	# Title pulse tween
	var tween := create_tween().set_loops()
	tween.tween_property(title_label, "modulate:a", 0.75, 1.1) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(title_label, "modulate:a", 1.0, 1.1) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Glow pulse tween
	var glow_tween := create_tween().set_loops()
	glow_tween.tween_property(glow_rect, "modulate:a", 0.3, 1.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	glow_tween.tween_property(glow_rect, "modulate:a", 0.65, 1.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Spawn particles and share array with draw node
	for i in PARTICLE_COUNT:
		_spawn_particle()
	particle_container.particles = _particles

# ── Build SpriteFrames at runtime ─────────────────────────────────────────────
func _build_sprite_frames(anim_name: String, dir: String, loop: bool) -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, FRAME_FPS)
	sf.set_animation_loop(anim_name, loop)

	for i in FRAME_COUNT:
		var path := dir + ("%s_%04d.png" % [anim_name, i])
		var tex := load(path) as Texture2D
		if tex == null:
			push_error("LoadingScreen: missing frame " + path)
			continue
		sf.add_frame(anim_name, tex)

	# When building waking frames, also create an awake_loop animation
	# that loops the last 3 frames with ping-pong (27 -> 28 -> 29 -> 28)
	# so the mascot keeps breathing/moving gently while awaiting tap.
	if anim_name == "waking":
		sf.add_animation("awake_loop")
		sf.set_animation_speed("awake_loop", FRAME_FPS)
		sf.set_animation_loop("awake_loop", true)
		for idx in [29, 28, 27, 26, 25, 24, 25, 26, 27, 28]:
			var path := dir + ("%s_%04d.png" % [anim_name, idx])
			var tex := load(path) as Texture2D
			if tex != null:
				sf.add_frame("awake_loop", tex)

	return sf

# ── Process ────────────────────────────────────────────────────────────────────
func _process(delta: float) -> void:
	_time += delta
	_animate_particles(delta)

	if _transition_started:
		return

	if _load_done:
		_load_done_timer += delta
		if _load_done_timer >= 3.5:
			_start_glow_transition()
		return

	# Poll threaded load
	var progress: Array = []
	var status := ResourceLoader.load_threaded_get_status(MAIN_SCENE_PATH, progress)

	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var raw_pct: float = float(progress[0]) * 100.0 if progress.size() > 0 else 0.0
			_displayed_progress = move_toward(_displayed_progress, raw_pct, delta * 40.0)
			_set_progress(_displayed_progress, "LOADING...")
		ResourceLoader.THREAD_LOAD_LOADED:
			_set_progress(100.0, "READY!")
			_load_done = true
			if sleeping_sprite.frame == FRAME_COUNT - 1:
				_start_glow_transition()
		ResourceLoader.THREAD_LOAD_FAILED:
			push_error("LoadingScreen: threaded load FAILED for " + MAIN_SCENE_PATH)
			_set_progress(100.0, "READY!")
			_load_done = true
			if sleeping_sprite.frame == FRAME_COUNT - 1:
				_start_glow_transition()
		_:
			pass

# ── Input — tap to continue ────────────────────────────────────────────────────
func _input(event: InputEvent) -> void:
	# Accept any touch or mouse press once waking anim is done
	if not _waking_done or _tap_accepted:
		return
	var is_tap: bool = event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed
	var is_click: bool = event is InputEventMouseButton and (event as InputEventMouseButton).pressed
	if is_tap or is_click:
		_tap_accepted = true
		_fade_to_main()

func _set_progress(pct: float, msg: String) -> void:
	progress_bar.value = pct
	progress_label.text = "%.0f%%" % pct
	status_label.text = msg

# ── Glowing mascot transition ──────────────────────────────────────────────────
func _set_sleeping_glow(val: float) -> void:
	if _sleeping_mat != null:
		_sleeping_mat.set_shader_parameter("glow_intensity", val)

func _set_waking_glow(val: float) -> void:
	if _waking_mat != null:
		_waking_mat.set_shader_parameter("glow_intensity", val)

func _on_sleeping_frame_changed() -> void:
	if _load_done and not _transition_started:
		if sleeping_sprite.frame == FRAME_COUNT - 1:
			_start_glow_transition()

func _begin_waking_transition() -> void:
	_start_glow_transition()

func _start_glow_transition() -> void:
	if _transition_started:
		return
	_transition_started = true

	# 1. Pause sleeping mascot on the last frame
	sleeping_sprite.pause()
	sleeping_sprite.frame = FRAME_COUNT - 1

	# 2. Gradually to full glowing version of the last sleeping frame
	var t := create_tween()
	t.tween_method(_set_sleeping_glow, 0.0, 1.0, 0.75) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# 3. Disappears for 0.5 second
	t.tween_property(sleeping_sprite, "modulate:a", 0.0, 0.15)
	t.tween_interval(0.5)
	t.tween_callback(_setup_glowing_waking_frame)

	# 4. Transitions to glowing version of first waking up frame (fade in while at full glow)
	t.tween_property(waking_sprite, "modulate:a", 1.0, 0.25) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# 5. Gradually loses its glow
	t.tween_method(_set_waking_glow, 1.0, 0.0, 0.75) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# 6. Start playing the waking up sequence followed by the current loop
	t.tween_callback(_start_waking_playback)

func _setup_glowing_waking_frame() -> void:
	sleeping_sprite.stop()
	_set_sleeping_glow(0.0)

	# First waking up frame at full glow
	waking_sprite.animation = "waking"
	waking_sprite.frame = 0
	waking_sprite.stop()
	_set_waking_glow(1.0)
	waking_sprite.modulate.a = 0.0

func _start_waking_playback() -> void:
	_set_waking_glow(0.0)
	waking_sprite.play("waking")
	# Safety timer in case animation_finished is missed
	get_tree().create_timer(WAKING_DURATION + 0.3).timeout.connect(func():
		if not _waking_done:
			_show_tap_prompt()
	)

func _on_waking_animation_finished() -> void:
	if waking_sprite.animation == "waking":
		waking_sprite.play("awake_loop")
		_show_tap_prompt()

func _show_tap_prompt() -> void:
	if _waking_done:
		return
	_waking_done = true

	# Ensure the mascot continues playing the awake idle loop
	if waking_sprite.animation != "awake_loop":
		waking_sprite.play("awake_loop")

	# Hide the loading progress UI, show tap label
	progress_bar.visible = false
	progress_label.visible = false
	status_label.visible = false

	# Fade tap label in
	var t := create_tween()
	t.tween_property(tap_label, "modulate:a", 1.0, 0.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(_start_tap_pulse)

func _start_tap_pulse() -> void:
	# Blink the prompt to draw attention
	var t := create_tween().set_loops()
	t.tween_property(tap_label, "modulate:a", 0.3, 0.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(tap_label, "modulate:a", 1.0, 0.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _fade_to_main() -> void:
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.5) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_callback(_switch_to_main)

func _switch_to_main() -> void:
	var scene = ResourceLoader.load_threaded_get(MAIN_SCENE_PATH)
	if scene == null:
		scene = load(MAIN_SCENE_PATH)
	get_tree().change_scene_to_packed(scene)

# ── Particle system ────────────────────────────────────────────────────────────
func _spawn_particle() -> void:
	var p := Particle.new()
	var vp := get_viewport_rect()
	p.pos = Vector2(randf_range(0.0, vp.size.x), randf_range(0.0, vp.size.y))
	var angle := randf_range(0.0, TAU)
	var speed := randf_range(10.0, 50.0)
	p.vel = Vector2(cos(angle), sin(angle)) * speed
	p.radius = randf_range(2.0, 6.0)
	var palette: Array[Color] = [
		Color(0.37, 0.90, 1.0, 1.0),
		Color(0.4,  0.5,  1.0, 1.0),
		Color(0.6,  0.3,  1.0, 1.0),
		Color(0.2,  0.7,  1.0, 1.0),
	]
	p.color = palette[randi() % palette.size()]
	p.max_life = randf_range(3.0, 8.0)
	p.life = randf_range(0.0, p.max_life)
	p.alpha = 0.0
	_particles.append(p)

func _animate_particles(delta: float) -> void:
	var vp := get_viewport_rect()
	for p in _particles:
		p.life += delta
		if p.life >= p.max_life:
			p.pos = Vector2(randf_range(0.0, vp.size.x), randf_range(0.0, vp.size.y))
			var angle := randf_range(0.0, TAU)
			var speed := randf_range(10.0, 50.0)
			p.vel = Vector2(cos(angle), sin(angle)) * speed
			p.radius = randf_range(2.0, 6.0)
			p.life = 0.0
			p.max_life = randf_range(3.0, 8.0)
		p.pos += p.vel * delta
		p.pos.x = fposmod(p.pos.x, vp.size.x)
		p.pos.y = fposmod(p.pos.y, vp.size.y)
		var t: float = p.life / p.max_life
		p.alpha = sin(t * PI) * 0.55
	particle_container.queue_redraw()
