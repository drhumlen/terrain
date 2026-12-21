class_name MusicSystem
extends Node

@export_range(0.0, 1.0) var music_volume: float = 0.60
@export_range(0.0, 1.5) var rock_drive: float = 1.0

# Start-menu mixer sliders (cleanly shape timbre & groove WITHOUT piling competing melodies!)
@export_range(0.0, 1.5) var mix_cute: float = 1.0
@export_range(0.0, 1.5) var mix_rock: float = 0.75
@export_range(0.0, 1.5) var mix_gothic: float = 0.0
@export_range(0.0, 1.5) var mix_metal: float = 0.0
@export_range(0.0, 1.5) var mix_holiday: float = 1.0
@export_range(100.0, 165.0) var max_bpm: float = 122.0

var _player_stream: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _mix_rate: float = 22050.0
var _dt: float = 1.0 / 22050.0

var _rng_state: int = 1357924681
var _world_seed: int = 42
var _key_shift: int = 0
var _seed_bpm_bias: float = 0.0

# Smooth interactive blend states
var _arctic_mix: float = 0.0
var _flight_mix: float = 0.0
var _air_time: float = 0.0
var _was_flying: bool = false

# Smooth environment snapshot
var _env_night: float = 0.0
var _env_snow: float = 0.0
var _env_swim: float = 0.0
var _env_deliver: float = 0.0
var _env_gale: float = 0.0
var _target_env: Dictionary = {
	"night": 0.0, "rain": 0.0, "snow": 0.0, "storm": 0.0,
	"alt": 0.0, "shore": 0.0, "swim": 0.0, "gale": 0.0, "deliver": 0.0,
}

# EMA-smoothed speed -> comfortable tempo
var _ema_speed: float = 0.0
var _current_bpm: float = 98.0
var _beat_pos: float = 0.0
var _step_idx: int = -1
var _cur_song: int = 0
var _cur_bar: int = 0
var _bars_played: int = 0

# Single clean breathing stereo chord pad (always warm, never muddy!)
var _pad_freqs: Array[float] = [220.0, 277.18, 329.63]
var _pad_targets: Array[float] = [220.0, 277.18, 329.63]
var _pad_ph_l: Array[float] = [0.0, 0.0, 0.0]
var _pad_ph_r: Array[float] = [0.0, 0.0, 0.0]
var _pad_lp_l: float = 0.0
var _pad_lp_r: float = 0.0
var _pad_t: float = 0.0

var _voices: Array[Dictionary] = []
const MAX_VOICES: int = 16

# Clean stereo room echo
var _dly_l: PackedFloat32Array = PackedFloat32Array()
var _dly_r: PackedFloat32Array = PackedFloat32Array()
var _dly_len_l: int = 4189
var _dly_len_r: int = 5623
var _dly_idx_l: int = 0
var _dly_idx_r: int = 0
var _dly_lp_l: float = 0.0
var _dly_lp_r: float = 0.0

const SONG_NAMES: Array[String] = ["Morning Path", "Snowfall", "Night Sky"]
const KEY_NAMES: Array[String] = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]

# STRICT CLARITY PRINCIPLE:
# Each 8-bar song has ONE singable, spacious lead melody (64 eighth-note steps, -1 = rest),
# ONE warm chord progression, and ONE clean bass root. Zero competing melodies!
const BASE_SONGS: Array[Dictionary] = [
	# Song 0: Morning Path (bright, uplifting D Major — Mario/Zelda/Ghibli clarity)
	{
		"minor": false,
		"chords": [
			{"b": 50, "p": [57, 62, 66]}, # D
			{"b": 47, "p": [54, 59, 62]}, # Bm
			{"b": 43, "p": [50, 55, 59]}, # G
			{"b": 45, "p": [52, 57, 61]}, # A
			{"b": 50, "p": [57, 62, 66]}, # D
			{"b": 42, "p": [49, 54, 57]}, # F#m
			{"b": 43, "p": [50, 55, 59]}, # G
			{"b": 45, "p": [52, 57, 61]}, # A
		],
		"mel": [
			66, -1, 69, -1, 74, -1, 73, 69,
			71, -1, -1, 69, 66, -1, -1, -1,
			67, -1, 71, -1, 74, -1, 71, -1,
			69, -1, -1, -1, -1, -1, -1, -1,
			66, -1, 69, -1, 74, -1, 76, 78,
			73, -1, 69, -1, 66, -1, -1, -1,
			67, -1, 71, -1, 74, -1, 69, -1,
			73, -1, -1, 71, 69, -1, -1, -1,
		],
	},
	# Song 1: Snowfall (sweet winter carol feeling in G/D Major!)
	{
		"minor": false,
		"chords": [
			{"b": 43, "p": [50, 55, 59]}, # G
			{"b": 50, "p": [57, 62, 66]}, # D
			{"b": 40, "p": [52, 55, 59]}, # Em
			{"b": 45, "p": [52, 57, 61]}, # A
			{"b": 43, "p": [50, 55, 59]}, # G
			{"b": 47, "p": [54, 59, 62]}, # Bm
			{"b": 43, "p": [50, 55, 59]}, # G
			{"b": 45, "p": [52, 57, 61]}, # A
		],
		"mel": [
			71, -1, 74, -1, 79, -1, 78, -1,
			74, -1, -1, 73, 74, -1, -1, -1,
			71, -1, 76, -1, 74, -1, 71, -1,
			69, -1, -1, -1, -1, -1, -1, -1,
			71, -1, 74, -1, 79, -1, 76, -1,
			78, -1, 74, -1, 71, -1, -1, -1,
			74, -1, 79, -1, 78, -1, 74, -1,
			73, -1, -1, -1, -1, -1, -1, -1,
		],
	},
	# Song 2: Night Sky (gentle emotional B Minor — serene under stars & aurora)
	{
		"minor": true,
		"chords": [
			{"b": 47, "p": [54, 59, 62]}, # Bm
			{"b": 43, "p": [50, 55, 59]}, # G
			{"b": 50, "p": [57, 62, 66]}, # D
			{"b": 45, "p": [52, 57, 61]}, # A
			{"b": 47, "p": [54, 59, 62]}, # Bm
			{"b": 43, "p": [50, 55, 59]}, # G
			{"b": 40, "p": [52, 55, 59]}, # Em
			{"b": 42, "p": [49, 54, 57]}, # F#m
		],
		"mel": [
			71, -1, 74, -1, 78, -1, 74, -1,
			71, -1, -1, -1, 74, -1, -1, -1,
			74, -1, 73, -1, 69, -1, 66, -1,
			69, -1, -1, -1, -1, -1, -1, -1,
			71, -1, 74, -1, 78, -1, 76, -1,
			74, -1, -1, 71, 67, -1, -1, -1,
			71, -1, 67, -1, 64, -1, 67, -1,
			66, -1, -1, -1, -1, -1, -1, -1,
		],
	},
]

var _songs: Array[Dictionary] = []


func _ready() -> void:
	_dly_l.resize(_dly_len_l)
	_dly_r.resize(_dly_len_r)
	_dly_l.fill(0.0)
	_dly_r.fill(0.0)
	set_world_seed(_world_seed)
	_setup_audio()


func _setup_audio() -> void:
	if _player_stream != null:
		return
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = _mix_rate
	gen.buffer_length = 0.25

	_player_stream = AudioStreamPlayer.new()
	_player_stream.name = "ProceduralMusic"
	_player_stream.stream = gen
	_player_stream.volume_db = linear_to_db(maxf(music_volume, 0.0005))
	add_child(_player_stream)
	_player_stream.play()
	_playback = _player_stream.get_stream_playback() as AudioStreamGeneratorPlayback


func set_world_seed(seed_val: int) -> void:
	_world_seed = maxi(seed_val, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = _world_seed * 19349663 + 83492791

	var key_choices := [-2, -1, 0, 1, 2, 3]
	_key_shift = key_choices[rng.randi() % key_choices.size()]
	_seed_bpm_bias = rng.randf_range(-2.0, 3.0)
	_cur_song = rng.randi() % BASE_SONGS.size()
	_bars_played = 0

	_songs.clear()
	for base_s: Dictionary in BASE_SONGS:
		var t_chords: Array[Dictionary] = []
		for ch: Dictionary in (base_s["chords"] as Array):
			var tp: Array[int] = []
			for n: int in (ch["p"] as Array):
				tp.append(n + _key_shift)
			t_chords.append({"b": int(ch["b"]) + _key_shift, "p": tp})

		var t_mel: Array[int] = []
		for mn: int in (base_s["mel"] as Array):
			t_mel.append(-1 if mn < 0 else (mn + _key_shift))

		_songs.append({
			"minor": bool(base_s["minor"]),
			"chords": t_chords,
			"mel": t_mel,
		})

	_apply_chord(0)
	for i in range(3):
		_pad_freqs[i] = _pad_targets[i]


func set_volume(val: float) -> void:
	music_volume = clampf(val, 0.0, 1.0)
	if _player_stream != null:
		_player_stream.volume_db = linear_to_db(maxf(music_volume, 0.0005))
		_player_stream.stream_paused = music_volume <= 0.005


func set_rock_drive(val: float) -> void:
	rock_drive = clampf(val, 0.0, 1.5)


func apply_music_config(cfg: Dictionary) -> void:
	if cfg.has("mix_cute"):
		mix_cute = clampf(float(cfg["mix_cute"]), 0.0, 1.5)
	if cfg.has("mix_rock"):
		mix_rock = clampf(float(cfg["mix_rock"]), 0.0, 1.5)
	if cfg.has("mix_gothic"):
		mix_gothic = clampf(float(cfg["mix_gothic"]), 0.0, 1.5)
	if cfg.has("mix_metal"):
		mix_metal = clampf(float(cfg["mix_metal"]), 0.0, 1.5)
	if cfg.has("mix_holiday"):
		mix_holiday = clampf(float(cfg["mix_holiday"]), 0.0, 1.5)
	if cfg.has("max_bpm"):
		max_bpm = clampf(float(cfg["max_bpm"]), 100.0, 165.0)


func get_music_config() -> Dictionary:
	return {
		"mix_cute": mix_cute,
		"mix_rock": mix_rock,
		"mix_gothic": mix_gothic,
		"mix_metal": mix_metal,
		"mix_holiday": mix_holiday,
		"max_bpm": max_bpm,
	}


func update_environment_fx(night_f: float, rain_f: float, snow_f: float, storm_f: float, alt_f: float, shore_f: float, gale_f: float, deliver_f: float) -> void:
	_target_env["night"] = clampf(night_f, 0.0, 1.0)
	_target_env["rain"] = clampf(rain_f, 0.0, 1.0)
	_target_env["snow"] = clampf(snow_f, 0.0, 1.0)
	_target_env["storm"] = clampf(storm_f, 0.0, 1.0)
	_target_env["alt"] = clampf(alt_f, 0.0, 1.0)
	_target_env["shore"] = clampf(shore_f, 0.0, 1.0)
	_target_env["gale"] = clampf(gale_f, 0.0, 1.0)
	_target_env["deliver"] = clampf(deliver_f, 0.0, 1.0)


func update_state(north_progress: float, speed_ms: float, is_airborne_glide: bool, is_grounded: bool, is_swimming: bool, delta: float, _is_action_boost: bool = false) -> void:
	_target_env["swim"] = 1.0 if is_swimming else 0.0
	var ea := 1.0 - exp(-delta / 1.5)
	_env_night += (float(_target_env["night"]) - _env_night) * ea
	_env_snow += (float(_target_env["snow"]) - _env_snow) * ea
	_env_swim += (float(_target_env["swim"]) - _env_swim) * ea
	_env_deliver += (float(_target_env["deliver"]) - _env_deliver) * ea
	_env_gale += (float(_target_env["gale"]) - _env_gale) * ea

	var target_arc := clampf(smoothstep(0.12, 0.85, north_progress) + _env_snow * 0.25, 0.0, 1.0)
	_arctic_mix += (target_arc - _arctic_mix) * (1.0 - exp(-delta / 2.2))

	if not is_grounded and not is_swimming:
		_air_time += delta
	else:
		_air_time = 0.0
	var want_fly := is_airborne_glide or _air_time > 0.35
	if want_fly and not _was_flying and music_volume > 0.01 and mix_cute > 0.2:
		_spawn_soft_gliss()
	_was_flying = want_fly
	var f_tau := 0.9 if want_fly else 1.4
	_flight_mix += ((1.0 if want_fly else 0.0) - _flight_mix) * (1.0 - exp(-delta / f_tau))

	# Clean EMA tempo locked strictly to a pleasant range [92..max_bpm]
	_ema_speed += (clampf(speed_ms, 0.0, 32.0) - _ema_speed) * (1.0 - exp(-delta / 2.2))
	var span := maxf(max_bpm - 94.0, 4.0)
	var target_bpm := 94.0 + _seed_bpm_bias + clampf(_ema_speed / 26.0, 0.0, 1.0) * span
	target_bpm += _flight_mix * 3.0 - _env_night * 2.5 - _env_swim * 2.5
	target_bpm = clampf(target_bpm, 92.0, max_bpm)
	_current_bpm += (target_bpm - _current_bpm) * (1.0 - exp(-delta / 1.4))


func get_status_label() -> String:
	if _songs.is_empty():
		return "♪ Morning Path • 98 BPM"
	var is_min := bool(_songs[_cur_song]["minor"])
	var key_lbl := KEY_NAMES[posmod(11 + _key_shift, 12)] + "m" if is_min else KEY_NAMES[posmod(2 + _key_shift, 12)]
	return "♪ %s (%s) • %d BPM" % [SONG_NAMES[_cur_song], key_lbl, int(round(_current_bpm))]


func _midi_to_hz(midi: int) -> float:
	return 440.0 * pow(2.0, (float(midi) - 69.0) / 12.0)


func _fast_noise() -> float:
	var x := _rng_state
	x ^= (x << 13) & 0xFFFFFFFF
	x ^= (x >> 17) & 0xFFFFFFFF
	x ^= (x << 5) & 0xFFFFFFFF
	_rng_state = x
	return float(x & 0xFFFF) / 32768.0 - 1.0


func _soft_warm(x: float, drive: float) -> float:
	var d := x * drive
	return d / (1.0 + absf(d) * 0.72)


func _apply_chord(bar_idx: int) -> void:
	if _songs.is_empty():
		return
	var chords: Array = _songs[_cur_song]["chords"]
	var p: Array = chords[bar_idx % chords.size()]["p"]
	for i in range(3):
		_pad_targets[i] = _midi_to_hz(int(p[i]))


func _add_voice(v: Dictionary) -> void:
	if _voices.size() >= MAX_VOICES:
		var drop := 0
		var oldest := -1.0
		for i in range(_voices.size()):
			var af := float(_voices[i]["age"]) / maxf(float(_voices[i]["dur"]), 0.01)
			if af > oldest:
				oldest = af
				drop = i
		_voices.remove_at(drop)
	_voices.append(v)


func _spawn_note(kind: String, midi: int, dur: float, amp: float, pan: float = 0.0, delay: float = 0.0) -> void:
	if amp <= 0.005 or midi < 0:
		return
	var pl := clampf(sqrt(0.5 * (1.0 - pan)), 0.0, 1.0)
	var pr := clampf(sqrt(0.5 * (1.0 + pan)), 0.0, 1.0)
	_add_voice({"kind": kind, "freq": _midi_to_hz(midi), "age": -delay, "dur": dur, "amp": amp, "pl": pl, "pr": pr, "ph": 0.0, "ph2": 0.0, "st": 0.0})


func _spawn_perc(kind: String, amp: float, pan: float = 0.0) -> void:
	if amp <= 0.005:
		return
	var pl := clampf(sqrt(0.5 * (1.0 - pan)), 0.0, 1.0)
	var pr := clampf(sqrt(0.5 * (1.0 + pan)), 0.0, 1.0)
	var dur := 0.14 if kind == "sleigh" else (0.18 if kind == "kick" else (0.15 if kind == "snare" else 0.055))
	_add_voice({"kind": kind, "freq": 3680.0, "age": 0.0, "dur": dur, "amp": amp, "pl": pl, "pr": pr, "ph": 0.0, "ph2": 0.0, "st": 0.0})


func _spawn_soft_gliss() -> void:
	if _songs.is_empty():
		return
	var chords: Array = _songs[_cur_song]["chords"]
	var p: Array = chords[_cur_bar % chords.size()]["p"]
	for i in range(3):
		_spawn_note("celesta" if _arctic_mix > 0.5 else "piano", int(p[i]) + 12, 1.4, 0.052, lerpf(-0.4, 0.4, float(i) / 2.0), float(i) * 0.085)


func _trigger_step(step: int) -> void:
	if _songs.is_empty():
		return
	var s8 := step % 64
	var bar := int(s8 / 8)
	var sub := s8 % 8
	_cur_bar = bar

	# Clean song switch every 16 bars matching world mood
	if s8 == 0:
		_bars_played += 8
		if _bars_played >= 16:
			_bars_played = 0
			if _env_night > 0.62 or mix_gothic > 0.65:
				_cur_song = 2 # Night Sky
			elif _arctic_mix > 0.52 or _env_deliver > 0.4:
				_cur_song = 1 # Snowfall
			else:
				_cur_song = (_cur_song + 1) % _songs.size()

	var song: Dictionary = _songs[_cur_song]
	var chords: Array = song["chords"]
	var ch: Dictionary = chords[bar]
	var p_notes: Array = ch["p"]
	var b_root := int(ch["b"])
	var beat_dur := 60.0 / maxf(_current_bpm, 40.0)

	var grove := clampf(rock_drive * maxf(mix_rock, mix_metal), 0.0, 1.5)
	var use_heavy := mix_metal > 0.42
	var use_goth := mix_gothic > 0.35

	# ROLE 1: SINGLE CLEAN BASS ANCHOR (beats 1 & 3, or gentle 8ths if Metal/Rock slider is high)
	if sub == 0:
		_apply_chord(bar)
		_spawn_note("bass", b_root - 12 if use_heavy else b_root, beat_dur * 2.4, 0.16, 0.0)
	elif sub == 4:
		_spawn_note("bass", (b_root - 12 if use_heavy else b_root) + 7, beat_dur * 1.9, 0.11, 0.0)
	elif grove > 0.85 and (sub == 2 or sub == 6):
		_spawn_note("bass", (b_root - 12 if use_heavy else b_root), beat_dur * 0.6, 0.09 * minf(grove, 1.2), 0.0)

	# ROLE 2: SINGLE CLEAN MELODY VOICE (NEVER stacks 3 conflicting melodies!)
	var mn := int((song["mel"] as Array)[s8])
	if mn >= 0:
		var lead_kind := "piano"
		var lead_amp := 0.175
		if _flight_mix > 0.45:
			lead_kind = "flute"
			lead_amp = 0.165
		elif _arctic_mix > 0.55 and mix_holiday > 0.25:
			lead_kind = "celesta"
			lead_amp = 0.145
		if use_goth and mix_gothic > mix_cute:
			lead_kind = "harpsi"
			lead_amp = 0.135
		_spawn_note(lead_kind, mn + (12 if lead_kind == "celesta" else 0), beat_dur * 2.15, lead_amp * clampf(maxf(mix_cute, maxf(mix_gothic, 0.45)), 0.35, 1.25), 0.0)
		# Optional doubled rock/metal guitar playing the EXACT SAME melody note (zero clash!)
		if use_heavy or mix_rock > 0.85:
			var g_amp := 0.095 * clampf(maxf(mix_metal, (mix_rock - 0.5) * 0.8), 0.0, 1.15)
			_spawn_note("guitar" if use_heavy else "soft_gtr", mn, beat_dur * 1.75, g_amp, 0.14)

	# ROLE 3: ONE CLEAN ACCOMPANIMENT PULSE (chosen by active sliders — never cluttered!)
	if grove > 0.22 and _env_swim < 0.5:
		var dl := smoothstep(0.22, 0.95, grove)
		if sub == 0 or sub == 4 or (use_heavy and sub == 6):
			_spawn_perc("kick", 0.22 * dl, 0.0)
		if sub == 2 or sub == 6:
			_spawn_perc("snare", 0.13 * dl, 0.04)
		if sub % 2 == 0 or grove > 0.8:
			_spawn_perc("hat", 0.048 * dl * (1.0 if sub % 2 == 0 else 0.55), 0.20)
		# Clean single power-chord hit ONLY on bar downbeat so the mix stays wide open!
		if sub == 0:
			_spawn_note("guitar" if use_heavy else "soft_gtr", b_root, beat_dur * 2.4, 0.078 * dl, -0.45)
	elif use_goth:
		# Clean simple baroque harpsichord chord pulse (beats 1, 2, 3, 4)
		if sub % 2 == 0:
			_spawn_note("harpsi", int(p_notes[(sub / 2) % 3]), beat_dur * 0.9, 0.075 * minf(mix_gothic, 1.2), -0.25 if sub % 4 == 0 else 0.25)

	# ROLE 4: Gentle festive sleigh bells (ONLY in the snow/Arctic when Holiday slider is on!)
	var sleigh := maxf(_arctic_mix, _env_snow * 0.7) * mix_holiday
	if sleigh > 0.18 and (sub == 0 or sub == 2 or sub == 4 or sub == 6):
		_spawn_perc("sleigh", 0.044 * minf(sleigh, 1.2) * (1.0 if (sub == 2 or sub == 6) else 0.65), 0.30 if (sub == 2 or sub == 6) else -0.30)


func _process(delta: float) -> void:
	if _playback == null or music_volume <= 0.005:
		return
	var frames := _playback.get_frames_available()
	if frames <= 0:
		return

	var dt := _dt
	var bps := _current_bpm / 60.0
	var pad_cut := lerpf(0.036, 0.072, clampf(_flight_mix * 0.6 + mix_gothic * 0.35, 0.0, 1.0))
	var pad_gain := 0.048 + mix_gothic * 0.018 + _env_night * 0.010
	var rev_fb := lerpf(0.28, 0.44, clampf(_env_night * 0.55 + _flight_mix * 0.40, 0.0, 1.0))
	var rev_wet := lerpf(0.22, 0.38, clampf(_env_night * 0.50 + _flight_mix * 0.38, 0.0, 1.0))

	for _i in range(frames):
		_beat_pos += bps * dt
		var cs := int(floor(_beat_pos * 2.0))
		if cs != _step_idx:
			_step_idx = cs
			_trigger_step(_step_idx)

		# Clean warm stereo pad chord
		_pad_t += dt
		var breath := 0.85 + 0.15 * sin(_pad_t * 0.35)
		var pl_sum := 0.0
		var pr_sum := 0.0
		for p in range(3):
			_pad_freqs[p] += (_pad_targets[p] - _pad_freqs[p]) * 0.0005
			var f: float = _pad_freqs[p]
			var a: float = _pad_ph_l[p] + f * 0.9985 * TAU * dt
			var b: float = _pad_ph_r[p] + f * 1.0015 * TAU * dt
			if a > TAU: a -= TAU
			if b > TAU: b -= TAU
			_pad_ph_l[p] = a
			_pad_ph_r[p] = b
			pl_sum += sin(a) + (sin(a * 2.0) * 0.18 if mix_gothic > 0.25 else 0.0)
			pr_sum += sin(b) + (sin(b * 2.0) * 0.18 if mix_gothic > 0.25 else 0.0)
		_pad_lp_l += (pl_sum - _pad_lp_l) * pad_cut
		_pad_lp_r += (pr_sum - _pad_lp_r) * pad_cut
		var dry_l := _pad_lp_l * pad_gain * breath
		var dry_r := _pad_lp_r * pad_gain * breath
		var rev_l := dry_l
		var rev_r := dry_r

		var j := _voices.size() - 1
		while j >= 0:
			var v: Dictionary = _voices[j]
			var age: float = float(v["age"]) + dt
			if age < 0.0:
				v["age"] = age
				j -= 1
				continue
			var dur: float = float(v["dur"])
			if age >= dur:
				_voices.remove_at(j)
				j -= 1
				continue
			var t := age / dur
			var kind: String = v["kind"]
			var f: float = float(v["freq"])
			var amp: float = float(v["amp"])
			var ph: float = float(v["ph"])
			var sig := 0.0
			var sr := 0.72

			if kind == "piano":
				ph += f * TAU * dt
				sig = (sin(ph) * 0.82 + sin(ph * 2.0) * 0.14 * exp(-t * 5.0) + sin(ph * 3.0) * 0.04 * exp(-t * 8.0)) * minf(age / 0.016, 1.0) * exp(-t * 2.9) * amp
			elif kind == "celesta":
				ph += f * TAU * dt
				sig = (sin(ph) * 0.74 + sin(ph * 2.0) * 0.16 * exp(-t * 4.5) + sin(ph * 3.0) * 0.10 * exp(-t * 7.5)) * minf(age / 0.006, 1.0) * exp(-t * 3.2) * amp
			elif kind == "flute":
				var vib := 1.0 + sin(age * 5.0 * TAU) * 0.0038 * smoothstep(0.12, 0.4, t)
				ph += f * vib * TAU * dt
				sig = (sin(ph) * 0.88 + sin(ph * 2.0) * 0.10) * sin(minf(t * 4.2, 1.0) * PI * 0.5) * exp(-t * 1.4) * (1.0 - smoothstep(0.80, 1.0, t)) * amp
			elif kind == "harpsi":
				ph += f * TAU * dt
				var hraw := sin(ph) * 0.54 + sin(ph * 2.0) * 0.34 + sin(ph * 3.0) * 0.22
				var st: float = float(v["st"]) + (hraw - float(v["st"])) * 0.42
				v["st"] = st
				sig = st * minf(age / 0.004, 1.0) * exp(-t * 4.6) * amp
			elif kind == "bass":
				ph += f * TAU * dt
				sig = (sin(ph) * 0.90 + sin(ph * 2.0) * 0.10 * exp(-t * 4.0)) * minf(age / 0.018, 1.0) * exp(-t * 2.4) * amp
				sr = 0.12
			elif kind == "soft_gtr" or kind == "guitar":
				var ph2: float = float(v["ph2"])
				ph += f * TAU * dt
				ph2 += f * 1.498 * TAU * dt
				v["ph2"] = ph2
				var raw := (sin(ph) + 0.45 * sin(ph * 2.0)) * 0.60 + sin(ph2) * 0.40
				var dr := _soft_warm(raw, 3.6 if kind == "guitar" else 1.85)
				var st: float = float(v["st"]) + (dr - float(v["st"])) * 0.24
				v["st"] = st
				sig = st * minf(age / 0.008, 1.0) * exp(-t * 2.6) * amp
				sr = 0.45
			elif kind == "kick":
				ph += (48.0 + 96.0 * exp(-age * 36.0)) * TAU * dt
				sig = _soft_warm(sin(ph) * exp(-age * 16.0), 1.25) * amp
				sr = 0.06
			elif kind == "snare":
				ph += (180.0 - 45.0 * minf(age * 16.0, 1.0)) * TAU * dt
				var n := _fast_noise()
				var hp: float = float(v["st"]) + (n - float(v["st"])) * 0.18
				v["st"] = hp
				sig = _soft_warm(sin(ph) * exp(-age * 24.0) * 0.48 + (n - hp) * exp(-age * 20.0) * 0.72, 1.15) * amp
				sr = 0.30
			elif kind == "hat":
				var n := _fast_noise()
				var hp: float = float(v["st"]) + (n - float(v["st"])) * 0.42
				v["st"] = hp
				sig = (n - hp) * exp(-age * 46.0) * amp
				sr = 0.15
			elif kind == "sleigh":
				ph += f * TAU * dt
				var n := _fast_noise()
				var hp: float = float(v["st"]) + (n - float(v["st"])) * 0.35
				v["st"] = hp
				sig = ((sin(ph) * 0.42 + sin(ph * 1.27) * 0.32 + (n - hp) * 0.28) * minf(age / 0.008, 1.0) * exp(-t * 6.0)) * amp
				sr = 0.40

			v["ph"] = ph
			v["age"] = age
			var pl: float = float(v["pl"])
			var pr: float = float(v["pr"])
			dry_l += sig * pl
			dry_r += sig * pr
			rev_l += sig * pl * sr
			rev_r += sig * pr * sr
			j -= 1

		var tl := _dly_l[_dly_idx_l]
		var tr := _dly_r[_dly_idx_r]
		_dly_lp_l += (tl - _dly_lp_l) * 0.28
		_dly_lp_r += (tr - _dly_lp_r) * 0.28
		_dly_l[_dly_idx_l] = clampf(rev_l + _dly_lp_r * rev_fb, -1.0, 1.0)
		_dly_r[_dly_idx_r] = clampf(rev_r + _dly_lp_l * rev_fb, -1.0, 1.0)
		_dly_idx_l = (_dly_idx_l + 1) % _dly_len_l
		_dly_idx_r = (_dly_idx_r + 1) % _dly_len_r

		var ol := dry_l + _dly_lp_l * rev_wet
		var or_ := dry_r + _dly_lp_r * rev_wet
		ol = clampf(ol * 1.12 / (1.0 + absf(ol) * 0.45), -0.84, 0.84)
		or_ = clampf(or_ * 1.12 / (1.0 + absf(or_) * 0.45), -0.84, 0.84)
		_playback.push_frame(Vector2(ol, or_))

	if _pad_t > 10000.0:
		_pad_t -= 10000.0
	if _beat_pos > 16384.0:
		_beat_pos -= 16384.0
