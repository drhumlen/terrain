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


func play_footstep(surface: String, intensity: float = 1.0) -> void:
	if master_volume <= 0.01:
		return
	var v := clampf(intensity, 0.4, 1.8) * (0.86 + absf(_fast_noise()) * 0.28)
	var pitch_j := 0.88 + absf(_fast_noise()) * 0.24

	match surface:
		"snow":
			# Authentic powdery snow crunch + subtle cold compression squeak
			_sfx_timers.append({"kind": "snow_crunch", "age": 0.0, "dur": 0.145 * pitch_j, "lp": 0.34, "amp": 0.24 * v, "state": 0.0, "state2": 0.0, "phase": 0.0})
			_sfx_timers.append({"kind": "noise_burst", "age": -0.025, "dur": 0.085, "lp": 0.62, "amp": 0.09 * v, "state": 0.0})
		"rock":
			# Crisp hard boot-on-stone clack + tiny trailing gravel pebble clicks
			_sfx_timers.append({"kind": "stone_tap", "age": 0.0, "dur": 0.055, "lp": 0.42 * pitch_j, "amp": 0.30 * v, "state": 0.0, "phase": 0.0})
			_sfx_timers.append({"kind": "noise_burst", "age": -0.02, "dur": 0.045, "lp": 0.52, "amp": 0.11 * v, "state": 0.0})
			if absf(_fast_noise()) > 0.35:
				_sfx_timers.append({"kind": "noise_burst", "age": -0.065, "dur": 0.032, "lp": 0.60, "amp": 0.08 * v, "state": 0.0})
		"volcanic":
			# Brittle cinder ash scrunch + deeper hollow basalt tap
			_sfx_timers.append({"kind": "stone_tap", "age": 0.0, "dur": 0.068, "lp": 0.26 * pitch_j, "amp": 0.28 * v, "state": 0.0, "phase": 0.0})
			_sfx_timers.append({"kind": "noise_burst", "age": -0.01, "dur": 0.11, "lp": 0.48, "amp": 0.18 * v, "state": 0.0})
		"sand":
			# Soft sifting shoreline sand hush
			_sfx_timers.append({"kind": "band_brush", "age": 0.0, "dur": 0.165, "lp": 0.24 * pitch_j, "hp": 0.06, "amp": 0.19 * v, "state": 0.0, "state2": 0.0})
		"water":
			# Splashy slosh + light bubbly droplet plink
			_sfx_timers.append({"kind": "band_brush", "age": 0.0, "dur": 0.22, "lp": 0.44 * pitch_j, "hp": 0.09, "amp": 0.27 * v, "state": 0.0, "state2": 0.0})
			_sfx_timers.append({"kind": "bubble", "age": -0.03, "dur": 0.09, "amp": 0.10 * v, "phase": 0.0, "freq": 420.0 * pitch_j})
		_:
			# Grass: soft dull earth thump + airy feathery grass blade rustle
			_sfx_timers.append({"kind": "noise_burst", "age": 0.0, "dur": 0.065, "lp": 0.09 * pitch_j, "amp": 0.18 * v, "state": 0.0})
			_sfx_timers.append({"kind": "band_brush", "age": -0.012, "dur": 0.11, "lp": 0.46, "hp": 0.14, "amp": 0.11 * v, "state": 0.0, "state2": 0.0})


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
