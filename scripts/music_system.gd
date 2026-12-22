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
var _mix_rate: float = 32000.0
var _dt: float = 1.0 / 32000.0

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
var _locked_song: int = -1 # -1 = Auto dynamic switching; 0..7 = pinned genre/song
var _cur_bar: int = 0
var _bars_played: int = 0
var _loop_pass: int = 0

# Single clean breathing stereo chord pad (always warm, never muddy!)
var _pad_freqs: Array[float] = [220.0, 277.18, 329.63]
var _pad_targets: Array[float] = [220.0, 277.18, 329.63]
var _pad_ph_l: Array[float] = [0.0, 0.0, 0.0]
var _pad_ph_r: Array[float] = [0.0, 0.0, 0.0]
var _pad_lp_l: float = 0.0
var _pad_lp_r: float = 0.0
var _pad_t: float = 0.0

var _voices: Array[Dictionary] = []
const MAX_VOICES: int = 28

# Lush diffused stereo concert-hall reverb (4 damped prime combs + early stereo cross-feed)
var _dly_l: PackedFloat32Array = PackedFloat32Array()
var _dly_r: PackedFloat32Array = PackedFloat32Array()
var _dly_len_l: int = 3889
var _dly_len_r: int = 5107
var _dly_idx_l: int = 0
var _dly_idx_r: int = 0
var _dly_lp_l: float = 0.0
var _dly_lp_r: float = 0.0

var _c_l1: PackedFloat32Array = PackedFloat32Array()
var _c_l2: PackedFloat32Array = PackedFloat32Array()
var _c_r1: PackedFloat32Array = PackedFloat32Array()
var _c_r2: PackedFloat32Array = PackedFloat32Array()
var _c_i_l1: int = 0
var _c_i_l2: int = 0
var _c_i_r1: int = 0
var _c_i_r2: int = 0
var _c_lp_l1: float = 0.0
var _c_lp_l2: float = 0.0
var _c_lp_r1: float = 0.0
var _c_lp_r2: float = 0.0
const C_LEN_L1: int = 1187
const C_LEN_L2: int = 1721
const C_LEN_R1: int = 1277
const C_LEN_R2: int = 1847

const SONG_NAMES: Array[String] = [
	"Morning Path",
	"Snowfall",
	"Night Sky",
	"Pixel Peak",
	"Campfire Drift",
	"Highland Breeze",
	"Candlelit Keep",
	"Aurora Drive",
]
const SONG_STYLES: Array[String] = [
	"Folk",
	"Carol",
	"Ambient",
	"Chiptune",
	"Lo-Fi",
	"Celtic",
	"Gothic",
	"Synthwave",
]
const KEY_NAMES: Array[String] = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]

# STRICT CLARITY PRINCIPLE:
# Each 8-bar song has ONE singable, spacious lead melody (64 eighth-note steps, -1 = rest),
# ONE warm chord progression, and ONE clean bass root. Zero competing melodies!
const BASE_SONGS: Array[Dictionary] = [
	# Song 0: Morning Path — Cozy Folk (D Major)
	{
		"style": "folk",
		"key_base": 2,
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
	# Song 1: Snowfall — Winter Carol (G Major)
	{
		"style": "carol",
		"key_base": 7,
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
	# Song 2: Night Sky — Starry Ambient (B Minor)
	{
		"style": "ambient",
		"key_base": 11,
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
	# Song 3: Pixel Peak — Bouncy Retro Chiptune (C Major)
	{
		"style": "chiptune",
		"key_base": 0,
		"minor": false,
		"chords": [
			{"b": 48, "p": [60, 64, 67]}, # C
			{"b": 45, "p": [57, 60, 64]}, # Am
			{"b": 41, "p": [53, 57, 60]}, # F
			{"b": 43, "p": [55, 59, 62]}, # G
			{"b": 48, "p": [60, 64, 67]}, # C
			{"b": 40, "p": [52, 55, 59]}, # Em
			{"b": 41, "p": [53, 57, 60]}, # F
			{"b": 43, "p": [55, 59, 62]}, # G
		],
		"mel": [
			72, 76, 79, -1, 84, -1, 79, 76,
			81, -1, 79, 76, 72, -1, -1, -1,
			77, 76, 74, -1, 72, 74, 77, -1,
			79, -1, 74, -1, 71, -1, -1, -1,
			72, 76, 79, -1, 84, 83, 81, 79,
			76, -1, 79, -1, 83, -1, -1, -1,
			81, -1, 77, 76, 74, -1, 77, -1,
			79, -1, 74, -1, 72, -1, -1, -1,
		],
	},
	# Song 4: Campfire Drift — Warm Mellow Lo-Fi (F Major 7th)
	{
		"style": "lofi",
		"key_base": 5,
		"minor": false,
		"chords": [
			{"b": 41, "p": [57, 60, 64]}, # Fmaj7
			{"b": 38, "p": [53, 57, 60]}, # Dm7
			{"b": 46, "p": [58, 62, 65]}, # Bbmaj7
			{"b": 48, "p": [58, 60, 64]}, # C7
			{"b": 41, "p": [57, 60, 64]}, # Fmaj7
			{"b": 45, "p": [55, 60, 64]}, # Am7
			{"b": 43, "p": [55, 58, 62]}, # Gm7
			{"b": 48, "p": [55, 58, 64]}, # C9-ish
		],
		"mel": [
			69, -1, -1, 72, 76, -1, -1, -1,
			74, -1, 72, -1, 69, -1, -1, -1,
			70, -1, -1, 74, 72, -1, 69, -1,
			67, -1, -1, -1, -1, -1, -1, -1,
			69, -1, 72, -1, 76, -1, 77, -1,
			76, -1, 72, -1, 67, -1, -1, -1,
			70, -1, 69, -1, 65, -1, 69, -1,
			67, -1, -1, 69, 64, -1, -1, -1,
		],
	},
	# Song 5: Highland Breeze — Lively Celtic Whistle (G Major)
	{
		"style": "celtic",
		"key_base": 7,
		"minor": false,
		"chords": [
			{"b": 43, "p": [50, 55, 59]}, # G
			{"b": 50, "p": [57, 62, 66]}, # D
			{"b": 40, "p": [52, 55, 59]}, # Em
			{"b": 48, "p": [55, 60, 64]}, # C
			{"b": 43, "p": [50, 55, 59]}, # G
			{"b": 50, "p": [57, 62, 66]}, # D
			{"b": 48, "p": [55, 60, 64]}, # C
			{"b": 50, "p": [57, 62, 66]}, # D
		],
		"mel": [
			74, 71, 74, 79, 78, 76, 74, 71,
			74, 76, 78, 74, 69, -1, 71, 74,
			76, 74, 71, 67, 71, 74, 76, 79,
			76, -1, 74, 72, 71, -1, -1, -1,
			74, 71, 74, 79, 81, 79, 78, 74,
			78, 76, 74, 69, 71, 74, 78, -1,
			76, 72, 76, 79, 78, 74, 71, 67,
			69, -1, 71, 74, 74, -1, -1, -1,
		],
	},
	# Song 6: Candlelit Keep — Gothic Baroque Harpsichord (D Harmonic Minor)
	{
		"style": "gothic",
		"key_base": 2,
		"minor": true,
		"chords": [
			{"b": 38, "p": [50, 53, 57]}, # Dm
			{"b": 46, "p": [53, 58, 62]}, # Bb
			{"b": 43, "p": [50, 55, 58]}, # Gm
			{"b": 45, "p": [52, 57, 61]}, # A (harmonic leading C#!)
			{"b": 38, "p": [50, 53, 57]}, # Dm
			{"b": 48, "p": [55, 60, 64]}, # C
			{"b": 46, "p": [53, 58, 62]}, # Bb
			{"b": 45, "p": [52, 57, 61]}, # A
		],
		"mel": [
			74, -1, 69, 70, 74, -1, 77, -1,
			76, 74, 70, -1, 65, -1, -1, -1,
			67, 70, 74, 79, 77, -1, 74, -1,
			73, -1, 69, -1, 64, -1, -1, -1,
			74, 77, 81, -1, 79, 77, 74, -1,
			72, 76, 79, -1, 76, -1, 72, -1,
			70, 74, 77, -1, 74, -1, 70, -1,
			73, -1, 76, 73, 69, -1, -1, -1,
		],
	},
	# Song 7: Aurora Drive — Dreamy 80s Synthwave (A Minor)
	{
		"style": "synthwave",
		"key_base": 9,
		"minor": true,
		"chords": [
			{"b": 45, "p": [57, 60, 64]}, # Am
			{"b": 41, "p": [53, 57, 60]}, # F
			{"b": 48, "p": [55, 60, 64]}, # C
			{"b": 43, "p": [55, 59, 62]}, # G
			{"b": 45, "p": [57, 60, 64]}, # Am
			{"b": 41, "p": [53, 57, 60]}, # F
			{"b": 38, "p": [50, 53, 57]}, # Dm
			{"b": 40, "p": [52, 56, 59]}, # E
		],
		"mel": [
			81, -1, -1, 79, 76, -1, -1, -1,
			77, -1, 76, -1, 72, -1, -1, -1,
			76, -1, -1, 79, 81, -1, 79, -1,
			74, -1, -1, -1, -1, -1, -1, -1,
			81, -1, 83, -1, 84, -1, 81, -1,
			77, -1, 81, -1, 79, -1, 77, -1,
			74, -1, 77, -1, 81, -1, 77, -1,
			76, -1, -1, 74, 71, -1, -1, -1,
		],
	},
]

var _songs: Array[Dictionary] = []


func _ready() -> void:
	_dly_l.resize(_dly_len_l); _dly_l.fill(0.0)
	_dly_r.resize(_dly_len_r); _dly_r.fill(0.0)
	_c_l1.resize(C_LEN_L1); _c_l1.fill(0.0)
	_c_l2.resize(C_LEN_L2); _c_l2.fill(0.0)
	_c_r1.resize(C_LEN_R1); _c_r1.fill(0.0)
	_c_r2.resize(C_LEN_R2); _c_r2.fill(0.0)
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
			"style": str(base_s["style"]),
			"key_base": int(base_s["key_base"]),
			"minor": bool(base_s["minor"]),
			"chords": t_chords,
			"mel": t_mel,
		})

	if _locked_song >= 0 and _locked_song < _songs.size():
		_cur_song = _locked_song
	_apply_chord(0)
	for i in range(3):
		_pad_freqs[i] = _pad_targets[i]


func set_song_style(idx: int) -> void:
	# -1 = Auto dynamic switching; 0..7 = immediately play that specific genre/song
	_locked_song = clampi(idx, -1, BASE_SONGS.size() - 1)
	if _locked_song >= 0 and not _songs.is_empty():
		_cur_song = _locked_song
		_bars_played = 0
		_step_idx = -1
		_apply_chord(0)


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
		return "♪ Morning Path [Folk] • 98 BPM"
	var s: Dictionary = _songs[_cur_song]
	var is_min := bool(s["minor"])
	var kb := int(s["key_base"])
	var key_lbl := KEY_NAMES[posmod(kb + _key_shift, 12)] + ("m" if is_min else "")
	return "♪ %s [%s] (%s) • %d BPM" % [SONG_NAMES[_cur_song], SONG_STYLES[_cur_song], key_lbl, int(round(_current_bpm))]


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


func _spawn_note(kind: String, midi: int, dur: float, amp: float, pan: float = 0.0, delay: float = 0.0, vel: float = 0.82) -> void:
	if amp <= 0.005 or midi < 0:
		return
	var pl := clampf(sqrt(0.5 * (1.0 - pan)), 0.0, 1.0)
	var pr := clampf(sqrt(0.5 * (1.0 + pan)), 0.0, 1.0)
	_add_voice({
		"kind": kind,
		"freq": _midi_to_hz(midi),
		"age": -maxf(delay, 0.0),
		"dur": dur,
		"amp": amp,
		"vel": clampf(vel, 0.25, 1.25),
		"pl": pl,
		"pr": pr,
		"ph": 0.0,
		"ph2": 0.0,
		"st": 0.0,
		"st2": 0.0,
	})


func _spawn_perc(kind: String, amp: float, pan: float = 0.0, delay: float = 0.0, pitch_jit: float = 1.0) -> void:
	if amp <= 0.005:
		return
	var pl := clampf(sqrt(0.5 * (1.0 - pan)), 0.0, 1.0)
	var pr := clampf(sqrt(0.5 * (1.0 + pan)), 0.0, 1.0)
	var dur := 0.16 if kind == "sleigh" else (0.22 if kind == "kick" or kind == "bodhran" else (0.19 if kind == "snare" else 0.072))
	_add_voice({
		"kind": kind,
		"freq": 3680.0 * pitch_jit,
		"age": -maxf(delay, 0.0),
		"dur": dur,
		"amp": amp,
		"vel": clampf(pitch_jit, 0.75, 1.25),
		"pl": pl,
		"pr": pr,
		"ph": 0.0,
		"ph2": 0.0,
		"st": 0.0,
		"st2": 0.0,
	})


func _spawn_strum(kind: String, notes: Array, dur: float, amp: float, spread: float, upstroke: bool, base_delay: float = 0.0, vel: float = 0.78) -> void:
	var n := notes.size()
	if n == 0:
		return
	for i in range(n):
		var idx := (n - 1 - i) if upstroke else i
		var midi := int(notes[idx])
		var d := base_delay + float(i) * spread + absf(_fast_noise()) * 0.004
		var pan := clampf((float(midi) - 60.0) / 28.0, -0.48, 0.48)
		var v := vel * (1.0 - float(i) * 0.06)
		_spawn_note(kind, midi, dur, amp * (0.94 + 0.08 * _fast_noise()), pan, d, v)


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

	# Clean song switch every 16 bars matching world mood & cycling through all 8 distinct genres!
	if s8 == 0:
		_loop_pass += 1
		_bars_played += 8
		if _locked_song >= 0:
			_cur_song = _locked_song
			_bars_played = 0
		elif _bars_played >= 16:
			_bars_played = 0
			_loop_pass = 0
			var pool: Array[int] = [0, 3, 4, 5] # Folk, Chiptune, Lo-Fi, Celtic
			if _env_night > 0.58:
				pool = [2, 7, 4, 6] # Ambient, Synthwave, Lo-Fi, Gothic
			elif _arctic_mix > 0.52 or _env_deliver > 0.4:
				pool = [1, 7, 5, 2] # Carol, Synthwave, Celtic, Ambient
			elif mix_gothic > 0.65:
				pool = [6, 2, 7]
			elif _flight_mix > 0.5:
				pool = [7, 5, 3, 0]
			var next_idx := pool[_cur_song % pool.size()]
			if next_idx == _cur_song:
				next_idx = pool[(_cur_song + 1 + int(absf(_fast_noise()) * 3.0)) % pool.size()]
			_cur_song = next_idx

	var song: Dictionary = _songs[_cur_song]
	var style: String = str(song["style"])
	var chords: Array = song["chords"]
	var ch: Dictionary = chords[bar]
	var p_notes: Array = ch["p"]
	var b_root := int(ch["b"])
	var beat_dur := 60.0 / maxf(_current_bpm, 40.0)
	var is_b_pass := (_loop_pass % 2 == 1)

	# Musical phrasing & human dynamics:
	# - 4-bar swell peaking on bar 3, resolving warmly on bar 4
	# - Downbeat emphasis + softer passing off-beats
	# - Subtle authentic swing/rubato feel on Lo-Fi & Celtic
	var bar_in_4 := bar % 4
	var phrase_arc := 0.90 if bar_in_4 == 0 else (1.02 if bar_in_4 == 1 else (1.14 if bar_in_4 == 2 else 0.94))
	var beat_accent := 1.15 if sub == 0 else (1.06 if sub == 4 else (0.95 if sub % 2 == 0 else 0.80))
	var human_jit := absf(_fast_noise()) * 0.008
	var swing_d := (0.042 * beat_dur if (sub % 2 == 1 and style == "lofi") else (0.018 * beat_dur if (sub % 2 == 1 and style == "celtic") else 0.0))

	var grove := clampf(rock_drive * maxf(mix_rock, mix_metal), 0.0, 1.5)
	var use_heavy := mix_metal > 0.42
	var use_goth := mix_gothic > 0.35 or style == "gothic"

	# ROLE 1: SINGLE CLEAN BASS ANCHOR (matched to active genre with human phrasing!)
	if sub == 0:
		_apply_chord(bar)
		var b_kind := "chip_tri" if style == "chiptune" else ("synth_bass" if style == "synthwave" else "bass")
		_spawn_note(b_kind, b_root - 12 if use_heavy else b_root, beat_dur * 2.35, 0.165 * phrase_arc, -0.06, human_jit * 0.4, 0.96)
	elif sub == 4:
		var b_kind := "chip_tri" if style == "chiptune" else ("synth_bass" if style == "synthwave" else "bass")
		_spawn_note(b_kind, (b_root - 12 if use_heavy else b_root) + 7, beat_dur * 1.85, 0.118 * phrase_arc, -0.06, human_jit * 0.5, 0.80)
	elif style == "synthwave" and (sub == 2 or sub == 6):
		_spawn_note("synth_bass", b_root + 12, beat_dur * 0.52, 0.095, 0.0, human_jit * 0.3, 0.78)
	elif style == "chiptune" and (sub == 2 or sub == 6):
		_spawn_note("chip_tri", b_root + 12, beat_dur * 0.45, 0.092, 0.0, 0.0, 0.82)
	elif style == "folk" and sub == 6 and is_b_pass:
		# Subtle bass walking pickup note leading into the next bar!
		var next_b := int(chords[(bar + 1) % chords.size()]["b"])
		var walk_n := b_root + (2 if next_b > b_root else -2)
		_spawn_note("bass", walk_n, beat_dur * 0.7, 0.088, -0.06, human_jit, 0.68)
	elif grove > 0.85 and (sub == 2 or sub == 6):
		_spawn_note("bass", (b_root - 12 if use_heavy else b_root), beat_dur * 0.6, 0.088 * minf(grove, 1.2), -0.04, human_jit, 0.72)

	# ROLE 2: EXPRESSIVE LEAD MELODY (dynamic velocity, stereo key spread & phrase breathing!)
	var mn := int((song["mel"] as Array)[s8])
	if mn >= 0:
		var lead_kind := "piano"
		var lead_amp := 0.175
		match style:
			"carol":
				lead_kind = "celesta"
				lead_amp = 0.155
			"ambient":
				lead_kind = "flute"
				lead_amp = 0.165
			"chiptune":
				lead_kind = "chip_sq"
				lead_amp = 0.105
			"lofi":
				lead_kind = "rhodes"
				lead_amp = 0.168
			"celtic":
				lead_kind = "whistle"
				lead_amp = 0.148
			"gothic":
				lead_kind = "harpsi"
				lead_amp = 0.140
			"synthwave":
				lead_kind = "synth_lead"
				lead_amp = 0.132
			_:
				lead_kind = "flute" if _flight_mix > 0.45 else ("celesta" if (_arctic_mix > 0.55 and mix_holiday > 0.25) else "piano")
				lead_amp = 0.170
		if use_goth and style != "gothic" and mix_gothic > mix_cute:
			lead_kind = "harpsi"
			lead_amp = 0.135
		# Look ahead to next non-rest note spacing so held notes ring naturally and fast notes stay crisp!
		var hold_steps := 1
		while (s8 + hold_steps) < 64 and int((song["mel"] as Array)[s8 + hold_steps]) < 0 and hold_steps < 6:
			hold_steps += 1
		var note_len := beat_dur * clampf(float(hold_steps) * 0.62 + 0.35, 0.55, 2.85)
		if style == "celtic" or style == "chiptune":
			note_len = beat_dur * clampf(float(hold_steps) * 0.50 + 0.18, 0.40, 1.35)
		var vel := clampf(phrase_arc * beat_accent * (0.94 + 0.10 * _fast_noise()), 0.45, 1.20)
		var key_pan := clampf((float(mn) - 67.0) / 30.0, -0.35, 0.35)
		var play_midi := mn + (12 if lead_kind == "celesta" else 0)
		_spawn_note(lead_kind, play_midi, note_len, lead_amp * vel * clampf(maxf(mix_cute, maxf(mix_gothic, 0.52)), 0.40, 1.25), key_pan, swing_d + human_jit, vel)
		# Gentle octave shimmer on B-pass climax bars (bars 4 & 5) for real song evolution!
		if is_b_pass and (bar == 4 or bar == 5) and sub == 0 and style != "chiptune" and style != "gothic":
			_spawn_note("celesta" if style == "carol" or style == "ambient" else "acoustic", mn + 12, beat_dur * 2.2, lead_amp * 0.28, -key_pan * 0.8, swing_d + 0.018, 0.62)
		if (use_heavy or mix_rock > 0.85) and style != "lofi" and style != "ambient":
			var g_amp := 0.085 * vel * clampf(maxf(mix_metal, (mix_rock - 0.5) * 0.75), 0.0, 1.10)
			_spawn_note("guitar" if use_heavy else "soft_gtr", mn, beat_dur * 1.65, g_amp, 0.16, swing_d + human_jit, vel)

	# ROLE 3: HUMAN STRUMMED / BROKEN CHORDS & NATURAL DRUM GROOVE
	if style == "folk":
		if sub == 0:
			_spawn_strum("acoustic", p_notes, beat_dur * 2.3, 0.056 * phrase_arc, 0.022, false, 0.0, 0.76)
		elif sub == 4:
			_spawn_strum("acoustic", p_notes, beat_dur * 1.5, 0.044 * phrase_arc, 0.018, true, 0.01, 0.64)
		elif sub == 2 or (sub == 6 and is_b_pass):
			var arp_n := int(p_notes[(sub / 2) % p_notes.size()]) + 12
			_spawn_note("acoustic", arp_n, beat_dur * 1.35, 0.048 * phrase_arc, 0.24 if sub == 2 else -0.24, human_jit, 0.62)
	elif style == "carol":
		if sub == 0 or sub == 4:
			_spawn_strum("piano", p_notes, beat_dur * 2.4, 0.050 * phrase_arc, 0.032, false, 0.0, 0.66)
		elif sub % 2 == 1 and is_b_pass:
			_spawn_note("celesta", int(p_notes[sub % 3]) + 12, beat_dur * 1.2, 0.034, -0.32 + float(sub % 3) * 0.32, 0.01, 0.52)
	elif style == "ambient":
		if sub == 0:
			_spawn_strum("piano", p_notes, beat_dur * 4.2, 0.042 * phrase_arc, 0.065, false, 0.0, 0.52)
	elif style == "chiptune":
		if sub == 0 or sub == 4:
			_spawn_perc("kick", 0.20 * phrase_arc, 0.0, 0.0, 0.98 + 0.04 * absf(_fast_noise()))
		if sub == 2 or sub == 6:
			_spawn_perc("snare", 0.11 * phrase_arc, 0.05, human_jit * 0.3, 0.96 + 0.08 * absf(_fast_noise()))
		if sub % 2 == 1:
			_spawn_perc("hat", 0.040, 0.22, 0.0, 0.95 + 0.10 * absf(_fast_noise()))
	elif style == "lofi":
		if sub == 0 or sub == 5:
			_spawn_perc("kick", 0.21 * (1.0 if sub == 0 else 0.72), 0.0, swing_d, 0.96 + 0.06 * absf(_fast_noise()))
		if sub == 2 or sub == 6:
			_spawn_perc("snare", 0.105 * (1.0 if sub == 2 else 0.90), 0.04, 0.008 + human_jit, 0.95 + 0.10 * absf(_fast_noise()))
		if sub % 2 == 1:
			_spawn_perc("hat", 0.028, 0.26, swing_d + human_jit, 0.92 + 0.16 * absf(_fast_noise()))
		if sub == 0:
			_spawn_strum("rhodes", p_notes, beat_dur * 3.6, 0.052 * phrase_arc, 0.028, false, 0.005, 0.68)
	elif style == "celtic":
		if sub == 0 or sub == 3 or sub == 6:
			_spawn_perc("bodhran", (0.21 if sub == 0 else 0.13) * phrase_arc, -0.10, swing_d + human_jit * 0.5, 0.95 + 0.10 * absf(_fast_noise()))
		if sub == 0:
			_spawn_strum("acoustic", p_notes, beat_dur * 1.45, 0.060 * phrase_arc, 0.016, false, 0.0, 0.80)
		elif sub == 4:
			_spawn_strum("acoustic", p_notes, beat_dur * 1.15, 0.048 * phrase_arc, 0.015, true, swing_d, 0.68)
	elif style == "synthwave":
		if sub == 0 or sub == 4:
			_spawn_perc("kick", 0.24 * phrase_arc, 0.0, 0.0, 1.0)
		if sub == 2 or sub == 6:
			_spawn_perc("snare", 0.145 * phrase_arc, 0.0, 0.0, 0.98 + 0.04 * absf(_fast_noise()))
		if sub % 2 == 1:
			_spawn_perc("hat", 0.042, 0.28, 0.0, 0.95 + 0.10 * absf(_fast_noise()))
		if sub == 0 and is_b_pass:
			_spawn_strum("synth_lead", p_notes, beat_dur * 3.0, 0.028, 0.035, false, 0.02, 0.56)
	elif style == "gothic" or use_goth:
		if sub % 2 == 0:
			_spawn_note("harpsi", int(p_notes[(sub / 2) % 3]), beat_dur * 0.95, 0.072 * phrase_arc * clampf(maxf(mix_gothic, 0.85), 0.5, 1.2), -0.28 if sub % 4 == 0 else 0.28, human_jit * 0.5, beat_accent * 0.78)
		if sub == 0 and bar == 7:
			_spawn_perc("kick", 0.18, 0.0, 0.0, 0.92)
	elif grove > 0.22 and _env_swim < 0.5:
		var dl := smoothstep(0.22, 0.95, grove)
		if sub == 0 or sub == 4 or (use_heavy and sub == 6):
			_spawn_perc("kick", 0.22 * dl, 0.0, human_jit * 0.4, 0.97 + 0.05 * absf(_fast_noise()))
		if sub == 2 or sub == 6:
			_spawn_perc("snare", 0.13 * dl, 0.04, human_jit * 0.6, 0.95 + 0.09 * absf(_fast_noise()))
		if sub % 2 == 0 or grove > 0.8:
			_spawn_perc("hat", 0.044 * dl * (1.0 if sub % 2 == 0 else 0.52), 0.22, human_jit * 0.5, 0.92 + 0.16 * absf(_fast_noise()))
		if sub == 0:
			_spawn_note("guitar" if use_heavy else "soft_gtr", b_root, beat_dur * 2.4, 0.075 * dl, -0.42, human_jit, 0.82)

	# Tasteful subtle turnaround snare ghost hit on bar 8 before looping back to bar 1!
	if bar == 7 and sub == 7 and (style == "lofi" or style == "synthwave" or style == "chiptune" or grove > 0.45):
		_spawn_perc("snare", 0.068, -0.06, swing_d, 1.06)

	# ROLE 4: Gentle festive sleigh bells (ONLY in snow/Arctic or Carol when Holiday slider is on!)
	var sleigh := (maxf(_arctic_mix, _env_snow * 0.7) if style != "carol" else 0.9) * mix_holiday
	if sleigh > 0.18 and style != "chiptune" and style != "lofi" and (sub == 0 or sub == 2 or sub == 4 or sub == 6):
		_spawn_perc("sleigh", 0.040 * minf(sleigh, 1.2) * (1.0 if (sub == 2 or sub == 6) else 0.60), 0.30 if (sub == 2 or sub == 6) else -0.30, human_jit, 0.96 + 0.08 * absf(_fast_noise()))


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
			var vel: float = float(v.get("vel", 0.85))
			var ph: float = float(v["ph"])
			var sig := 0.0
			var sr := 0.72

			if kind == "piano":
				# Rich grand piano: detuned unison pair, soft felt hammer transient & velocity-scaled harmonic bloom
				var ph2: float = float(v["ph2"])
				ph += f * 0.9986 * TAU * dt
				ph2 += f * 1.0014 * TAU * dt
				v["ph2"] = ph2
				var hammer := _fast_noise() * exp(-age * 165.0) * 0.10 * vel
				var h2 := sin(ph * 2.0) * 0.22 * vel * exp(-t * 4.8)
				var h3 := sin(ph * 3.0) * 0.09 * vel * exp(-t * 7.5)
				var h4 := sin(ph * 4.0) * 0.04 * vel * exp(-t * 11.0)
				var body := (sin(ph) * 0.56 + sin(ph2) * 0.44 + h2 + h3 + h4 + hammer)
				var p_st: float = float(v["st"]) + (body - float(v["st"])) * clampf(0.18 + 0.36 * vel * exp(-t * 2.5), 0.10, 0.65)
				v["st"] = p_st
				sig = p_st * minf(age / 0.008, 1.0) * exp(-t * 2.65) * amp
				sr = 0.64
			elif kind == "celesta":
				# Authentic struck metal bar with crystalline 2x + 3.99x tine overtones
				ph += f * TAU * dt
				var tap := _fast_noise() * exp(-age * 240.0) * 0.06
				sig = (sin(ph) * 0.72 + sin(ph * 2.0) * 0.18 * exp(-t * 4.2) + sin(ph * 3.99) * 0.09 * exp(-t * 8.5) + tap) * minf(age / 0.004, 1.0) * exp(-t * 3.0) * amp
				sr = 0.78
			elif kind == "flute":
				# Breathy wooden flute: gentle air chiff, expressive swell & delayed lip vibrato
				var vib := 1.0 + sin(age * 5.2 * TAU) * 0.0044 * smoothstep(0.10, 0.42, t)
				ph += f * vib * TAU * dt
				var chiff := _fast_noise() * exp(-age * 48.0) * 0.14
				var env := sin(minf(t * 3.6, 1.0) * PI * 0.5) * exp(-t * 1.15) * (1.0 - smoothstep(0.76, 1.0, t))
				var raw_fl := sin(ph) * 0.84 + sin(ph * 2.0) * 0.13 + sin(ph * 3.0) * 0.03 + chiff
				var f_st: float = float(v["st"]) + (raw_fl - float(v["st"])) * 0.36
				v["st"] = f_st
				sig = f_st * env * amp
				sr = 0.74
			elif kind == "harpsi":
				# Crisp baroque quill pluck with rich woody string decay
				ph += f * TAU * dt
				var pluck := _fast_noise() * exp(-age * 220.0) * 0.12
				var hraw := sin(ph) * 0.46 + sin(ph * 2.0) * 0.32 + sin(ph * 3.0) * 0.20 + sin(ph * 4.0) * 0.10 * exp(-t * 5.0) + pluck
				var st: float = float(v["st"]) + (hraw - float(v["st"])) * 0.48
				v["st"] = st
				sig = st * minf(age / 0.003, 1.0) * exp(-t * 4.2) * amp
				sr = 0.58
			elif kind == "bass":
				# Warm upright/electric fingered bass: fleshy thumb transient + woody resonant body
				ph += f * TAU * dt
				var thump := _fast_noise() * exp(-age * 110.0) * 0.09
				var raw_b := sin(ph) * 0.84 + sin(ph * 2.0) * 0.19 * exp(-t * 4.2) + sin(ph * 3.0) * 0.05 * exp(-t * 8.0) + thump
				var b_st: float = float(v["st"]) + (raw_b - float(v["st"])) * 0.19
				v["st"] = b_st
				sig = _soft_warm(b_st, 1.25) * minf(age / 0.012, 1.0) * exp(-t * 2.2) * amp
				sr = 0.14
			elif kind == "soft_gtr" or kind == "guitar":
				var ph2: float = float(v["ph2"])
				ph += f * TAU * dt
				ph2 += f * 1.498 * TAU * dt
				v["ph2"] = ph2
				var pick := _fast_noise() * exp(-age * 180.0) * 0.14
				var raw := (sin(ph) + 0.48 * sin(ph * 2.0) + 0.20 * sin(ph * 3.0)) * 0.58 + sin(ph2) * 0.40 + pick
				var dr := _soft_warm(raw, 3.4 if kind == "guitar" else 1.80)
				var st: float = float(v["st"]) + (dr - float(v["st"])) * 0.22
				v["st"] = st
				sig = st * minf(age / 0.006, 1.0) * exp(-t * 2.5) * amp
				sr = 0.48
			elif kind == "kick":
				# Warm acoustic kick: low chest thump + tiny beater click transient
				ph += (46.0 * vel + 104.0 * exp(-age * 38.0)) * TAU * dt
				var beater := _fast_noise() * exp(-age * 210.0) * 0.16
				sig = _soft_warm(sin(ph) * exp(-age * 14.5) + beater, 1.32) * amp
				sr = 0.08
			elif kind == "snare":
				# Natural roomy snare: woody shell resonance + crisp filtered snare wire sizzle
				ph += (182.0 * vel - 48.0 * minf(age * 16.0, 1.0)) * TAU * dt
				var n := _fast_noise()
				var hp: float = float(v["st"]) + (n - float(v["st"])) * 0.14
				v["st"] = hp
				sig = _soft_warm(sin(ph) * exp(-age * 24.0) * 0.44 + (n - hp) * exp(-age * 16.5) * 0.72, 1.18) * amp
				sr = 0.42
			elif kind == "hat":
				var n := _fast_noise()
				var hp: float = float(v["st"]) + (n - float(v["st"])) * 0.36
				v["st"] = hp
				sig = (n - hp) * exp(-age * 42.0) * amp
				sr = 0.18
			elif kind == "sleigh":
				ph += f * TAU * dt
				var n := _fast_noise()
				var hp: float = float(v["st"]) + (n - float(v["st"])) * 0.30
				v["st"] = hp
				sig = ((sin(ph) * 0.42 + sin(ph * 1.27) * 0.32 + (n - hp) * 0.28) * minf(age / 0.008, 1.0) * exp(-t * 5.8)) * amp
				sr = 0.48
			elif kind == "chip_sq":
				ph += f * TAU * dt
				var sq := 1.0 if fposmod(ph, TAU) < PI else -1.0
				var st: float = float(v["st"]) + (sq - float(v["st"])) * 0.28
				v["st"] = st
				sig = st * minf(age / 0.005, 1.0) * (1.0 - smoothstep(0.72, 1.0, t)) * amp
				sr = 0.26
			elif kind == "chip_tri":
				ph += f * TAU * dt
				var tri := absf(fposmod(ph / TAU, 1.0) * 4.0 - 2.0) - 1.0
				sig = tri * minf(age / 0.006, 1.0) * exp(-t * 1.8) * amp
				sr = 0.08
			elif kind == "rhodes":
				# Fender Rhodes: warm reed fundamental + glassy bell-tine transient + lush tremolo
				ph += f * TAU * dt
				var trem := 0.86 + 0.14 * sin(age * 4.1 * TAU)
				var tine := sin(ph * 4.0) * 0.14 * vel * exp(-t * 11.0)
				var raw := sin(ph) * 0.80 + sin(ph * 2.0) * 0.18 * exp(-t * 4.0) + sin(ph * 3.0) * 0.09 * exp(-t * 8.0) + tine
				sig = raw * trem * minf(age / 0.010, 1.0) * exp(-t * 2.2) * amp
				sr = 0.68
			elif kind == "synth_lead":
				var ph2: float = float(v["ph2"])
				ph += f * 0.996 * TAU * dt
				ph2 += f * 1.004 * TAU * dt
				v["ph2"] = ph2
				var saw1 := fposmod(ph / TAU, 1.0) * 2.0 - 1.0
				var saw2 := fposmod(ph2 / TAU, 1.0) * 2.0 - 1.0
				var raw := (saw1 + saw2) * 0.45
				var cut := 0.12 + 0.24 * vel * exp(-t * 2.8)
				var st: float = float(v["st"]) + (raw - float(v["st"])) * cut
				v["st"] = st
				sig = st * minf(age / 0.016, 1.0) * exp(-t * 1.55) * amp
				sr = 0.78
			elif kind == "synth_bass":
				ph += f * TAU * dt
				var saw := fposmod(ph / TAU, 1.0) * 2.0 - 1.0
				var raw := sin(ph) * 0.62 + saw * 0.38
				var st: float = float(v["st"]) + (raw - float(v["st"])) * 0.18
				v["st"] = st
				sig = _soft_warm(st, 1.38) * minf(age / 0.007, 1.0) * exp(-t * 2.8) * amp
				sr = 0.18
			elif kind == "whistle":
				var vib := 1.0 + sin(age * 5.8 * TAU) * 0.0052 * smoothstep(0.08, 0.42, t)
				ph += f * vib * TAU * dt
				var chiff := _fast_noise() * exp(-age * 55.0) * 0.14
				var br := _fast_noise() * 0.035 * exp(-t * 1.8)
				sig = (sin(ph) * 0.78 + sin(ph * 2.0) * 0.18 + sin(ph * 3.0) * 0.04 + chiff + br) * minf(age / 0.012, 1.0) * (1.0 - smoothstep(0.74, 1.0, t)) * amp
				sr = 0.64
			elif kind == "acoustic":
				# Warm plucked nylon/steel guitar string: pick transient + wooden hollow body bloom
				ph += f * TAU * dt
				var pick := _fast_noise() * exp(-age * 210.0) * 0.16 * vel
				var raw := sin(ph) * 0.62 + sin(ph * 2.0) * 0.28 * exp(-t * 4.4) + sin(ph * 3.0) * 0.14 * exp(-t * 8.2) + sin(ph * 4.0) * 0.06 * exp(-t * 12.0) + pick
				var a_st: float = float(v["st"]) + (raw - float(v["st"])) * clampf(0.16 + 0.34 * vel * exp(-t * 2.8), 0.10, 0.58)
				v["st"] = a_st
				sig = a_st * minf(age / 0.004, 1.0) * exp(-t * 3.2) * amp
				sr = 0.58
			elif kind == "bodhran":
				# Hollow wooden Celtic frame drum
				ph += (74.0 * vel + 64.0 * exp(-age * 26.0)) * TAU * dt
				var n := _fast_noise()
				var skin := n * exp(-age * 46.0) * 0.20
				sig = _soft_warm(sin(ph) * exp(-age * 12.5) * 0.86 + skin, 1.18) * amp
				sr = 0.26

			v["ph"] = ph
			v["age"] = age
			var pl: float = float(v["pl"])
			var pr: float = float(v["pr"])
			dry_l += sig * pl
			dry_r += sig * pr
			rev_l += sig * pl * sr
			rev_r += sig * pr * sr
			j -= 1

		# Lush diffused stereo concert-hall reverb: 4 damped prime combs + early stereo cross-feed
		var cl1 := _c_l1[_c_i_l1]; _c_lp_l1 += (cl1 - _c_lp_l1) * 0.34
		var cl2 := _c_l2[_c_i_l2]; _c_lp_l2 += (cl2 - _c_lp_l2) * 0.30
		var cr1 := _c_r1[_c_i_r1]; _c_lp_r1 += (cr1 - _c_lp_r1) * 0.34
		var cr2 := _c_r2[_c_i_r2]; _c_lp_r2 += (cr2 - _c_lp_r2) * 0.30

		var c_fb := clampf(rev_fb + 0.14, 0.38, 0.56)
		_c_l1[_c_i_l1] = clampf(rev_l + _c_lp_l1 * c_fb, -1.0, 1.0)
		_c_l2[_c_i_l2] = clampf(rev_l + _c_lp_l2 * (c_fb * 0.94), -1.0, 1.0)
		_c_r1[_c_i_r1] = clampf(rev_r + _c_lp_r1 * c_fb, -1.0, 1.0)
		_c_r2[_c_i_r2] = clampf(rev_r + _c_lp_r2 * (c_fb * 0.94), -1.0, 1.0)
		_c_i_l1 = (_c_i_l1 + 1) % C_LEN_L1
		_c_i_l2 = (_c_i_l2 + 1) % C_LEN_L2
		_c_i_r1 = (_c_i_r1 + 1) % C_LEN_R1
		_c_i_r2 = (_c_i_r2 + 1) % C_LEN_R2

		var hall_l := (_c_lp_l1 + _c_lp_l2) * 0.5
		var hall_r := (_c_lp_r1 + _c_lp_r2) * 0.5

		var tl := _dly_l[_dly_idx_l]
		var tr := _dly_r[_dly_idx_r]
		_dly_lp_l += (tl - _dly_lp_l) * 0.24
		_dly_lp_r += (tr - _dly_lp_r) * 0.24
		_dly_l[_dly_idx_l] = clampf(hall_l + _dly_lp_r * (rev_fb * 0.62), -1.0, 1.0)
		_dly_r[_dly_idx_r] = clampf(hall_r + _dly_lp_l * (rev_fb * 0.62), -1.0, 1.0)
		_dly_idx_l = (_dly_idx_l + 1) % _dly_len_l
		_dly_idx_r = (_dly_idx_r + 1) % _dly_len_r

		var ol := dry_l + (hall_l * 0.68 + _dly_lp_l * 0.32) * rev_wet
		var or_ := dry_r + (hall_r * 0.68 + _dly_lp_r * 0.32) * rev_wet
		# Gentle warm analog tape-style bus saturation
		ol = clampf(ol * 1.15 / (1.0 + absf(ol) * 0.48), -0.84, 0.84)
		or_ = clampf(or_ * 1.15 / (1.0 + absf(or_) * 0.48), -0.84, 0.84)
		_playback.push_frame(Vector2(ol, or_))

	if _pad_t > 10000.0:
		_pad_t -= 10000.0
	if _beat_pos > 16384.0:
		_beat_pos -= 16384.0
