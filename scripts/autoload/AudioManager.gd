extends Node

## Central audio manager with procedural retro-arcade sound synthesis, bus routing, and mobile haptic feedback.

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 12

var sfx_enabled: bool = true
var music_enabled: bool = true
var haptics_enabled: bool = true

var sound_cache: Dictionary = {}
var sfx_players: Array[AudioStreamPlayer] = []
var current_player_idx: int = 0
var music_player: AudioStreamPlayer = null

func _ready() -> void:
	_setup_audio_buses()
	_generate_all_sounds()
	_setup_player_pool()
	_setup_music_player()

	if music_enabled:
		start_music()

func _setup_audio_buses() -> void:
	if AudioServer.get_bus_index("SFX") == -1:
		AudioServer.add_bus()
		var sfx_idx: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(sfx_idx, "SFX")
		AudioServer.set_bus_send(sfx_idx, "Master")

	if AudioServer.get_bus_index("Music") == -1:
		AudioServer.add_bus()
		var music_idx: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(music_idx, "Music")
		AudioServer.set_bus_send(music_idx, "Master")

func _setup_player_pool() -> void:
	for i in range(POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.bus = "SFX"
		add_child(player)
		sfx_players.append(player)

func _setup_music_player() -> void:
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Music"
	add_child(music_player)

	if sound_cache.has("bgm_ambient"):
		music_player.stream = sound_cache["bgm_ambient"]

func start_music() -> void:
	if music_player and music_enabled:
		if not music_player.playing:
			music_player.play()

func stop_music() -> void:
	if music_player:
		music_player.stop()

func set_sfx_enabled(val: bool) -> void:
	sfx_enabled = val
	var bus_idx := AudioServer.get_bus_index("SFX")
	if bus_idx != -1:
		AudioServer.set_bus_mute(bus_idx, not sfx_enabled)

func set_music_enabled(val: bool) -> void:
	music_enabled = val
	var bus_idx := AudioServer.get_bus_index("Music")
	if bus_idx != -1:
		AudioServer.set_bus_mute(bus_idx, not music_enabled)

	if music_enabled:
		start_music()
	else:
		stop_music()

func set_haptics_enabled(val: bool) -> void:
	haptics_enabled = val

func play_haptic(duration_ms: int = 50) -> void:
	if haptics_enabled and OS.has_feature("mobile"):
		Input.vibrate_handheld(duration_ms)

func play_sfx(sound_name: String) -> void:
	if not sfx_enabled:
		return

	var stream: AudioStreamWAV = sound_cache.get(sound_name, null)
	if not stream:
		return

	if sfx_players.is_empty():
		return

	var player := sfx_players[current_player_idx]
	player.stream = stream
	player.play()
	current_player_idx = (current_player_idx + 1) % POOL_SIZE

# --- Procedural Sound Synthesis ---

func _generate_all_sounds() -> void:
	sound_cache["shoot"] = _synth_sweep(950.0, 280.0, 0.075, "saw", 0.08)
	sound_cache["hit"] = _synth_noise(0.045, 0.3)
	sound_cache["crit"] = _synth_dual_ping(1400.0, 1850.0, 0.11, 0.45)
	sound_cache["explosion"] = _synth_explosion(0.26, 0.45)
	sound_cache["coin"] = _synth_arpeggio([880.0, 1320.0], 0.06, 0.35)
	sound_cache["upgrade"] = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.06, 0.4)
	sound_cache["rebirth"] = _synth_arpeggio([392.0, 523.25, 659.25, 783.99, 1046.5, 1318.5], 0.08, 0.45)
	sound_cache["breach"] = _synth_sweep(240.0, 75.0, 0.32, "square", 0.5)
	sound_cache["boss"] = _synth_boss_alarm(0.55, 0.5)
	sound_cache["click"] = _synth_sweep(1200.0, 600.0, 0.02, "sine", 0.25)
	sound_cache["bgm_ambient"] = _synth_ambient_loop(3.5, 0.0001)

func _create_stream(bytes: PackedByteArray, loop: bool = false) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = bytes
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = bytes.size()
	return stream

func _synth_sweep(f_start: float, f_end: float, dur: float, wave_type: String, vol: float) -> AudioStreamWAV:
	var total_samples := int(SAMPLE_RATE * dur)
	var bytes := PackedByteArray()
	bytes.resize(total_samples)
	var phase: float = 0.0

	for i in range(total_samples):
		var t := float(i) / total_samples
		var freq := lerpf(f_start, f_end, t)
		phase += freq * (TAU / SAMPLE_RATE)

		var s: float = 0.0
		match wave_type:
			"sine":
				s = sin(phase)
			"saw":
				s = (fposmod(phase, TAU) / PI) - 1.0
			"square":
				s = 1.0 if sin(phase) >= 0.0 else -1.0

		var envelope := 1.0 - t
		var sample := s * envelope * vol
		bytes[i] = clampi(int((sample + 1.0) * 127.5), 0, 255)

	return _create_stream(bytes)

func _synth_noise(dur: float, vol: float) -> AudioStreamWAV:
	var total_samples := int(SAMPLE_RATE * dur)
	var bytes := PackedByteArray()
	bytes.resize(total_samples)

	for i in range(total_samples):
		var t := float(i) / total_samples
		var env := (1.0 - t) * (1.0 - t)
		var s := randf_range(-1.0, 1.0) * env * vol
		bytes[i] = clampi(int((s + 1.0) * 127.5), 0, 255)

	return _create_stream(bytes)

func _synth_dual_ping(f1: float, f2: float, dur: float, vol: float) -> AudioStreamWAV:
	var total_samples := int(SAMPLE_RATE * dur)
	var bytes := PackedByteArray()
	bytes.resize(total_samples)
	var p1: float = 0.0
	var p2: float = 0.0

	for i in range(total_samples):
		var t := float(i) / total_samples
		p1 += f1 * (TAU / SAMPLE_RATE)
		p2 += f2 * (TAU / SAMPLE_RATE)
		var s := (sin(p1) * 0.5 + sin(p2) * 0.5) * (1.0 - t) * vol
		bytes[i] = clampi(int((s + 1.0) * 127.5), 0, 255)

	return _create_stream(bytes)

func _synth_explosion(dur: float, vol: float) -> AudioStreamWAV:
	var total_samples := int(SAMPLE_RATE * dur)
	var bytes := PackedByteArray()
	bytes.resize(total_samples)
	var phase: float = 0.0

	for i in range(total_samples):
		var t := float(i) / total_samples
		var env := pow(1.0 - t, 1.5)
		phase += (60.0 * (1.0 - t * 0.5)) * (TAU / SAMPLE_RATE)
		var rumble := sin(phase) * 0.6
		var noise := randf_range(-1.0, 1.0) * 0.4
		var s := (rumble + noise) * env * vol
		bytes[i] = clampi(int((s + 1.0) * 127.5), 0, 255)

	return _create_stream(bytes)

func _synth_arpeggio(notes: Array, note_dur: float, vol: float) -> AudioStreamWAV:
	var total_samples := int(SAMPLE_RATE * note_dur * float(notes.size()))
	var bytes := PackedByteArray()
	bytes.resize(total_samples)
	var samples_per_note := int(SAMPLE_RATE * note_dur)
	var phase: float = 0.0

	for n_idx in range(notes.size()):
		var freq: float = float(notes[n_idx])
		for i in range(samples_per_note):
			var idx := n_idx * samples_per_note + i
			if idx >= total_samples:
				break
			var t := float(i) / samples_per_note
			var env := (1.0 - t)
			phase += freq * (TAU / SAMPLE_RATE)
			var s := sin(phase) * env * vol
			bytes[idx] = clampi(int((s + 1.0) * 127.5), 0, 255)

	return _create_stream(bytes)

func _synth_boss_alarm(dur: float, vol: float) -> AudioStreamWAV:
	var total_samples := int(SAMPLE_RATE * dur)
	var bytes := PackedByteArray()
	bytes.resize(total_samples)
	var phase: float = 0.0

	for i in range(total_samples):
		var t := float(i) / total_samples
		var warble := sin(t * TAU * 4.0) * 20.0
		var freq: float = 110.0 + warble
		phase += freq * (TAU / SAMPLE_RATE)
		var s := (sin(phase) * 0.7 + sin(phase * 2.0) * 0.3) * (1.0 - t * 0.3) * vol
		bytes[i] = clampi(int((s + 1.0) * 127.5), 0, 255)

	return _create_stream(bytes)

func _synth_ambient_loop(dur: float, vol: float) -> AudioStreamWAV:
	var total_samples := int(SAMPLE_RATE * dur)
	var bytes := PackedByteArray()
	bytes.resize(total_samples)

	# Frequencies: D3 (146.83 Hz), A3 (220.0 Hz), F4 (349.23 Hz)
	var f1 := 146.83
	var f2 := 220.00
	var f3 := 349.23
	var p1: float = 0.0
	var p2: float = 0.0
	var p3: float = 0.0

	for i in range(total_samples):
		var t := float(i) / total_samples
		# Smooth window at ends for seamless looping
		var window := sin(t * PI)

		p1 += f1 * (TAU / SAMPLE_RATE)
		p2 += f2 * (TAU / SAMPLE_RATE)
		p3 += f3 * (TAU / SAMPLE_RATE)

		var s := (sin(p1) * 0.45 + sin(p2) * 0.35 + sin(p3) * 0.20) * window * vol
		bytes[i] = clampi(int((s + 1.0) * 127.5), 0, 255)

	return _create_stream(bytes, true)
