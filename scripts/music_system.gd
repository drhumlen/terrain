class_name MusicSystem
extends Node

@export_range(0.0, 1.0) var music_volume: float = 0.60
@export_range(0.0, 1.5) var rock_drive: float = 1.0

# Mixer sliders (cleanly shape warmth, groove, cinematic darkness & shimmer without clutter!)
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

# EMA-smoothed speed -> comfortable modern tempo
var _ema_speed: float = 0.0
var _current_bpm: float = 96.0
var _beat_pos: float = 0.0
var _step_idx: int = -1
var _cur_song: int = 0
var _locked_song: int = -1 # -1 = Auto dynamic switching; 0..7 = pinned modern track
var _cur_bar: int = 0
var _bars_played: int = 0
var _loop_pass: int = 0

# Lush wide stereo Juno-style 4-voice chord pad with REAL sidechain pumping & slow filter sweep!
var _pad_freqs: Array[float] = [220.0, 261.63, 329.63, 392.0]
var _pad_targets: Array[float] = [220.0, 261.63, 329.63, 392.0]
var _pad_ph_l: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _pad_ph_r: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _pad_lp_l: float = 0.0
var _pad_lp_r: float = 0.0
var _pad_lp_l2: float = 0.0
var _pad_lp_r2: float = 0.0
var _pad_t: float = 0.0
var _sidechain: float = 1.0 # Ducks softly on kick hits and swells smoothly back up!
var _sidechain_depth: float = 0.0

# Continuous deep warm sub-bass drone following chord root smoothly
var _sub_freq: float = 65.4
var _sub_target: float = 65.4
var _sub_ph: float = 0.0
var _sub_env: float = 0.0

var _voices: Array[Dictionary] = []
const MAX_VOICES: int = 24

# Smooth low-pass-damped lush concert-hall reverb (4 prime combs + soft stereo cross-feed)
var _dly_l: PackedFloat32Array = PackedFloat32Array()
var _dly_r: PackedFloat32Array = PackedFloat32Array()
var _dly_len_l: int = 4421
var _dly_len_r: int = 5843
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
const C_LEN_L1: int = 1237
const C_LEN_L2: int = 1789
const C_LEN_R1: int = 1327
const C_LEN_R2: int = 1913

# Final soft warmth mastering filter state
var _bus_lp_l: float = 0.0
var _bus_lp_r: float = 0.0
var _dc_x_l: float = 0.0
var _dc_y_l: float = 0.0
var _dc_x_r: float = 0.0
var _dc_y_r: float = 0.0

const SONG_NAMES: Array[String] = [
	"Horizon",
	"Winter Solstice",
	"Frost & Echo",
	"Glass Pines",
	"Velvet Night",
	"Golden Road",
	"Northern Lights",
	"Midnight Drive",
]
const SONG_STYLES: Array[String] = [
	"Indie Chill",
	"Holiday Cinema",
	"Ambient",
	"Felt Piano",
	"Lo-Fi",
	"Acoustic Indie",
	"Future Bass",
	"Synth-Pop",
]
const KEY_NAMES: Array[String] = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]

# ZERO aliasing, ZERO Game Boy bleeps!
# Rich modern 4-note chord voicings (maj7, min9, add9, sus2) with spacious emotional melodies.
const BASE_SONGS: Array[Dictionary] = [
	# 0: Horizon — Indie Chill / Electronic (Fmaj7 -> Dm9 -> Bbmaj7 -> Csus4/C)
	{
		"style": "indie_chill",
		"key_base": 5,
		"minor": false,
		"bpm_base": 98.0,
		"sidechain": 0.62,
		"chords": [
			{"b": 41, "p": [53, 57, 60, 64]}, # Fmaj7
			{"b": 38, "p": [50, 53, 57, 60]}, # Dm7
			{"b": 46, "p": [53, 58, 62, 65]}, # Bbmaj7
			{"b": 48, "p": [55, 60, 62, 64]}, # Cadd9
			{"b": 41, "p": [53, 57, 60, 64]}, # Fmaj7
			{"b": 45, "p": [52, 57, 60, 64]}, # Am7
			{"b": 46, "p": [53, 58, 62, 65]}, # Bbmaj7
			{"b": 48, "p": [55, 60, 64, 67]}, # C
		],
		"mel": [
			69, -1, -1, 72, -1, -1, 67, -1,
			65, -1, -1, -1, 69, -1, -1, -1,
			70, -1, 69, -1, 65, -1, -1, -1,
			67, -1, -1, -1, -1, -1, -1, -1,
			72, -1, -1, 74, -1, -1, 76, -1,
			72, -1, -1, 69, -1, -1, -1, -1,
			70, -1, -1, 72, 69, -1, 65, -1,
			67, -1, -1, -1, -1, -1, -1, -1,
		],
	},
	# 1: Winter Solstice — Modern Orchestral Holiday Score (Gmaj9 -> Em9 -> Cmaj7 -> Dadd9)
	{
		"style": "holiday_cinema",
		"key_base": 7,
		"minor": false,
		"bpm_base": 88.0,
		"sidechain": 0.22,
		"chords": [
			{"b": 43, "p": [50, 55, 59, 62]}, # G
			{"b": 40, "p": [52, 55, 59, 62]}, # Em7
			{"b": 48, "p": [55, 59, 60, 64]}, # Cmaj7
			{"b": 50, "p": [54, 57, 62, 64]}, # Dadd9
			{"b": 43, "p": [50, 55, 59, 66]}, # Gmaj7
			{"b": 47, "p": [54, 59, 62, 66]}, # Bm7
			{"b": 48, "p": [55, 60, 62, 64]}, # Cadd9
			{"b": 50, "p": [54, 57, 62, 66]}, # D
		],
		"mel": [
			71, -1, -1, 74, -1, -1, 78, -1,
			76, -1, -1, 74, 71, -1, -1, -1,
			72, -1, 74, -1, 76, -1, -1, -1,
			74, -1, -1, -1, -1, -1, -1, -1,
			71, -1, -1, 74, 79, -1, 78, -1,
			74, -1, -1, -1, 71, -1, -1, -1,
			72, -1, -1, 76, 74, -1, 71, -1,
			69, -1, -1, -1, -1, -1, -1, -1,
		],
	},
	# 2: Frost & Echo — Ambient Electronic Cinema (Em9 -> Cmaj7 -> Gmaj7 -> Dsus2)
	{
		"style": "ambient",
		"key_base": 4,
		"minor": true,
		"bpm_base": 78.0,
		"sidechain": 0.14,
		"chords": [
			{"b": 40, "p": [52, 55, 59, 66]}, # Em9
			{"b": 48, "p": [55, 59, 60, 64]}, # Cmaj7
			{"b": 43, "p": [50, 55, 59, 66]}, # Gmaj7
			{"b": 50, "p": [52, 57, 62, 66]}, # Dadd9
			{"b": 40, "p": [52, 55, 59, 62]}, # Em7
			{"b": 48, "p": [55, 59, 62, 64]}, # Cmaj9
			{"b": 45, "p": [52, 55, 60, 64]}, # Am7
			{"b": 47, "p": [54, 57, 59, 66]}, # Bm7
		],
		"mel": [
			71, -1, -1, -1, 74, -1, -1, -1,
			71, -1, -1, -1, -1, -1, -1, -1,
			74, -1, -1, -1, 78, -1, -1, -1,
			76, -1, -1, -1, -1, -1, -1, -1,
			71, -1, -1, -1, 76, -1, -1, -1,
			74, -1, -1, -1, 71, -1, -1, -1,
			69, -1, -1, -1, 67, -1, -1, -1,
			66, -1, -1, -1, -1, -1, -1, -1,
		],
	},
	# 3: Glass Pines — Intimate Felt Piano & Warm Strings (Dmaj9 -> Bm7 -> Gmaj7 -> Asus4)
	{
		"style": "felt_piano",
		"key_base": 2,
		"minor": false,
		"bpm_base": 82.0,
		"sidechain": 0.08,
		"chords": [
			{"b": 38, "p": [50, 54, 57, 61]}, # Dmaj7
			{"b": 47, "p": [50, 54, 57, 61]}, # Bm9
			{"b": 43, "p": [50, 54, 55, 59]}, # Gmaj7
			{"b": 45, "p": [50, 52, 57, 61]}, # Asus4/A
			{"b": 38, "p": [50, 54, 57, 64]}, # Dadd9
			{"b": 42, "p": [49, 52, 54, 57]}, # F#m7
			{"b": 43, "p": [50, 54, 59, 62]}, # Gmaj7
			{"b": 45, "p": [52, 57, 61, 64]}, # A
		],
		"mel": [
			66, -1, 69, -1, 73, -1, 69, -1,
			66, -1, -1, 69, 64, -1, -1, -1,
			62, -1, 66, -1, 71, -1, 69, -1,
			64, -1, -1, -1, -1, -1, -1, -1,
			69, -1, 73, -1, 76, -1, 74, -1,
			73, -1, -1, 69, 66, -1, -1, -1,
			67, -1, 71, -1, 74, -1, 71, -1,
			69, -1, -1, -1, -1, -1, -1, -1,
		],
	},
	# 4: Velvet Night — Modern Lo-Fi Chillhop (Ebmaj9 -> Cm9 -> Abmaj7 -> Bb13)
	{
		"style": "lofi",
		"key_base": 3,
		"minor": false,
		"bpm_base": 80.0,
		"sidechain": 0.44,
		"chords": [
			{"b": 39, "p": [50, 55, 58, 62]}, # Ebmaj7
			{"b": 48, "p": [51, 55, 58, 62]}, # Cm9
			{"b": 44, "p": [51, 55, 56, 60]}, # Abmaj7
			{"b": 46, "p": [53, 56, 58, 62]}, # Bb7
			{"b": 39, "p": [53, 55, 58, 62]}, # Ebmaj9
			{"b": 43, "p": [50, 53, 55, 58]}, # Gm7
			{"b": 41, "p": [51, 53, 56, 60]}, # Fm7
			{"b": 46, "p": [53, 56, 60, 62]}, # Bb9
		],
		"mel": [
			67, -1, -1, 70, 74, -1, -1, -1,
			72, -1, 70, -1, 67, -1, -1, -1,
			68, -1, -1, 72, 70, -1, 67, -1,
			65, -1, -1, -1, -1, -1, -1, -1,
			70, -1, -1, 74, 72, -1, 67, -1,
			70, -1, 67, -1, 62, -1, -1, -1,
			65, -1, 68, -1, 67, -1, 63, -1,
			65, -1, -1, -1, -1, -1, -1, -1,
		],
	},
	# 5: Golden Road — Modern Acoustic Indie (Cadd9 -> Gmaj7 -> Am7 -> Fmaj7)
	{
		"style": "acoustic_indie",
		"key_base": 0,
		"minor": false,
		"bpm_base": 96.0,
		"sidechain": 0.30,
		"chords": [
			{"b": 48, "p": [52, 55, 60, 62]}, # Cadd9
			{"b": 43, "p": [50, 55, 59, 62]}, # G
			{"b": 45, "p": [52, 55, 60, 64]}, # Am7
			{"b": 41, "p": [53, 57, 60, 64]}, # Fmaj7
			{"b": 48, "p": [52, 55, 60, 64]}, # C
			{"b": 40, "p": [52, 55, 59, 62]}, # Em7
			{"b": 41, "p": [53, 57, 60, 64]}, # Fmaj7
			{"b": 43, "p": [50, 55, 59, 62]}, # G
		],
		"mel": [
			64, -1, 67, -1, 72, -1, 71, -1,
			67, -1, -1, -1, 69, -1, -1, -1,
			72, -1, 69, -1, 67, -1, 64, -1,
			65, -1, -1, -1, -1, -1, -1, -1,
			67, -1, 72, -1, 76, -1, 74, -1,
			71, -1, 67, -1, 64, -1, -1, -1,
			69, -1, 72, -1, 67, -1, 65, -1,
			67, -1, -1, -1, -1, -1, -1, -1,
		],
	},
	# 6: Northern Lights — Modern Future Bass / Chill Electronic (Am9 -> Fmaj7 -> Cmaj9 -> Gadd9)
	{
		"style": "future_bass",
		"key_base": 9,
		"minor": true,
		"bpm_base": 106.0,
		"sidechain": 0.78,
		"chords": [
			{"b": 45, "p": [52, 57, 60, 64]}, # Am7
			{"b": 41, "p": [53, 57, 60, 64]}, # Fmaj7
			{"b": 48, "p": [52, 55, 60, 62]}, # Cadd9
			{"b": 43, "p": [50, 55, 59, 62]}, # G
			{"b": 45, "p": [55, 59, 60, 64]}, # Am9
			{"b": 41, "p": [53, 57, 60, 64]}, # Fmaj7
			{"b": 38, "p": [50, 53, 57, 60]}, # Dm7
			{"b": 43, "p": [50, 55, 59, 64]}, # G6
		],
		"mel": [
			72, -1, -1, 76, -1, -1, 74, -1,
			72, -1, -1, -1, 69, -1, -1, -1,
			72, -1, 76, -1, 79, -1, 76, -1,
			74, -1, -1, -1, -1, -1, -1, -1,
			76, -1, 79, -1, 81, -1, 79, -1,
			76, -1, -1, 72, 69, -1, -1, -1,
			74, -1, 72, -1, 69, -1, 72, -1,
			71, -1, -1, -1, -1, -1, -1, -1,
		],
	},
	# 7: Midnight Drive — Modern Synth-Pop / Dark Chill (Cm9 -> Abmaj7 -> Ebmaj7 -> Bbadd9)
	{
		"style": "synth_pop",
		"key_base": 0,
		"minor": true,
		"bpm_base": 108.0,
		"sidechain": 0.68,
		"chords": [
			{"b": 36, "p": [51, 55, 58, 62]}, # Cm9
			{"b": 44, "p": [51, 55, 56, 60]}, # Abmaj7
			{"b": 39, "p": [50, 55, 58, 62]}, # Ebmaj7
			{"b": 46, "p": [53, 58, 60, 62]}, # Bbadd9
			{"b": 36, "p": [51, 55, 58, 62]}, # Cm9
			{"b": 41, "p": [51, 53, 56, 60]}, # Fm7
			{"b": 44, "p": [51, 55, 56, 60]}, # Abmaj7
			{"b": 43, "p": [50, 55, 58, 62]}, # Gm7
		],
		"mel": [
			72, -1, -1, 75, -1, -1, 74, -1,
			72, -1, -1, 68, -1, -1, -1, -1,
			70, -1, -1, 74, 75, -1, 74, -1,
			70, -1, -1, -1, -1, -1, -1, -1,
			75, -1, 74, -1, 72, -1, 70, -1,
			68, -1, -1, 72, 70, -1, -1, -1,
			72, -1, 75, -1, 74, -1, 70, -1,
			67, -1, -1, -1, -1, -1, -1, -1,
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

	var key_choices := [-2, -1, 0, 1, 2]
	_key_shift = key_choices[rng.randi() % key_choices.size()]
	_seed_bpm_bias = rng.randf_range(-2.0, 2.5)
	_cur_song = 0 # Always open on warm modern Indie Chill ("Horizon")!
	_bars_played = 0
	_loop_pass = 0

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
			"bpm_base": float(base_s["bpm_base"]),
			"sidechain": float(base_s["sidechain"]),
			"chords": t_chords,
			"mel": t_mel,
		})

	if _locked_song >= 0 and _locked_song < _songs.size():
		_cur_song = _locked_song
	_apply_chord(0)
	for i in range(4):
		_pad_freqs[i] = _pad_targets[i]
	_sub_freq = _sub_target


func set_song_style(idx: int) -> void:
	_locked_song = clampi(idx, -1, BASE_SONGS.size() - 1)
	if _locked_song >= 0 and not _songs.is_empty():
		_cur_song = _locked_song
		_bars_played = 0
		_loop_pass = 0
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

	var target_arc := clampf(smoothstep(0.18, 0.85, north_progress) + _env_snow * 0.25, 0.0, 1.0)
	_arctic_mix += (target_arc - _arctic_mix) * (1.0 - exp(-delta / 2.2))

	if not is_grounded and not is_swimming:
		_air_time += delta
	else:
		_air_time = 0.0
	var want_fly := is_airborne_glide or _air_time > 0.35
	_was_flying = want_fly
	var f_tau := 1.1 if want_fly else 1.5
	_flight_mix += ((1.0 if want_fly else 0.0) - _flight_mix) * (1.0 - exp(-delta / f_tau))

	var base_bpm := float(_songs[_cur_song]["bpm_base"]) if not _songs.is_empty() else 96.0
	_ema_speed += (clampf(speed_ms, 0.0, 32.0) - _ema_speed) * (1.0 - exp(-delta / 2.4))
	var target_bpm := base_bpm + _seed_bpm_bias + clampf(_ema_speed / 28.0, 0.0, 1.0) * 14.0
	target_bpm += _flight_mix * 4.0 - _env_night * 3.0 - _env_swim * 4.0
	target_bpm = clampf(target_bpm, 72.0, max_bpm)
	_current_bpm += (target_bpm - _current_bpm) * (1.0 - exp(-delta / 1.6))


func get_status_label() -> String:
	if _songs.is_empty():
		return "♪ Horizon [Indie Chill] • 98 BPM"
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
	var ch: Dictionary = chords[bar_idx % chords.size()]
	var p: Array = ch["p"]
	for i in range(4):
		_pad_targets[i] = _midi_to_hz(int(p[i % p.size()]))
	# Deep warm sub-bass octave sitting smoothly underneath every chord
	var br := int(ch["b"])
	while br > 41:
		br -= 12
	_sub_target = _midi_to_hz(br)
	_sub_env = 1.0
	_sidechain_depth = float(_songs[_cur_song]["sidechain"])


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


func _spawn_note(kind: String, midi: int, dur: float, amp: float, pan: float = 0.0, delay: float = 0.0, vel: float = 0.80) -> void:
	if amp <= 0.004 or midi < 0:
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
	if amp <= 0.004:
		return
	var pl := clampf(sqrt(0.5 * (1.0 - pan)), 0.0, 1.0)
	var pr := clampf(sqrt(0.5 * (1.0 + pan)), 0.0, 1.0)
	var dur := 0.28 if kind == "kick" else (0.24 if kind == "clap" else (0.16 if kind == "shaker" else 0.065))
	_add_voice({
		"kind": kind,
		"freq": 3200.0 * pitch_jit,
		"age": -maxf(delay, 0.0),
		"dur": dur,
		"amp": amp,
		"vel": clampf(pitch_jit, 0.78, 1.22),
		"pl": pl,
		"pr": pr,
		"ph": 0.0,
		"ph2": 0.0,
		"st": 0.0,
		"st2": 0.0,
	})


func _spawn_chord_roll(kind: String, notes: Array, dur: float, amp: float, spread: float, vel: float = 0.65) -> void:
	for i in range(notes.size()):
		var midi := int(notes[i])
		var d := float(i) * spread + absf(_fast_noise()) * 0.004
		var pan := clampf((float(midi) - 58.0) / 26.0, -0.52, 0.52)
		_spawn_note(kind, midi, dur, amp * (0.94 + 0.08 * _fast_noise()), pan, d, vel * (1.0 - float(i) * 0.05))


func _trigger_step(step: int) -> void:
	if _songs.is_empty():
		return
	var s8 := step % 64
	var bar := int(s8 / 8)
	var sub := s8 % 8
	_cur_bar = bar

	if s8 == 0:
		_loop_pass += 1
		_bars_played += 8
		if _locked_song >= 0:
			_cur_song = _locked_song
			_bars_played = 0
		elif _bars_played >= 16:
			_bars_played = 0
			_loop_pass = 0
			var pool: Array[int] = [0, 5, 3, 4] # Indie Chill, Acoustic Indie, Felt Piano, Lo-Fi
			if _env_night > 0.58:
				pool = [4, 7, 2, 3] # Lo-Fi, Synth-Pop, Ambient, Felt Piano
			elif _arctic_mix > 0.52 or _env_deliver > 0.4:
				pool = [1, 2, 6, 3] # Holiday Cinema, Ambient, Future Bass, Felt Piano
			elif _flight_mix > 0.5:
				pool = [6, 0, 7, 1] # Future Bass, Indie Chill, Synth-Pop, Holiday Cinema
			var next_idx := pool[_cur_song % pool.size()]
			if next_idx == _cur_song:
				next_idx = pool[(_cur_song + 1 + int(absf(_fast_noise()) * 3.0)) % pool.size()]
			_cur_song = next_idx

	var song: Dictionary = _songs[_cur_song]
	var style: String = str(song["style"])
	var chords: Array = song["chords"]
	var ch: Dictionary = chords[bar]
	var p_notes: Array = ch["p"]
	var beat_dur := 60.0 / maxf(_current_bpm, 40.0)
	var is_b_pass := (_loop_pass % 2 == 1)
	var bar_in_4 := bar % 4
	var phrase_arc := 0.88 if bar_in_4 == 0 else (1.00 if bar_in_4 == 1 else (1.14 if bar_in_4 == 2 else 0.94))
	var human_jit := absf(_fast_noise()) * 0.007
	var swing_d := 0.048 * beat_dur if (sub % 2 == 1 and style == "lofi") else 0.0
	var drums_on := (_env_swim < 0.5) and (style != "ambient") and (style != "felt_piano")

	if sub == 0:
		_apply_chord(bar)

	# 1. MODERN DRUM KIT (deep warm 808 kick, soft stereo layered clap/snare, airy shaker)
	#    Kicks trigger silky SIDECHAIN ducking on the lush chord pad!
	if drums_on:
		var kick_hit := false
		var kick_amp := 0.28 * phrase_arc
		if style == "indie_chill":
			kick_hit = (sub == 0 or sub == 3 or sub == 4)
			if sub == 3: kick_amp *= 0.62
		elif style == "lofi":
			kick_hit = (sub == 0 or sub == 5)
			if sub == 5: kick_amp *= 0.72
		elif style == "future_bass":
			kick_hit = (sub == 0 or sub == 5 or (sub == 6 and is_b_pass))
			kick_amp = 0.30 * phrase_arc
		elif style == "synth_pop":
			kick_hit = (sub == 0 or sub == 2 or sub == 4 or sub == 6)
			kick_amp = 0.26 * phrase_arc
		elif style == "acoustic_indie":
			kick_hit = (sub == 0 or sub == 4)
			kick_amp = 0.20 * phrase_arc
		elif style == "holiday_cinema":
			kick_hit = (sub == 0)
			kick_amp = 0.16 * phrase_arc

		if kick_hit:
			_spawn_perc("kick", kick_amp, 0.0, swing_d, 0.98 + 0.04 * absf(_fast_noise()))
			_sidechain = clampf(1.0 - _sidechain_depth * (0.95 if sub == 0 else 0.65), 0.18, 1.0)

		# Silky wide clap / modern soft snare on backbeats (beats 2 & 4)
		if (sub == 2 or sub == 6) and style != "holiday_cinema" and style != "synth_pop":
			_spawn_perc("clap", (0.14 if style == "lofi" else 0.16) * phrase_arc, 0.0, swing_d + 0.004, 0.96 + 0.08 * absf(_fast_noise()))
		elif style == "synth_pop" and (sub == 2 or sub == 6):
			_spawn_perc("clap", 0.19 * phrase_arc, 0.0, 0.0, 0.99)

		# Soft airy 8th-note shaker/hi-hat pulse (never harsh!)
		if sub % 2 == 1 and style != "holiday_cinema":
			_spawn_perc("shaker", 0.052 if style == "lofi" else 0.068, 0.24 if sub == 1 or sub == 5 else -0.24, swing_d + human_jit, 0.94 + 0.12 * absf(_fast_noise()))
		elif style == "holiday_cinema" and mix_holiday > 0.2 and (sub == 0 or sub == 4):
			_spawn_perc("shaker", 0.042 * minf(mix_holiday, 1.2), 0.32 if sub == 0 else -0.32, human_jit, 1.12)

	# 2. WARM MODERN KEYS / CHORD TEXTURES (never harsh!)
	if sub == 0:
		if style == "felt_piano" or style == "holiday_cinema":
			_spawn_chord_roll("felt_piano", p_notes, beat_dur * 3.8, 0.062 * phrase_arc, 0.048, 0.64)
		elif style == "lofi":
			_spawn_chord_roll("epiano", p_notes, beat_dur * 3.8, 0.068 * phrase_arc, 0.032, 0.66)
		elif style == "acoustic_indie":
			_spawn_chord_roll("warm_pluck", p_notes, beat_dur * 2.8, 0.058 * phrase_arc, 0.028, 0.68)
	elif sub == 4 and (style == "felt_piano" or style == "acoustic_indie"):
		var arp_hi := int(p_notes[mini(2, p_notes.size() - 1)]) + 12
		_spawn_note("felt_piano" if style == "felt_piano" else "warm_pluck", arp_hi, beat_dur * 2.4, 0.052 * phrase_arc, 0.26, human_jit, 0.56)

	# Subtle gentle modern vocal-chop/bell arpeggio on B-pass in Future Bass / Indie Chill
	if is_b_pass and (style == "future_bass" or style == "indie_chill") and (sub == 2 or sub == 6):
		var an := int(p_notes[(sub / 2) % p_notes.size()]) + 12
		_spawn_note("warm_pluck", an, beat_dur * 1.4, 0.048 * phrase_arc, 0.34 if sub == 2 else -0.34, human_jit, 0.62)

	# 3. SOARING MODERN LEAD MELODY (ultra-smooth, warm, zero bleepiness!)
	var mn := int((song["mel"] as Array)[s8])
	if mn >= 0:
		var hold_steps := 1
		while (s8 + hold_steps) < 64 and int((song["mel"] as Array)[s8 + hold_steps]) < 0 and hold_steps < 7:
			hold_steps += 1
		var note_len := beat_dur * clampf(float(hold_steps) * 0.72 + 0.45, 0.90, 3.60)
		var lead_kind := "felt_piano"
		var lead_amp := 0.145 * phrase_arc
		match style:
			"indie_chill":
				lead_kind = "warm_pluck" if not _flight_mix > 0.5 else "air_lead"
				lead_amp = 0.135 * phrase_arc
			"holiday_cinema":
				lead_kind = "felt_piano"
				lead_amp = 0.150 * phrase_arc
			"ambient":
				lead_kind = "air_lead"
				lead_amp = 0.125 * phrase_arc
			"felt_piano":
				lead_kind = "felt_piano"
				lead_amp = 0.160 * phrase_arc
			"lofi":
				lead_kind = "epiano"
				lead_amp = 0.145 * phrase_arc
			"acoustic_indie":
				lead_kind = "warm_pluck"
				lead_amp = 0.135 * phrase_arc
			"future_bass":
				lead_kind = "air_lead"
				lead_amp = 0.135 * phrase_arc
			"synth_pop":
				lead_kind = "air_lead"
				lead_amp = 0.132 * phrase_arc
		var key_pan := clampf((float(mn) - 67.0) / 32.0, -0.32, 0.32)
		_spawn_note(lead_kind, mn, note_len, lead_amp * clampf(maxf(mix_cute, 0.65), 0.5, 1.2), key_pan, swing_d + human_jit, 0.78)
		# Soft lush octave bloom underneath on emotional peak notes (never piercing!)
		if is_b_pass and bar == 4 and sub == 0:
			_spawn_note("air_lead", mn - 12, note_len * 1.1, lead_amp * 0.48, -key_pan * 0.6, swing_d + 0.02, 0.62)


func _process(delta: float) -> void:
	if _playback == null or music_volume <= 0.005:
		return
	var frames := _playback.get_frames_available()
	if frames <= 0:
		return

	var dt := _dt
	var bps := _current_bpm / 60.0
	var style: String = str(_songs[_cur_song]["style"]) if not _songs.is_empty() else "indie_chill"
	var is_wide_synth := (style == "future_bass" or style == "indie_chill" or style == "synth_pop" or style == "ambient")
	var pad_gain := 0.095 if is_wide_synth else (0.068 if style == "holiday_cinema" or style == "lofi" else 0.052)
	var sub_gain := 0.165 if is_wide_synth or style == "lofi" else 0.115
	var rev_wet := lerpf(0.30, 0.48, clampf(_env_night * 0.50 + _flight_mix * 0.42 + (0.25 if style == "ambient" else 0.0), 0.0, 1.0))
	var sc_release := exp(-dt * (5.2 if style == "synth_pop" or style == "future_bass" else 3.8))

	for _i in range(frames):
		_beat_pos += bps * dt
		var cs := int(floor(_beat_pos * 2.0))
		if cs != _step_idx:
			_step_idx = cs
			_trigger_step(_step_idx)

		# Smooth silky sidechain pump envelope returning gently toward 1.0
		_sidechain = 1.0 - (1.0 - _sidechain) * sc_release

		# Slow breathing resonant low-pass filter sweep across the lush 4-voice Juno chord pad!
		_pad_t += dt
		var lfo := 0.5 + 0.5 * sin(_pad_t * 0.24)
		var base_cut := lerpf(0.036, 0.145, lfo * (0.45 + 0.55 * _sidechain))
		if style == "lofi" or style == "felt_piano":
			base_cut *= 0.62
		elif style == "future_bass" or style == "synth_pop":
			base_cut *= 1.35

		var pl_sum := 0.0
		var pr_sum := 0.0
		for p in range(4):
			_pad_freqs[p] += (_pad_targets[p] - _pad_freqs[p]) * 0.0007
			var f: float = _pad_freqs[p]
			var det := 0.9968 if (p % 2 == 0) else 1.0032
			var a: float = _pad_ph_l[p] + f * det * TAU * dt
			var b: float = _pad_ph_r[p] + f * (2.0 - det) * TAU * dt
			if a > TAU: a -= TAU
			if b > TAU: b -= TAU
			_pad_ph_l[p] = a
			_pad_ph_r[p] = b
			# Band-limited warm Juno-style additive saw (harmonics 1..4 only -> ZERO Game Boy aliasing!)
			pl_sum += sin(a) * 0.56 + sin(a * 2.0) * 0.26 + sin(a * 3.0) * 0.13 + sin(a * 4.0) * 0.06
			pr_sum += sin(b) * 0.56 + sin(b * 2.0) * 0.26 + sin(b * 3.0) * 0.13 + sin(b * 4.0) * 0.06

		# Two-pole warm analog ladder low-pass filter!
		_pad_lp_l += (pl_sum - _pad_lp_l) * base_cut
		_pad_lp_l2 += (_pad_lp_l - _pad_lp_l2) * base_cut
		_pad_lp_r += (pr_sum - _pad_lp_r) * base_cut
		_pad_lp_r2 += (_pad_lp_r - _pad_lp_r2) * base_cut

		var pad_l := _pad_lp_l2 * pad_gain * _sidechain
		var pad_r := _pad_lp_r2 * pad_gain * _sidechain

		# Deep silky analog sub-bass anchoring the entire modern mix
		_sub_freq += (_sub_target - _sub_freq) * 0.0008
		_sub_ph += _sub_freq * TAU * dt
		if _sub_ph > TAU: _sub_ph -= TAU
		_sub_env = maxf(_sub_env * exp(-dt * 0.45), 0.55)
		var sub_sig := _soft_warm(sin(_sub_ph) * 0.88 + sin(_sub_ph * 2.0) * 0.18, 1.15) * sub_gain * _sub_env * (0.45 + 0.55 * _sidechain)

		var dry_l := pad_l + sub_sig
		var dry_r := pad_r + sub_sig
		var rev_l := pad_l * 0.85
		var rev_r := pad_r * 0.85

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
			var vel: float = float(v.get("vel", 0.80))
			var ph: float = float(v["ph"])
			var sig := 0.0
			var sr := 0.65

			if kind == "felt_piano":
				# Intimate ultra-warm felt piano (soft low-passed harmonics, dreamy decay — ZERO bleepiness!)
				var ph2: float = float(v["ph2"])
				ph += f * 0.9988 * TAU * dt
				ph2 += f * 1.0012 * TAU * dt
				v["ph2"] = ph2
				var raw := sin(ph) * 0.62 + sin(ph2) * 0.38 + sin(ph * 2.0) * 0.16 * vel * exp(-t * 5.2)
				var st: float = float(v["st"]) + (raw - float(v["st"])) * clampf(0.11 + 0.14 * vel * exp(-t * 3.0), 0.06, 0.28)
				v["st"] = st
				sig = st * minf(age / 0.022, 1.0) * exp(-t * 2.2) * (1.0 - smoothstep(0.84, 1.0, t)) * amp
				sr = 0.78
			elif kind == "epiano":
				# Warm modern Rhodes / lo-fi electric keys with silky stereo tremolo
				ph += f * TAU * dt
				var trem := 0.88 + 0.12 * sin(age * 3.6 * TAU)
				var raw := sin(ph) * 0.86 + sin(ph * 2.0) * 0.16 * exp(-t * 4.5) + sin(ph * 3.0) * 0.04 * exp(-t * 9.0)
				var st: float = float(v["st"]) + (raw - float(v["st"])) * 0.18
				v["st"] = st
				sig = st * trem * minf(age / 0.016, 1.0) * exp(-t * 2.1) * amp
				sr = 0.72
			elif kind == "warm_pluck":
				# Lush modern chill/indie soft filtered pluck (band-limited, velvety attack!)
				var ph2: float = float(v["ph2"])
				ph += f * 0.997 * TAU * dt
				ph2 += f * 1.003 * TAU * dt
				v["ph2"] = ph2
				var raw := (sin(ph) + sin(ph2)) * 0.44 + sin(ph * 2.0) * 0.20 * exp(-t * 4.8) + sin(ph * 3.0) * 0.08 * exp(-t * 7.5)
				var st: float = float(v["st"]) + (raw - float(v["st"])) * clampf(0.09 + 0.22 * exp(-t * 4.2), 0.06, 0.34)
				v["st"] = st
				sig = st * minf(age / 0.014, 1.0) * exp(-t * 2.5) * amp
				sr = 0.80
			elif kind == "air_lead":
				# Soaring velvety modern vocal/analog lead (zero harshness, rich warm swell!)
				var vib := 1.0 + sin(age * 4.8 * TAU) * 0.0040 * smoothstep(0.14, 0.48, t)
				var ph2: float = float(v["ph2"])
				ph += f * vib * 0.9972 * TAU * dt
				ph2 += f * vib * 1.0028 * TAU * dt
				v["ph2"] = ph2
				var raw := (sin(ph) + sin(ph2)) * 0.42 + sin(ph * 2.0) * 0.18 + sin(ph * 3.0) * 0.05
				var st: float = float(v["st"]) + (raw - float(v["st"])) * 0.14
				v["st"] = st
				var env := sin(minf(t * 3.2, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.68, 1.0, t))
				sig = st * env * amp * (0.65 + 0.35 * _sidechain)
				sr = 0.88
			elif kind == "kick":
				# Deep modern punchy rounded 808/chill-electronic kick
				ph += (44.0 + 112.0 * exp(-age * 34.0)) * TAU * dt
				sig = _soft_warm(sin(ph) * exp(-age * 11.5), 1.35) * amp
				sr = 0.04
			elif kind == "clap":
				# Silky diffused modern clap / soft snare puff
				var n := _fast_noise()
				var lp: float = float(v["st"]) + (n - float(v["st"])) * 0.24
				var bp: float = lp - float(v["st2"])
				v["st"] = lp
				v["st2"] += bp * 0.08
				var snap := (1.0 if (age < 0.014 or (age > 0.018 and age < 0.028)) else 0.72)
				sig = bp * exp(-age * 14.5) * snap * amp * 1.45
				sr = 0.58
			elif kind == "shaker":
				# Ultra-soft warm airy shaker/hat (never sharp or metallic!)
				var n := _fast_noise()
				var lp: float = float(v["st"]) + (n - float(v["st"])) * 0.42
				v["st"] = lp
				sig = (n - lp) * sin(minf(t * 4.5, 1.0) * PI * 0.5) * exp(-t * 6.5) * amp
				sr = 0.28

			v["ph"] = ph
			v["age"] = age
			var pl: float = float(v["pl"])
			var pr: float = float(v["pr"])
			dry_l += sig * pl
			dry_r += sig * pr
			rev_l += sig * pl * sr
			rev_r += sig * pr * sr
			j -= 1

		# Lush deep diffused concert-hall reverb (smoothly low-passed so zero metallic Game Boy ring!)
		var cl1 := _c_l1[_c_i_l1]; _c_lp_l1 += (cl1 - _c_lp_l1) * 0.24
		var cl2 := _c_l2[_c_i_l2]; _c_lp_l2 += (cl2 - _c_lp_l2) * 0.20
		var cr1 := _c_r1[_c_i_r1]; _c_lp_r1 += (cr1 - _c_lp_r1) * 0.24
		var cr2 := _c_r2[_c_i_r2]; _c_lp_r2 += (cr2 - _c_lp_r2) * 0.20
		var c_fb := 0.58 if style == "ambient" else 0.52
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
		_dly_lp_l += (tl - _dly_lp_l) * 0.22
		_dly_lp_r += (tr - _dly_lp_r) * 0.22
		_dly_l[_dly_idx_l] = clampf(hall_l + _dly_lp_r * 0.34, -1.0, 1.0)
		_dly_r[_dly_idx_r] = clampf(hall_r + _dly_lp_l * 0.34, -1.0, 1.0)
		_dly_idx_l = (_dly_idx_l + 1) % _dly_len_l
		_dly_idx_r = (_dly_idx_r + 1) % _dly_len_r

		var mix_l := dry_l + (hall_l * 0.65 + _dly_lp_l * 0.35) * rev_wet
		var mix_r := dry_r + (hall_r * 0.65 + _dly_lp_r * 0.35) * rev_wet

		# Subtle DC blocker + silky warm tape mastering low-pass (removes any digital brittleness!)
		var dl_y := mix_l - _dc_x_l + 0.996 * _dc_y_l
		_dc_x_l = mix_l; _dc_y_l = dl_y
		var dr_y := mix_r - _dc_x_r + 0.996 * _dc_y_r
		_dc_x_r = mix_r; _dc_y_r = dr_y

		_bus_lp_l += (dl_y - _bus_lp_l) * 0.42
		_bus_lp_r += (dr_y - _bus_lp_r) * 0.42

		var ol := clampf(_bus_lp_l * 1.18 / (1.0 + absf(_bus_lp_l) * 0.52), -0.84, 0.84)
		var or_ := clampf(_bus_lp_r * 1.18 / (1.0 + absf(_bus_lp_r) * 0.52), -0.84, 0.84)
		_playback.push_frame(Vector2(ol, or_))

	if _pad_t > 10000.0:
		_pad_t -= 10000.0
	if _beat_pos > 16384.0:
		_beat_pos -= 16384.0
