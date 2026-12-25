class_name AudioSystem
extends Node

@export_range(0.0, 1.0) var master_volume: float = 0.65

var _player_stream: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _mix_rate: float = 22050.0

# Continuous synthesis states (zero external files needed!)
var _rng_state: int = 2463534242
var _wind_lp: float = 0.0
var _wind_lp2: float = 0.0
var _rain_hp: float = 0.0
var _rain_lp: float = 0.0
var _rain_lp2: float = 0.0
var _rain_drop_timer: float = 0.14
var _wave_lp: float = 0.0
var _time_acc: float = 0.0

# Target environment levels smoothed each sample block
var _target_wind: float = 0.15
var _target_rain: float = 0.0
var _target_waves: float = 0.12
var _target_night: float = 0.0
var _target_meadow: float = 0.6
var _target_birds: float = 0.55

var _cur_wind: float = 0.15
var _cur_rain: float = 0.0
var _cur_waves: float = 0.12
var _cur_night: float = 0.0
var _bird_call_timer: float = 1.4
var _crow_ambient_timer: float = 6.5
var _toad_timer: float = 2.8
var _owl_timer: float = 14.0
var _cricket_timer: float = 2.6
var _hopper_timer: float = 4.4
var _daylight_factor: float = 0.8

# Triggered one-shot procedural SFX queue
var _sfx_timers: Array[Dictionary] = []


func _ready() -> void:
	_setup_audio()


func _setup_audio() -> void:
	if _player_stream != null:
		return
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = _mix_rate
	gen.buffer_length = 0.25

	_player_stream = AudioStreamPlayer.new()
	_player_stream.name = "ProceduralAmbient"
	_player_stream.stream = gen
	_player_stream.volume_db = linear_to_db(maxf(master_volume, 0.001))
	add_child(_player_stream)
	_player_stream.play()
	_playback = _player_stream.get_stream_playback() as AudioStreamGeneratorPlayback


func set_volume(val: float) -> void:
	master_volume = clampf(val, 0.0, 1.0)
	if _player_stream != null:
		_player_stream.volume_db = linear_to_db(maxf(master_volume, 0.0005))
		_player_stream.stream_paused = master_volume <= 0.005


func update_environment(rain_amt: float, altitude_norm: float, shore_proximity: float, is_gliding: bool, night_factor: float, bird_density: float = 0.5, meadow_factor: float = 0.6) -> void:
	_target_wind = clampf(0.14 + altitude_norm * 0.42 + (0.48 if is_gliding else 0.0), 0.08, 0.95)
	_target_rain = clampf(rain_amt, 0.0, 1.0)
	_target_waves = clampf(shore_proximity * 0.45, 0.0, 0.45)
	_target_night = clampf(night_factor, 0.0, 1.0)
	_target_meadow = clampf(meadow_factor, 0.0, 1.0)
	_daylight_factor = clampf(1.0 - night_factor * 1.15, 0.0, 1.0)
	# Birds sing most vibrantly in dry clear daylight & dawn/morning near real flocks!
	_target_birds = clampf(bird_density * _daylight_factor * (1.0 - rain_amt * 0.72), 0.0, 1.0)


func play_footstep(surface: String, intensity: float = 1.0) -> void:
	if master_volume <= 0.01:
		return
	var v := clampf(intensity, 0.35, 1.5) * (0.86 + absf(_fast_noise()) * 0.24)
	var pitch_j := 0.90 + absf(_fast_noise()) * 0.20

	# Softened, warm, gentle footsteps (toned down ~55-65% with smoother filtering)
	match surface:
		"snow":
			_sfx_timers.append({"kind": "snow_crunch", "age": 0.0, "dur": 0.145 * pitch_j, "lp": 0.22, "amp": 0.095 * v, "state": 0.0, "state2": 0.0, "phase": 0.0})
			_sfx_timers.append({"kind": "noise_burst", "age": -0.025, "dur": 0.08, "lp": 0.30, "amp": 0.032 * v, "state": 0.0})
		"rock":
			_sfx_timers.append({"kind": "stone_tap", "age": 0.0, "dur": 0.052, "lp": 0.26 * pitch_j, "amp": 0.115 * v, "state": 0.0, "phase": 0.0})
			_sfx_timers.append({"kind": "noise_burst", "age": -0.02, "dur": 0.045, "lp": 0.32, "amp": 0.038 * v, "state": 0.0})
			if absf(_fast_noise()) > 0.45:
				_sfx_timers.append({"kind": "noise_burst", "age": -0.062, "dur": 0.032, "lp": 0.36, "amp": 0.026 * v, "state": 0.0})
		"volcanic":
			_sfx_timers.append({"kind": "stone_tap", "age": 0.0, "dur": 0.064, "lp": 0.20 * pitch_j, "amp": 0.105 * v, "state": 0.0, "phase": 0.0})
			_sfx_timers.append({"kind": "noise_burst", "age": -0.01, "dur": 0.10, "lp": 0.30, "amp": 0.062 * v, "state": 0.0})
		"sand":
			_sfx_timers.append({"kind": "band_brush", "age": 0.0, "dur": 0.165, "lp": 0.20 * pitch_j, "hp": 0.05, "amp": 0.078 * v, "state": 0.0, "state2": 0.0})
		"water":
			_sfx_timers.append({"kind": "band_brush", "age": 0.0, "dur": 0.21, "lp": 0.32 * pitch_j, "hp": 0.08, "amp": 0.11 * v, "state": 0.0, "state2": 0.0})
			_sfx_timers.append({"kind": "bubble", "age": -0.03, "dur": 0.09, "amp": 0.048 * v, "phase": 0.0, "freq": 400.0 * pitch_j})
		_:
			_sfx_timers.append({"kind": "noise_burst", "age": 0.0, "dur": 0.068, "lp": 0.075 * pitch_j, "amp": 0.072 * v, "state": 0.0})
			_sfx_timers.append({"kind": "band_brush", "age": -0.012, "dur": 0.11, "lp": 0.30, "hp": 0.11, "amp": 0.042 * v, "state": 0.0, "state2": 0.0})


func play_sword_whoosh() -> void:
	if master_volume <= 0.01:
		return
	_sfx_timers.append({"kind": "whoosh", "age": 0.0, "dur": 0.22, "amp": 0.28, "state": 0.0})


func play_glider_open() -> void:
	if master_volume <= 0.01:
		return
	_sfx_timers.append({"kind": "whoosh", "age": 0.0, "dur": 0.34, "amp": 0.24, "state": 0.0})


func play_thunder(distance_m: float = 400.0, strength: float = 1.0) -> void:
	if master_volume <= 0.01:
		return
	var prox := clampf(1.0 - (distance_m - 180.0) / 980.0, 0.20, 1.0)
	var delay := clampf(distance_m / 340.0, 0.35, 3.2)
	var v := clampf(strength, 0.3, 1.3) * prox
	# Close lightning hits with a crisp snapping crack right before the boom
	if prox > 0.55:
		_sfx_timers.append({
			"kind": "thunder_crack",
			"age": -delay,
			"dur": 0.32 + (1.0 - prox) * 0.20,
			"amp": 0.42 * v,
			"state": 0.0,
			"state2": 0.0,
		})
	# Deep multi-second rolling thunder rumble echoing across the valley
	var rum_dur := 3.4 + (1.0 - prox) * 2.2
	_sfx_timers.append({
		"kind": "thunder_rumble",
		"age": -(delay + 0.06),
		"dur": rum_dur,
		"amp": 0.58 * v,
		"lp": lerpf(0.016, 0.036, prox),
		"state": 0.0,
		"state2": 0.0,
		"seed": absf(_fast_noise()) * 17.0,
	})
	# Soft distant mountain echo tail
	_sfx_timers.append({
		"kind": "thunder_rumble",
		"age": -(delay + 1.05 + absf(_fast_noise()) * 0.65),
		"dur": rum_dur * 0.85,
		"amp": 0.24 * v,
		"lp": 0.014,
		"state": 0.0,
		"state2": 0.0,
		"seed": absf(_fast_noise()) * 29.0,
	})


func play_splash(strength: float) -> void:
	if master_volume <= 0.01:
		return
	var s := clampf(strength, 0.25, 1.8)
	_sfx_timers.append({"kind": "noise_burst", "age": 0.0, "dur": 0.26 + s * 0.16, "lp": 0.24, "amp": 0.22 * s, "state": 0.0})


func play_torch_ignite() -> void:
	if master_volume <= 0.01:
		return
	_sfx_timers.append({"kind": "whoosh", "age": 0.0, "dur": 0.28, "amp": 0.22, "state": 0.0})


func play_firework_launch(dist_m: float = 0.0) -> void:
	if master_volume <= 0.01 or dist_m > 190.0:
		return
	var att := clampf(1.0 - smoothstep(18.0, 185.0, dist_m), 0.0, 1.0)
	var delay := clampf(dist_m / 343.0, 0.0, 0.65)
	_sfx_timers.append({"kind": "fw_whistle", "age": -delay, "dur": 1.15, "freq": 420.0 + randf_range(-40.0, 40.0), "amp": 0.085 * att, "phase": 0.0})
	_sfx_timers.append({"kind": "whoosh", "age": -delay, "dur": 0.52, "amp": 0.16 * att, "state": 0.0})


func play_firework_burst(is_flare: bool = false, dist_m: float = 0.0) -> void:
	if master_volume <= 0.01:
		return
	# Realistic speed-of-sound delay (~343 m/s) so distant sky bursts echo in after the flash!
	var snd_delay := clampf(dist_m / 343.0, 0.0, 0.85)
	# Direct bang only audible when sufficiently close (< ~215m), rolling off warmly with distance
	var direct_att := clampf(1.0 - smoothstep(28.0, 215.0, dist_m), 0.0, 1.0)
	var air_lp := lerpf(0.16, 0.055, clampf(dist_m / 180.0, 0.0, 1.0))

	if direct_att > 0.03:
		_sfx_timers.append({
			"kind": "stone_tap",
			"age": -snd_delay,
			"dur": 0.46 if is_flare else 0.62,
			"lp": air_lp * 0.85,
			"amp": (0.38 if is_flare else 0.48) * direct_att,
			"state": 0.0,
			"phase": 0.0,
		})
		_sfx_timers.append({
			"kind": "noise_burst",
			"age": -(snd_delay + 0.02),
			"dur": 1.05 if is_flare else 1.35,
			"lp": air_lp,
			"amp": 0.24 * direct_att,
			"state": 0.0,
		})
		# Crisp crackling glitter tail only audible reasonably close (< 115m)
		var crackle_att := clampf(1.0 - smoothstep(22.0, 115.0, dist_m), 0.0, 1.0)
		if crackle_att > 0.05:
			for _i in range(7):
				_sfx_timers.append({
					"kind": "noise_burst",
					"age": -(snd_delay + randf_range(0.16, 1.55)),
					"dur": randf_range(0.03, 0.075),
					"lp": 0.56,
					"amp": randf_range(0.05, 0.11) * crackle_att,
					"state": 0.0,
				})

	# Soft rolling mountain-valley echoes (carry slightly farther than the sharp direct crack!)
	var echo_att := clampf(1.0 - smoothstep(60.0, 290.0, dist_m), 0.0, 1.0)
	if echo_att > 0.04:
		var e1_delay := snd_delay + randf_range(0.48, 0.72)
		var e2_delay := e1_delay + randf_range(0.55, 0.85)
		_sfx_timers.append({"kind": "noise_burst", "age": -e1_delay, "dur": 1.25, "lp": 0.048, "amp": 0.14 * echo_att, "state": 0.0})
		_sfx_timers.append({"kind": "noise_burst", "age": -e2_delay, "dur": 1.45, "lp": 0.036, "amp": 0.08 * echo_att, "state": 0.0})


func play_shard_pickup(combo_step: int = 0, is_metal: bool = false) -> void:
	if master_volume <= 0.01:
		return
	# Bright ascending major pentatonic chime as magnetized shards fly into your pouch!
	var scale_hz: Array[float] = [1046.5, 1174.7, 1318.5, 1568.0, 1760.0, 2093.0, 2349.3, 2637.0]
	var f: float = scale_hz[clampi(combo_step, 0, scale_hz.size() - 1)] * randf_range(0.992, 1.008)
	_sfx_timers.append({
		"kind": "shard_ping",
		"age": 0.0,
		"dur": 0.26 if not is_metal else 0.30,
		"freq": f,
		"harm": 2.75 if is_metal else 2.0,
		"amp": 0.14 if not is_metal else 0.15,
		"phase": 0.0,
	})
	_sfx_timers.append({
		"kind": "shard_ping",
		"age": -0.022,
		"dur": 0.20,
		"freq": f * 1.5,
		"harm": 2.0,
		"amp": 0.055,
		"phase": 0.0,
	})


func play_object_break(kind: String, intensity: float = 1.0) -> void:
	if master_volume <= 0.01:
		return
	var v := clampf(intensity, 0.35, 1.4)
	match kind:
		"crystal":
			# Sparkling shimmering crystal shatter chime + glassy tinkles
			for i in range(4):
				var f := 1480.0 + float(i) * 440.0 + absf(_fast_noise()) * 260.0
				_sfx_timers.append({
					"kind": "chime",
					"age": -float(i) * 0.028,
					"dur": 0.28 + absf(_fast_noise()) * 0.14,
					"freq": f,
					"amp": (0.14 - float(i) * 0.022) * v,
					"phase": 0.0,
				})
			_sfx_timers.append({"kind": "noise_burst", "age": 0.0, "dur": 0.09, "lp": 0.62, "amp": 0.16 * v, "state": 0.0})
		"metal":
			# Bright metallic clang + ringing overtone
			var base_f := 620.0 + absf(_fast_noise()) * 160.0
			_sfx_timers.append({"kind": "chime", "age": 0.0, "dur": 0.42, "freq": base_f, "amp": 0.18 * v, "phase": 0.0})
			_sfx_timers.append({"kind": "chime", "age": 0.0, "dur": 0.26, "freq": base_f * 2.42, "amp": 0.11 * v, "phase": 0.0})
			_sfx_timers.append({"kind": "stone_tap", "age": 0.0, "dur": 0.07, "lp": 0.45, "amp": 0.18 * v, "state": 0.0, "phase": 0.0})
		"snow":
			# Soft wintry powdery poof
			_sfx_timers.append({"kind": "snow_crunch", "age": 0.0, "dur": 0.26, "lp": 0.24, "amp": 0.22 * v, "state": 0.0, "state2": 0.0, "phase": 0.0})
			_sfx_timers.append({"kind": "noise_burst", "age": -0.02, "dur": 0.18, "lp": 0.16, "amp": 0.14 * v, "state": 0.0})
		"wood":
			# Crisp wooden snap + crackling splinters
			_sfx_timers.append({"kind": "stone_tap", "age": 0.0, "dur": 0.075, "lp": 0.28, "amp": 0.22 * v, "state": 0.0, "phase": 0.0})
			_sfx_timers.append({"kind": "noise_burst", "age": -0.025, "dur": 0.11, "lp": 0.34, "amp": 0.13 * v, "state": 0.0})
		"stone":
			# Punchy rock crack + tumbling gravel crumble
			_sfx_timers.append({"kind": "stone_tap", "age": 0.0, "dur": 0.11, "lp": 0.18, "amp": 0.28 * v, "state": 0.0, "phase": 0.0})
			_sfx_timers.append({"kind": "noise_burst", "age": -0.01, "dur": 0.22, "lp": 0.22, "amp": 0.20 * v, "state": 0.0})
			_sfx_timers.append({"kind": "noise_burst", "age": -0.08, "dur": 0.14, "lp": 0.30, "amp": 0.12 * v, "state": 0.0})
		_:
			# Crisp leafy snip-rustle for flowers, bushes, and moss
			_sfx_timers.append({"kind": "band_brush", "age": 0.0, "dur": 0.14, "lp": 0.42, "hp": 0.14, "amp": 0.16 * v, "state": 0.0, "state2": 0.0})


func play_crow_caw(intensity: float = 0.85) -> void:
	if master_volume <= 0.01:
		return
	# Authentic throaty "kraaa — kraaa" crow call with varied count, pitch & length
	var base_f := 470.0 + absf(_fast_noise()) * 165.0
	var count := 1 + (int(absf(_fast_noise()) * 30.0) % 3)
	var t_off := 0.0
	for i in range(count):
		var dur := 0.26 + absf(_fast_noise()) * 0.16
		_sfx_timers.append({
			"kind": "crow_caw",
			"age": -t_off,
			"dur": dur,
			"freq": base_f * (0.93 + absf(_fast_noise()) * 0.14),
			"amp": clampf(intensity, 0.2, 1.0) * (0.12 if i == 0 else 0.085),
			"phase": 0.0,
			"state": 0.0,
		})
		t_off += dur + 0.10 + absf(_fast_noise()) * 0.14


func _spawn_toad_croak(shore_strength: float) -> void:
	var vol := clampf(shore_strength * (0.55 + absf(_fast_noise()) * 0.55), 0.15, 1.0)
	var base_f := 165.0 + absf(_fast_noise()) * 78.0
	var croaks := 2 if absf(_fast_noise()) > 0.3 else 1
	for i in range(croaks):
		_sfx_timers.append({
			"kind": "toad_croak",
			"age": -float(i) * 0.34,
			"dur": 0.22 + absf(_fast_noise()) * 0.10,
			"freq": base_f * (0.95 + absf(_fast_noise()) * 0.10),
			"amp": 0.072 * vol,
			"phase": 0.0,
			"state": 0.0,
		})


func _spawn_owl_hoot() -> void:
	var base_f := 315.0 + absf(_fast_noise()) * 55.0
	# Soft hollow "hoo ... hoo-hoo" echoing across the night valley
	var pattern := [[0.0, 0.34, 1.0], [0.58, 0.24, 0.94], [0.92, 0.42, 0.86]]
	for p: Array in pattern:
		_sfx_timers.append({
			"kind": "owl_hoot",
			"age": -float(p[0]),
			"dur": float(p[1]),
			"freq": base_f * float(p[2]),
			"amp": 0.036,
			"phase": 0.0,
		})


func _spawn_cricket_chirp(strength: float) -> void:
	# Varied natural meadow cricket trills (instead of one locked repeating sine chirp everywhere!)
	var base_f := randf_range(3450.0, 4450.0)
	var pulses := randi_range(2, 4)
	var vol := clampf(strength * randf_range(0.35, 0.95), 0.08, 1.0) * 0.022
	var gap := randf_range(0.068, 0.095)
	for i in range(pulses):
		_sfx_timers.append({
			"kind": "cricket_pulse",
			"age": -float(i) * gap,
			"dur": randf_range(0.036, 0.052),
			"freq": base_f * randf_range(0.97, 1.03),
			"amp": vol * randf_range(0.8, 1.15),
			"phase": 0.0,
		})


func _spawn_grasshopper_buzz(strength: float) -> void:
	var vol := clampf(strength * randf_range(0.4, 0.95), 0.1, 1.0) * 0.032
	_sfx_timers.append({
		"kind": "band_brush",
		"age": 0.0,
		"dur": randf_range(0.28, 0.55),
		"lp": 0.44,
		"hp": 0.16,
		"amp": vol,
		"state": 0.0,
		"state2": 0.0,
	})


func _spawn_bird_melody(strength: float) -> void:
	# Varied melodic motifs inspired by robins, bluebirds, swallows & forest thrushes
	var style := randi() % 4
	var dist_vol := clampf(strength * randf_range(0.45, 1.08), 0.12, 1.0)
	var base_freq := randf_range(1950.0, 3800.0)

	match style:
		0:
			# Robin: cheerful 3-5 rising/falling clear whistle phrase
			var notes := randi_range(3, 5)
			var t_off := 0.0
			for n_i in range(notes):
				var f := base_freq * randf_range(0.86, 1.28)
				var d := randf_range(0.09, 0.16)
				var bend := -0.18 if (n_i % 2 == 1) else 0.22
				_sfx_timers.append({"kind": "bird_note", "age": -t_off, "dur": d, "freq": f, "bend": bend, "vib": 16.0, "amp": 0.055 * dist_vol, "phase": 0.0})
				t_off += d + randf_range(0.05, 0.13)
		1:
			# Bluebird: soft warm warbling two-tone descending melody
			var d1 := randf_range(0.16, 0.24)
			_sfx_timers.append({"kind": "bird_note", "age": 0.0, "dur": d1, "freq": base_freq * 1.15, "bend": -0.24, "vib": 24.0, "amp": 0.048 * dist_vol, "phase": 0.0})
			_sfx_timers.append({"kind": "bird_note", "age": -(d1 + 0.08), "dur": 0.20, "freq": base_freq * 0.90, "bend": -0.16, "vib": 22.0, "amp": 0.042 * dist_vol, "phase": 0.0})
		2:
			# Swallow: quick sparkling rapid staccato chirps
			var chirps := randi_range(4, 6)
			var t_off := 0.0
			for _c in range(chirps):
				var f := base_freq * randf_range(1.12, 1.46)
				var d := randf_range(0.048, 0.080)
				_sfx_timers.append({"kind": "bird_note", "age": -t_off, "dur": d, "freq": f, "bend": 0.32, "vib": 34.0, "amp": 0.038 * dist_vol, "phase": 0.0})
				t_off += d + randf_range(0.035, 0.070)
		_:
			# Forest Thrush: long dreamy echoing flute-like call with gentle vibrato
			var d := randf_range(0.34, 0.52)
			var f := randf_range(1750.0, 2900.0)
			_sfx_timers.append({"kind": "bird_note", "age": 0.0, "dur": d, "freq": f, "bend": 0.10, "vib": 10.5, "amp": 0.052 * dist_vol, "phase": 0.0})


func _fast_noise() -> float:
	# Fast xorshift PRNG in [-1, 1]
	var x := _rng_state
	x ^= (x << 13) & 0xFFFFFFFF
	x ^= (x >> 17) & 0xFFFFFFFF
	x ^= (x << 5) & 0xFFFFFFFF
	_rng_state = x
	return float(x & 0xFFFF) / 32768.0 - 1.0


func _process(delta: float) -> void:
	if _playback == null or master_volume <= 0.005:
		return

	# Schedule varied melodic birdsong phrases scaled by nearby bird flock density & time of day
	if _target_birds > 0.06:
		_bird_call_timer -= delta
		if _bird_call_timer <= 0.0:
			_spawn_bird_melody(_target_birds)
			# Busier flocks sing more frequently; distant lone birds leave long calm silences
			var min_gap := lerpf(3.2, 0.85, _target_birds)
			var max_gap := lerpf(7.8, 2.8, _target_birds)
			_bird_call_timer = randf_range(min_gap, max_gap)
	else:
		_bird_call_timer = 1.6

	# Occasional distant crow "kraaa" calls drifting across the hills & dead trees
	if _daylight_factor > 0.25 and _target_rain < 0.65:
		_crow_ambient_timer -= delta
		if _crow_ambient_timer <= 0.0:
			play_crow_caw(0.32 + absf(_fast_noise()) * 0.26)
			_crow_ambient_timer = randf_range(9.5, 21.0)

	# Evening/night pond toads & frogs croaking near lakes and ponds
	if _target_night > 0.22 and _target_waves > 0.05:
		_toad_timer -= delta
		if _toad_timer <= 0.0:
			_spawn_toad_croak(clampf(_target_waves * 2.2 * _target_night, 0.2, 1.0))
			_toad_timer = randf_range(2.2, 6.2)

	# Rare distant hollow owl hoot echoing through deep night
	if _target_night > 0.65:
		_owl_timer -= delta
		if _owl_timer <= 0.0:
			_spawn_owl_hoot()
			_owl_timer = randf_range(16.0, 32.0)

	# Varied nighttime crickets & grasshoppers — only in grassy meadows, never on snowy peaks or ocean!
	if _target_night > 0.22 and _target_meadow > 0.15 and _target_rain < 0.55:
		_cricket_timer -= delta
		if _cricket_timer <= 0.0:
			_spawn_cricket_chirp(_target_meadow * _target_night)
			_cricket_timer = randf_range(1.8, 6.2)
		_hopper_timer -= delta
		if _hopper_timer <= 0.0:
			_spawn_grasshopper_buzz(_target_meadow * _target_night)
			_hopper_timer = randf_range(3.2, 9.2)

	var frames := _playback.get_frames_available()
	if frames <= 0:
		return

	var dt := 1.0 / _mix_rate
	var smooth_rate := 0.0005

	for _i in range(frames):
		_time_acc += dt
		_cur_wind += (_target_wind - _cur_wind) * smooth_rate
		_cur_rain += (_target_rain - _cur_rain) * smooth_rate
		_cur_waves += (_target_waves - _cur_waves) * smooth_rate
		_cur_night += (_target_night - _cur_night) * smooth_rate

		var white := _fast_noise()

		# 1. Soft mountain & gliding wind (double low-pass brownian breeze with gentle swell)
		var wind_mod := 0.72 + 0.28 * sin(_time_acc * 0.34) * cos(_time_acc * 0.17)
		var w_cut := 0.018 + _cur_wind * 0.045
		_wind_lp += (white - _wind_lp) * w_cut
		_wind_lp2 += (_wind_lp - _wind_lp2) * (w_cut * 0.85)
		var wind_sig := _wind_lp2 * _cur_wind * wind_mod * 1.45

		# 2. Cozy, gentle, soft rain bed (warm double low-pass patter with slow breathing swell — never harsh static!)
		var r_white := _fast_noise()
		_rain_hp += (r_white - _rain_hp) * 0.028
		var r_mid := r_white - _rain_hp
		_rain_lp += (r_mid - _rain_lp) * 0.16
		_rain_lp2 += (_rain_lp - _rain_lp2) * 0.22
		var rain_swell := 0.78 + 0.22 * sin(_time_acc * 0.31) * cos(_time_acc * 0.13)
		var rain_sig := _rain_lp2 * _cur_rain * rain_swell * 0.16

		# Occasional soft delicate water-droplet plinks for organic cozy rain texture
		if _cur_rain > 0.06:
			_rain_drop_timer -= dt * (0.45 + _cur_rain * 1.65)
			if _rain_drop_timer <= 0.0:
				_rain_drop_timer = 0.07 + absf(_fast_noise()) * 0.26
				if _sfx_timers.size() < 28:
					_sfx_timers.append({
						"kind": "rain_plink",
						"age": 0.0,
						"dur": 0.042 + absf(_fast_noise()) * 0.036,
						"freq": 520.0 + absf(_fast_noise()) * 980.0,
						"amp": (0.014 + absf(_fast_noise()) * 0.022) * _cur_rain,
						"phase": 0.0,
					})

		# 3. Gentle lake/ocean shoreline waves lapping softly
		var surf_env := pow(sin(_time_acc * 0.46) * 0.5 + 0.5, 2.2)
		_wave_lp += (white - _wave_lp) * (0.014 + surf_env * 0.045)
		var wave_sig := _wave_lp * _cur_waves * (0.35 + surf_env * 0.85) * 1.2

		# 4. Nighttime insect chorus is now scheduled as varied meadow-only one-shots above
		var night_sig := 0.0

		# 5. One-shot layered interactive SFX (surface footsteps, sword whoosh, glider snap, splashes)
		var sfx_sig := 0.0
		var j := _sfx_timers.size() - 1
		while j >= 0:
			var s: Dictionary = _sfx_timers[j]
			var age: float = float(s["age"]) + dt
			var dur: float = s["dur"]
			if age < 0.0:
				s["age"] = age
				j -= 1
				continue
			if age >= dur:
				_sfx_timers.remove_at(j)
				j -= 1
				continue
			var t := age / dur
			var kind: String = s["kind"]
			var n := _fast_noise()

			if kind == "snow_crunch":
				# Layered crisp powdery crunch + cold crystalline squeak
				var env := sin(t * PI) * (0.65 + 0.35 * sin(t * PI * 3.0))
				var hp_s: float = float(s["state2"]) + (n - float(s["state2"])) * 0.16
				var lp_s: float = float(s["state"]) + ((n - hp_s) - float(s["state"])) * float(s["lp"])
				var ph: float = float(s["phase"]) + (1650.0 + t * 520.0) * TAU * dt
				var squeak := sin(ph) * exp(-pow((t - 0.42) * 4.5, 2.0)) * 0.08
				sfx_sig += (lp_s + squeak) * env * float(s["amp"])
				s["state"] = lp_s
				s["state2"] = hp_s
				s["phase"] = ph
			elif kind == "stone_tap":
				# Sharp woody/mineral resonant clack
				var env := exp(-t * 14.0)
				var ph: float = float(s["phase"]) + (240.0 * (1.0 - t * 0.35)) * TAU * dt
				var st: float = float(s["state"]) + (n - float(s["state"])) * float(s["lp"])
				sfx_sig += (st * 0.72 + sin(ph) * 0.55) * env * float(s["amp"])
				s["state"] = st
				s["phase"] = ph
			elif kind == "band_brush":
				var env := sin(t * PI) * (1.0 - t * 0.25)
				var hp_b: float = float(s["state2"]) + (n - float(s["state2"])) * float(s["hp"])
				var bp: float = float(s["state"]) + ((n - hp_b) - float(s["state"])) * float(s["lp"])
				sfx_sig += bp * env * float(s["amp"])
				s["state"] = bp
				s["state2"] = hp_b
			elif kind == "bubble":
				var env := exp(-t * 6.5) * sin(minf(t * 5.0, 1.0) * PI * 0.5)
				var freq: float = float(s["freq"]) * (1.0 + t * 1.15)
				var ph: float = float(s["phase"]) + freq * TAU * dt
				sfx_sig += sin(ph) * env * float(s["amp"])
				s["phase"] = ph
			elif kind == "bird_note":
				# Pure expressive melodic bird whistle with pitch bend & natural vibrato
				var env := sin(t * PI) * (1.0 - t * 0.18)
				var base_f: float = s["freq"]
				var bend_f := base_f * (1.0 + float(s["bend"]) * t)
				var vib := sin(t * float(s["vib"]) * TAU) * (base_f * 0.025)
				var ph: float = float(s["phase"]) + (bend_f + vib) * TAU * dt
				sfx_sig += (sin(ph) * 0.82 + sin(ph * 2.0) * 0.18) * env * float(s["amp"])
				s["phase"] = ph
			elif kind == "crow_caw":
				# Rich throaty "kraaa" harmonic cry falling softly in pitch
				var env := sin(t * PI) * (1.0 - t * 0.22)
				var f: float = float(s["freq"]) * (1.0 - t * 0.24)
				var ph: float = float(s["phase"]) + f * TAU * dt
				var rasp := sin(ph) + 0.62 * sin(ph * 2.02) + 0.38 * sin(ph * 3.05) + 0.22 * sin(ph * 4.1) + n * 0.32
				var st: float = float(s["state"]) + (rasp * 0.38 - float(s["state"])) * 0.32
				sfx_sig += st * env * float(s["amp"])
				s["phase"] = ph
				s["state"] = st
			elif kind == "toad_croak":
				# Deep mellow pulsing pond toad/frog croak
				var env := sin(t * PI) * (0.55 + 0.45 * sin(t * 28.0 * PI))
				var f: float = float(s["freq"]) * (0.94 + t * 0.14)
				var ph: float = float(s["phase"]) + f * TAU * dt
				var croak := sin(ph) * 0.72 + sin(ph * 2.0) * 0.28
				var st: float = float(s["state"]) + (croak - float(s["state"])) * 0.35
				sfx_sig += st * env * float(s["amp"])
				s["phase"] = ph
				s["state"] = st
			elif kind == "owl_hoot":
				# Warm soft hollow nighttime owl hoot
				var env := sin(t * PI) * (1.0 - t * 0.15)
				var f: float = float(s["freq"]) * (1.0 - t * 0.04)
				var ph: float = float(s["phase"]) + f * TAU * dt
				sfx_sig += (sin(ph) * 0.90 + sin(ph * 2.0) * 0.10) * env * float(s["amp"])
				s["phase"] = ph
			elif kind == "chime":
				# Bright glassy / metallic ringing overtone for shattering crystals & ore
				var env := exp(-t * 6.8) * sin(minf(t * 14.0, 1.0) * PI * 0.5)
				var f: float = float(s["freq"])
				var ph: float = float(s["phase"]) + f * TAU * dt
				sfx_sig += (sin(ph) * 0.72 + sin(ph * 2.71) * 0.28) * env * float(s["amp"])
				s["phase"] = ph
			elif kind == "cricket_pulse":
				var env := sin(t * PI)
				var f: float = float(s["freq"])
				var ph: float = float(s["phase"]) + f * TAU * dt
				sfx_sig += sin(ph) * env * float(s["amp"])
				s["phase"] = ph
			elif kind == "shard_ping":
				# Clean sparkling jewel pickup ping with soft upper bell overtone
				var env := exp(-t * 9.5) * sin(minf(t * 26.0, 1.0) * PI * 0.5)
				var f: float = float(s["freq"])
				var harm: float = float(s["harm"])
				var ph: float = float(s["phase"]) + f * TAU * dt
				sfx_sig += (sin(ph) * 0.78 + sin(ph * harm) * 0.22) * env * float(s["amp"])
				s["phase"] = ph
			elif kind == "fw_whistle":
				var env := sin(t * PI) * (0.65 + 0.35 * (1.0 - t))
				var f: float = float(s["freq"]) + t * 1120.0 + sin(t * 18.0) * 28.0
				var ph: float = float(s["phase"]) + f * TAU * dt
				sfx_sig += (sin(ph) * 0.78 + n * 0.22) * env * float(s["amp"])
				s["phase"] = ph
			elif kind == "rain_plink":
				var env := exp(-t * 11.0) * sin(minf(t * 20.0, 1.0) * PI * 0.5)
				var f: float = float(s["freq"]) * (1.0 - t * 0.18)
				var ph: float = float(s["phase"]) + f * TAU * dt
				sfx_sig += sin(ph) * env * float(s["amp"])
				s["phase"] = ph
			elif kind == "thunder_crack":
				var env := exp(-t * 9.5) * sin(minf(t * 24.0, 1.0) * PI * 0.5)
				var hp_c: float = float(s["state2"]) + (n - float(s["state2"])) * 0.06
				var lp_c: float = float(s["state"]) + ((n - hp_c) - float(s["state"])) * 0.52
				sfx_sig += lp_c * env * float(s["amp"]) * 1.65
				s["state"] = lp_c
				s["state2"] = hp_c
			elif kind == "thunder_rumble":
				var attack := smoothstep(0.0, 0.08, t)
				var decay := pow(1.0 - t, 1.75)
				var s_off: float = float(s["seed"])
				var billow := 0.55 + 0.45 * sin(age * 4.6 + s_off) * cos(age * 2.1 - s_off * 0.5) + 0.22 * sin(age * 11.3 + s_off)
				var cut: float = float(s["lp"]) * (0.65 + 0.55 * (1.0 - t))
				var st1: float = float(s["state"]) + (n - float(s["state"])) * cut
				var st2: float = float(s["state2"]) + (st1 - float(s["state2"])) * (cut * 1.25)
				sfx_sig += st2 * attack * decay * maxf(billow, 0.2) * float(s["amp"]) * 3.8
				s["state"] = st1
				s["state2"] = st2
			else:
				var env := sin(t * PI) * (1.0 - t * 0.35)
				var st: float = s["state"]
				var cut: float = 0.08 + t * 0.28 if kind == "whoosh" else float(s["lp"])
				st += (n - st) * cut
				sfx_sig += st * env * float(s["amp"])
				s["state"] = st

			s["age"] = age
			j -= 1

		var mix_s := clampf(wind_sig + rain_sig + wave_sig + night_sig + sfx_sig, -0.88, 0.88)
		_playback.push_frame(Vector2(mix_s, mix_s))

	# Keep _time_acc bounded to preserve precision on long sessions
	if _time_acc > 10000.0:
		_time_acc -= 10000.0
	var _unused := delta
