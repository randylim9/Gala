extends Node

## Central audio manager: procedural sound synthesis (16-bit), bus routing, volume control,
## and mobile haptics. No audio files needed; everything is generated at startup.
##
## Buses: Master -> (SFX, Music). Volumes are linear 0..1 and saved with the game settings.

signal volumes_changed()

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 24

## Rapid-fire sounds are throttled so dozens of hits per second don't clip into noise.
const MIN_INTERVAL: Dictionary = {
	"shoot": 0.045, "hit": 0.035, "crit": 0.05, "coin": 0.05, "explosion": 0.04, "dialog_blip": 0.035,
}
## Small random pitch shifts keep repeated sounds from feeling robotic.
const PITCH_JITTER: Dictionary = {
	"shoot": 0.06, "hit": 0.10, "coin": 0.05, "explosion": 0.08, "crit": 0.04, "tap": 0.03, "dialog_blip": 0.08,
}

var sfx_enabled: bool = true
var music_enabled: bool = true
var haptics_enabled: bool = true

var master_volume: float = 1.0
var sfx_volume: float = 0.8
var music_volume: float = 0.6

var sound_cache: Dictionary = {}
var sfx_players: Array[AudioStreamPlayer] = []
var current_player_idx: int = 0
var music_player: AudioStreamPlayer = null
var _last_played: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # UI sounds still play while a tutorial pauses the game
	_setup_audio_buses()
	_generate_all_sounds()
	_setup_player_pool()
	_setup_music_player()
	_apply_volumes()

	if music_enabled:
		call_deferred("_safe_start_music")

func _safe_start_music() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	start_music()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		if music_player and music_player.playing:
			music_player.stream_paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		if music_player and music_enabled:
			music_player.stream_paused = false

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

# ── Toggles & volume ────────────────────────────────────────────────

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

## bus: "Master", "SFX" or "Music"; value: linear 0..1.
func set_volume(bus: String, value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	match bus:
		"Master": master_volume = value
		"SFX": sfx_volume = value
		"Music": music_volume = value
		_: return
	_apply_volumes()
	volumes_changed.emit()

func get_volume(bus: String) -> float:
	match bus:
		"Master": return master_volume
		"SFX": return sfx_volume
		"Music": return music_volume
	return 0.0

func _apply_volumes() -> void:
	for pair in [["Master", master_volume], ["SFX", sfx_volume], ["Music", music_volume]]:
		var idx := AudioServer.get_bus_index(pair[0])
		if idx == -1:
			continue
		# linear_to_db(0) = -inf; clamp so the bus stays valid but silent.
		AudioServer.set_bus_volume_db(idx, maxf(linear_to_db(pair[1]), -80.0))

func play_haptic(duration_ms: int = 50) -> void:
	if haptics_enabled and OS.has_feature("mobile"):
		Input.vibrate_handheld(duration_ms)

func play_sfx(sound_name: String) -> void:
	if not sfx_enabled:
		return
	var stream: AudioStreamWAV = sound_cache.get(sound_name, null)
	if not stream or sfx_players.is_empty():
		return

	var now := Time.get_ticks_msec() / 1000.0
	if MIN_INTERVAL.has(sound_name) and now - float(_last_played.get(sound_name, -10.0)) < MIN_INTERVAL[sound_name]:
		return
	_last_played[sound_name] = now

	# Prioritize an idle player so we don't interrupt active playback on the audio thread
	var player: AudioStreamPlayer = null
	for p in sfx_players:
		if not p.playing:
			player = p
			break

	# If all players are busy, safely preempt via round-robin, calling stop() first
	if not player:
		player = sfx_players[current_player_idx]
		current_player_idx = (current_player_idx + 1) % POOL_SIZE
		player.stop()

	# Avoid reassigning stream if already set to avoid thread synchronization overhead
	if player.stream != stream:
		player.stream = stream

	var jitter: float = PITCH_JITTER.get(sound_name, 0.0)
	player.pitch_scale = 1.0 + randf_range(-jitter, jitter) if jitter > 0.0 else 1.0
	player.play()

# ── Sound design ────────────────────────────────────────────────────
# Each generator returns float samples in [-1, 1]; _to_stream() converts to 16-bit PCM.

func _generate_all_sounds() -> void:
	# Combat
	sound_cache["shoot"] = _to_stream(_laser(1300.0, 420.0, 0.07, 0.22))
	sound_cache["hit"] = _to_stream(_hit_thud(0.06, 0.35))
	sound_cache["crit"] = _to_stream(_mix([_tone(1568.0, 0.12, 0.3, "tri", 0.002, 0.5), _tone(2093.0, 0.12, 0.2, "sine", 0.01, 0.5)]))
	sound_cache["explosion"] = _to_stream(_explosion(0.32, 0.55))
	sound_cache["coin"] = _to_stream(_notes([1318.5, 1975.5], 0.055, 0.3, "square", 0.25))
	sound_cache["breach"] = _to_stream(_mix([_sweep(330.0, 90.0, 0.4, 0.45, "square"), _noise(0.25, 0.2)]))
	sound_cache["boss"] = _to_stream(_boss_alarm(0.8, 0.5))
	# Progress & rewards
	sound_cache["upgrade"] = _to_stream(_notes([523.25, 659.25, 783.99, 1046.5], 0.055, 0.35, "tri", 0.6))
	sound_cache["buy"] = _to_stream(_mix([_notes([783.99, 1174.66], 0.06, 0.32, "square", 0.3), _tone(2349.3, 0.18, 0.12, "sine", 0.06, 0.3)]))
	sound_cache["deny"] = _to_stream(_notes([196.0, 155.56], 0.08, 0.32, "square", 0.6))
	sound_cache["rebirth"] = _to_stream(_mix([_notes([392.0, 523.25, 659.25, 783.99, 1046.5, 1318.5, 1568.0], 0.075, 0.38, "tri", 0.7), _shimmer(0.9, 0.12)]))
	sound_cache["stage_clear"] = _to_stream(_notes([659.25, 783.99, 1046.5], 0.08, 0.32, "square", 0.4))
	sound_cache["victory"] = _to_stream(_mix([_notes([523.25, 659.25, 783.99, 1046.5, 783.99, 1046.5], 0.09, 0.36, "square", 0.45), _shimmer(0.7, 0.1)]))
	sound_cache["buff"] = _to_stream(_mix([_sweep(600.0, 1800.0, 0.22, 0.3, "sine"), _shimmer(0.35, 0.15)]))
	sound_cache["claim"] = _to_stream(_mix([_notes([987.77, 1318.5, 1567.98, 1975.53, 2637.0], 0.045, 0.28, "square", 0.25), _shimmer(0.45, 0.12)]))
	# Ultimate
	sound_cache["ult_ready"] = _to_stream(_mix([_notes([880.0, 1108.73, 1318.5, 1760.0], 0.06, 0.3, "tri", 0.6), _shimmer(0.4, 0.1)]))
	sound_cache["ult_fire"] = _to_stream(_mix([_sweep(180.0, 1400.0, 0.35, 0.35, "saw"), _noise(0.6, 0.18), _tone(110.0, 0.7, 0.35, "sine", 0.01, 0.8)]))
	# UI
	sound_cache["click"] = _to_stream(_tone(1650.0, 0.035, 0.28, "tri", 0.001, 0.9))
	sound_cache["tap"] = sound_cache["click"]
	sound_cache["tab"] = _to_stream(_mix([_sweep(500.0, 1100.0, 0.07, 0.18, "sine"), _tone(1320.0, 0.05, 0.12, "tri", 0.002, 0.9)]))
	sound_cache["toggle_on"] = _to_stream(_notes([880.0, 1318.5], 0.045, 0.28, "tri", 0.6))
	sound_cache["toggle_off"] = _to_stream(_notes([1318.5, 880.0], 0.045, 0.24, "tri", 0.6))
	sound_cache["popup"] = _to_stream(_sweep(420.0, 980.0, 0.12, 0.22, "tri"))
	sound_cache["dialog_blip"] = _to_stream(_tone(1046.5, 0.03, 0.14, "square", 0.002, 0.9))
	sound_cache["dialog_next"] = _to_stream(_notes([1174.66, 1567.98], 0.04, 0.22, "tri", 0.6))
	# Music
	sound_cache["bgm_ambient"] = _to_stream(_music_loop(), true)

func _to_stream(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	# Add 16 extra silent padding samples at the end.
	# Godot's audio resampler (AudioStreamPlaybackResampled) performs cubic/hermite interpolation
	# and reads forward samples (idx + 1, idx + 2). Having silent padding prevents buffer over-reads
	# and memory access violations on the audio thread.
	const PADDING_SAMPLES: int = 16
	var total_samples: int = samples.size() + PADDING_SAMPLES
	var bytes := PackedByteArray()
	bytes.resize(total_samples * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	for i in range(samples.size(), total_samples):
		bytes.encode_s16(i * 2, 0)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = bytes
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = samples.size()
	return stream

func _osc(phase: float, wave: String) -> float:
	match wave:
		"square": return 1.0 if fposmod(phase, TAU) < PI else -1.0
		"saw": return fposmod(phase, TAU) / PI - 1.0
		"tri": return 1.0 - 2.0 * absf(fposmod(phase, TAU) / PI - 1.0)
	return sin(phase)

## Attack/decay envelope: quick linear attack, exponential-ish decay. `decay` 0..1 = how much it fades.
func _env(t: float, dur: float, attack: float, decay: float) -> float:
	var a := clampf(t / maxf(attack, 0.0001), 0.0, 1.0)
	var d := 1.0 - decay * (t / dur)
	var tail := clampf((dur - t) / 0.008, 0.0, 1.0)  # 8 ms fade-out prevents clicks
	return a * d * d * tail

func _tone(freq: float, dur: float, vol: float, wave: String = "sine", attack: float = 0.004, decay: float = 0.8) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		phase += freq * TAU / SAMPLE_RATE
		out[i] = _osc(phase, wave) * _env(t, dur, attack, decay) * vol
	return out

func _sweep(f_start: float, f_end: float, dur: float, vol: float, wave: String = "sine") -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var k := float(i) / n
		phase += lerpf(f_start, f_end, k * k * (3.0 - 2.0 * k)) * TAU / SAMPLE_RATE
		out[i] = _osc(phase, wave) * _env(t, dur, 0.003, 0.85) * vol
	return out

## Sequential notes (arpeggio); each note has its own envelope.
func _notes(freqs: Array, note_dur: float, vol: float, wave: String = "tri", decay: float = 0.6) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for f in freqs:
		out.append_array(_tone(float(f), note_dur, vol, wave, 0.003, decay))
	# Let the last note ring a little longer
	out.append_array(_tone(float(freqs[-1]), note_dur * 1.5, vol * 0.5, wave, 0.001, 1.0))
	return out

func _noise(dur: float, vol: float) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.35)  # simple low-pass for a softer hiss
		out[i] = lp * _env(t, dur, 0.002, 1.0) * vol
	return out

## Sparkly high-frequency glitter layered on reward sounds.
func _shimmer(dur: float, vol: float) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var p1 := 0.0
	var p2 := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		p1 += 3136.0 * TAU / SAMPLE_RATE
		p2 += 4186.0 * TAU / SAMPLE_RATE
		var trem := 0.5 + 0.5 * sin(t * TAU * 18.0)
		out[i] = (sin(p1) + sin(p2)) * 0.5 * trem * _env(t, dur, 0.02, 1.0) * vol
	return out

func _laser(f_start: float, f_end: float, dur: float, vol: float) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var k := float(i) / n
		phase += lerpf(f_start, f_end, sqrt(k)) * TAU / SAMPLE_RATE
		# Square + sine blend: bright but not harsh
		out[i] = (_osc(phase, "square") * 0.35 + sin(phase) * 0.65) * _env(t, dur, 0.001, 1.0) * vol
	return out

func _hit_thud(dur: float, vol: float) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		phase += lerpf(260.0, 90.0, float(i) / n) * TAU / SAMPLE_RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.5)
		out[i] = (sin(phase) * 0.7 + lp * 0.45) * _env(t, dur, 0.001, 1.0) * vol
	return out

func _explosion(dur: float, vol: float) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var k := float(i) / n
		phase += lerpf(120.0, 38.0, k) * TAU / SAMPLE_RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), lerpf(0.6, 0.12, k))  # noise gets darker as it fades
		out[i] = (sin(phase) * 0.55 + lp * 0.6) * pow(1.0 - k, 1.6) * clampf(t / 0.002, 0.0, 1.0) * vol
	return out

func _boss_alarm(dur: float, vol: float) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var freq: float = 220.0 if fposmod(t, 0.2) < 0.1 else 165.0  # two-tone siren
		phase += freq * TAU / SAMPLE_RATE
		out[i] = (_osc(phase, "square") * 0.4 + sin(phase * 0.5) * 0.6) * _env(t, dur, 0.01, 0.4) * vol
	return out

func _mix(layers: Array) -> PackedFloat32Array:
	var n := 0
	for l in layers:
		n = maxi(n, (l as PackedFloat32Array).size())
	var out := PackedFloat32Array()
	out.resize(n)
	for l in layers:
		var arr: PackedFloat32Array = l
		for i in arr.size():
			out[i] += arr[i]
	return out

## 8-second loop (4 chords x 2 s, ~120 BPM): soft pad + bass + gentle arpeggio.
## Every voice fades to zero at its own boundaries, so the loop point is click-free.
func _music_loop() -> PackedFloat32Array:
	const CHORD_DUR := 2.0
	# Dm - Bb - F - C (space-y, slightly melancholic)
	var chords := [
		[146.83, 174.61, 220.00], [116.54, 146.83, 174.61],
		[174.61, 220.00, 261.63], [130.81, 164.81, 196.00],
	]
	var n := int(SAMPLE_RATE * CHORD_DUR * chords.size())
	var out := PackedFloat32Array()
	out.resize(n)
	var per_chord := int(SAMPLE_RATE * CHORD_DUR)
	var step := int(SAMPLE_RATE * 0.25)  # arpeggio eighth notes

	for c in chords.size():
		var notes: Array = chords[c]
		var base := c * per_chord
		var ph := [0.0, 0.0, 0.0]
		var bass_ph := 0.0
		var arp_ph := 0.0
		for i in per_chord:
			var t := float(i) / SAMPLE_RATE
			# Pad: slow swell in/out within the chord
			var pad_env := clampf(t / 0.35, 0.0, 1.0) * clampf((CHORD_DUR - t) / 0.35, 0.0, 1.0)
			var pad := 0.0
			for v in 3:
				ph[v] += notes[v] * 2.0 * TAU / SAMPLE_RATE
				pad += sin(ph[v]) + 0.25 * sin(ph[v] * 2.0)
			pad *= pad_env * 0.05
			# Bass: root an octave down, gentle pulse on beats
			bass_ph += notes[0] * 0.5 * TAU / SAMPLE_RATE
			var beat_t := fposmod(t, 0.5)
			var bass := sin(bass_ph) * (0.5 + 0.5 * exp(-beat_t * 6.0)) * pad_env * 0.11
			# Arpeggio: cycle chord tones two octaves up, short plucks
			var arp_idx := int(i / step) % 4
			var arp_freq: float = notes[[0, 1, 2, 1][arp_idx]] * 4.0
			arp_ph += arp_freq * TAU / SAMPLE_RATE
			var local := float(i % step) / SAMPLE_RATE
			var arp := _osc(arp_ph, "tri") * exp(-local * 9.0) * clampf(local / 0.004, 0.0, 1.0) * clampf((0.25 - local) / 0.01, 0.0, 1.0) * 0.06
			out[base + i] = pad + bass + arp
	return out
