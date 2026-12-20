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
var _wave_lp: float = 0.0
var _phase_cricket: float = 0.0
var _time_acc: float = 0.0

# Target environment levels smoothed each sample block
var _target_wind: float = 0.15
var _target_rain: float = 0.0
var _target_waves: float = 0.12
var _target_night: float = 0.0

var _cur_wind: float = 0.15
var _cur_rain: float = 0.0
var _cur_waves: float = 0.12
var _cur_night: float = 0.0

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


func update_environment(rain_amt: float, altitude_norm: float, shore_proximity: float, is_gliding: bool, night_factor: float) -> void:
	_target_wind = clampf(0.14 + altitude_norm * 0.42 + (0.48 if is_gliding else 0.0), 0.08, 0.95)
	_target_rain = clampf(rain_amt, 0.0, 1.0)
	_target_waves = clampf(shore_proximity * 0.45, 0.0, 0.45)
	_target_night = clampf(night_factor, 0.0, 1.0)


func play_footstep(surface: String) -> void:
	if master_volume <= 0.01:
		return
	var dur := 0.09 if surface == "snow" else (0.14 if surface == "water" else 0.07)
	var freq := 0.14 if surface == "snow" else (0.22 if surface == "water" else 0.09)
	var amp := 0.18 if surface == "snow" else (0.24 if surface == "water" else 0.12)
	_sfx_timers.append({"kind": "noise_burst", "age": 0.0, "dur": dur, "lp": freq, "amp": amp, "state": 0.0})


func play_sword_whoosh() -> void:
	if master_volume <= 0.01:
		return
	_sfx_timers.append({"kind": "whoosh", "age": 0.0, "dur": 0.22, "amp": 0.28, "state": 0.0})


func play_glider_open() -> void:
	if master_volume <= 0.01:
		return
	_sfx_timers.append({"kind": "whoosh", "age": 0.0, "dur": 0.34, "amp": 0.24, "state": 0.0})


func play_splash(strength: float) -> void:
	if master_volume <= 0.01:
		return
	var s := clampf(strength, 0.25, 1.8)
	_sfx_timers.append({"kind": "noise_burst", "age": 0.0, "dur": 0.26 + s * 0.16, "lp": 0.24, "amp": 0.22 * s, "state": 0.0})


func play_torch_ignite() -> void:
	if master_volume <= 0.01:
		return
	_sfx_timers.append({"kind": "whoosh", "age": 0.0, "dur": 0.28, "amp": 0.22, "state": 0.0})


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

		# 2. Cozy rainfall patter (bright filtered hiss + soft droplet pops)
		var r_white := _fast_noise()
		_rain_hp += (r_white - _rain_hp) * 0.08
		var r_mid := r_white - _rain_hp
		_rain_lp += (r_mid - _rain_lp) * 0.42
		var rain_sig := _rain_lp * _cur_rain * 0.28

		# 3. Gentle lake/ocean shoreline waves lapping softly
		var surf_env := pow(sin(_time_acc * 0.46) * 0.5 + 0.5, 2.2)
		_wave_lp += (white - _wave_lp) * (0.014 + surf_env * 0.045)
		var wave_sig := _wave_lp * _cur_waves * (0.35 + surf_env * 0.85) * 1.2

		# 4. Soft distant nighttime cricket trill
		var night_sig := 0.0
		if _cur_night > 0.08:
			var chirp_gate := pow(maxf(sin(_time_acc * 2.1), 0.0), 12.0) * pow(maxf(sin(_time_acc * 28.0), 0.0), 2.0)
			_phase_cricket += 3920.0 * TAU * dt
			if _phase_cricket > TAU:
				_phase_cricket -= TAU
			night_sig = sin(_phase_cricket) * chirp_gate * _cur_night * 0.018

		# 5. One-shot interactive SFX (footsteps, sword whoosh, glider snap, splashes)
		var sfx_sig := 0.0
		var j := _sfx_timers.size() - 1
		while j >= 0:
			var s: Dictionary = _sfx_timers[j]
			var age: float = float(s["age"]) + dt
			var dur: float = s["dur"]
			if age >= dur:
				_sfx_timers.remove_at(j)
				j -= 1
				continue
			var t := age / dur
			var env := sin(t * PI) * (1.0 - t * 0.35)
			var n := _fast_noise()
			var st: float = s["state"]
			var cut: float = 0.08 + t * 0.28 if s["kind"] == "whoosh" else float(s["lp"])
			st += (n - st) * cut
			sfx_sig += st * env * float(s["amp"])
			s["age"] = age
			s["state"] = st
			j -= 1

		var mix_s := clampf(wind_sig + rain_sig + wave_sig + night_sig + sfx_sig, -0.88, 0.88)
		_playback.push_frame(Vector2(mix_s, mix_s))

	# Keep _time_acc bounded to preserve precision on long sessions
	if _time_acc > 10000.0:
		_time_acc -= 10000.0
	var _unused := delta
