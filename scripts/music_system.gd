class_name MusicSystem
extends Node

@export_range(0.0, 1.0) var music_volume: float = 0.60
@export_range(0.0, 1.5) var rock_drive: float = 0.95 # Overall liveliness multiplier

# Live Start-Menu genre mixer (blend any combo from pure cozy lullaby to Castlevania Holiday Metal!)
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
var _key_transpose: int = 0 # Seed-driven gentle key shift (-3..+4 semitones)
var _seed_bpm_offset: float = 0.0

# Core interactive blends
var _target_arctic: float = 0.0
var _arctic_mix: float = 0.0
var _target_flight: float = 0.0
var _flight_mix: float = 0.0
var _was_airborne_music: bool = false
var _air_time: float = 0.0

# Playful liveliness envelope (0 = calm cozy -> 1 = upbeat adventure groove!)
var _energy_mix: float = 0.42
var _target_energy: float = 0.42
var _kick_duck: float = 0.0

# Smooth real-time environmental telemetry
var _env_night: float = 0.0
var _env_rain: float = 0.0
var _env_snow: float = 0.0
var _env_storm: float = 0.0
var _env_alt: float = 0.0
var _env_shore: float = 0.0
var _env_swim: float = 0.0
var _env_gale: float = 0.0
var _env_deliver: float = 0.0
var _target_env: Dictionary = {
	"night": 0.0, "rain": 0.0, "snow": 0.0, "storm": 0.0,
	"alt": 0.0, "shore": 0.0, "swim": 0.0, "gale": 0.0, "deliver": 0.0,
}
var _was_gale_burst: bool = false

# EMA-smoothed speed -> comfortable, upbeat tempo (94..122 BPM!)
var _ema_speed: float = 0.0
var _current_bpm: float = 100.0
var _beat_pos: float = 0.0
var _step_idx: int = -1
var _cur_bar: int = 0
var _cur_section: int = 0 # Progresses gently 0 -> 1 -> 2 -> 3 (Motif -> Answer -> Sparkle -> Bloom)
var _cur_movement: int = 0
var _bars_in_movement: int = 0

# Warm breathing stereo string/flute pad
var _pad_freqs: Array[float] = [220.0, 329.63, 369.99]
var _pad_targets: Array[float] = [220.0, 329.63, 369.99]
var _pad_phases_l: Array[float] = [0.0, 0.0, 0.0]
var _pad_phases_r: Array[float] = [0.0, 0.0, 0.0]
var _pad_lp_l: float = 0.0
var _pad_lp_r: float = 0.0
var _pad_lfo_t: float = 0.0

var _voices: Array[Dictionary] = []
const MAX_VOICES: int = 22

# Cozy dreamy stereo ping-pong hall delay/reverb
var _dly_l: PackedFloat32Array = PackedFloat32Array()
var _dly_r: PackedFloat32Array = PackedFloat32Array()
var _dly_len_l: int = 4409 # ~200 ms lush dreamy echo
var _dly_len_r: int = 5987 # ~271 ms
var _dly_idx_l: int = 0
var _dly_idx_r: int = 0
var _dly_lp_l: float = 0.0
var _dly_lp_r: float = 0.0

const MOVEMENT_NAMES: Array[String] = [
	"Sunlit Meadow",
	"Snow Globe",
	"Cloud Drift",
	"Starlight Wish",
]

const SECTION_NAMES: Array[String] = ["I", "II", "III", "IV"]
const KEY_NAMES: Array[String] = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]

# 4 warm, cute, whimsical chord suites (strictly cozy D Major / G Lydian / gentle Bm!)
const BASE_MOVEMENTS: Array[Dictionary] = [
	# 0: Sunlit Meadow (bright Ghibli pastoral joy)
	{
		"is_minor": false,
		"chords": [
			{"bass": 50, "pad": [57, 62, 66], "arp": [62, 66, 69, 74, 76]}, # Dmaj9
			{"bass": 47, "pad": [54, 59, 62], "arp": [59, 62, 66, 69, 74]}, # Bm7
			{"bass": 43, "pad": [50, 55, 59], "arp": [55, 59, 62, 66, 71]}, # Gmaj7
			{"bass": 45, "pad": [52, 57, 62], "arp": [57, 62, 64, 69, 73]}, # A6sus4 -> A
			{"bass": 50, "pad": [57, 64, 66], "arp": [62, 66, 69, 74, 78]}, # Dmaj9
			{"bass": 42, "pad": [49, 54, 57], "arp": [54, 57, 61, 64, 69]}, # F#m7
			{"bass": 43, "pad": [50, 54, 59], "arp": [55, 59, 62, 66, 71]}, # Gmaj7
			{"bass": 40, "pad": [52, 55, 59], "arp": [52, 55, 59, 64, 73]}, # Em9 -> A
		],
	},
	# 1: Snow Globe (adorable twinkling Christmas music-box waltz feel)
	{
		"is_minor": false,
		"chords": [
			{"bass": 43, "pad": [54, 59, 62], "arp": [55, 59, 62, 66, 71]}, # Gmaj7
			{"bass": 50, "pad": [57, 62, 66], "arp": [62, 66, 69, 74, 76]}, # Dmaj9
			{"bass": 40, "pad": [52, 55, 59], "arp": [52, 55, 59, 62, 66]}, # Em7
			{"bass": 45, "pad": [52, 57, 61], "arp": [57, 61, 64, 69, 73]}, # A
			{"bass": 43, "pad": [54, 59, 62], "arp": [55, 59, 62, 66, 74]}, # Gmaj7
			{"bass": 47, "pad": [54, 59, 62], "arp": [59, 62, 66, 69, 73]}, # Bm7
			{"bass": 43, "pad": [50, 55, 59], "arp": [55, 59, 62, 66, 71]}, # Gmaj7
			{"bass": 45, "pad": [52, 57, 61], "arp": [57, 62, 64, 69, 76]}, # A6sus4
		],
	},
	# 2: Cloud Drift (airy open-sky gliding wonder)
	{
		"is_minor": false,
		"chords": [
			{"bass": 50, "pad": [57, 64, 66], "arp": [62, 66, 69, 74, 76]}, # Dmaj9
			{"bass": 49, "pad": [57, 61, 64], "arp": [61, 64, 69, 73, 76]}, # A/C#
			{"bass": 47, "pad": [54, 59, 62], "arp": [59, 62, 66, 69, 74]}, # Bm7
			{"bass": 43, "pad": [50, 55, 59], "arp": [55, 59, 62, 66, 71]}, # Gmaj7
			{"bass": 42, "pad": [50, 57, 62], "arp": [54, 57, 62, 66, 69]}, # D/F#
			{"bass": 43, "pad": [50, 54, 59], "arp": [55, 59, 62, 66, 73]}, # Gmaj9#11
			{"bass": 40, "pad": [52, 55, 59], "arp": [52, 55, 59, 62, 69]}, # Em7
			{"bass": 45, "pad": [52, 57, 64], "arp": [57, 61, 64, 69, 74]}, # Asus4 -> A
		],
	},
	# 3: Starlight Wish (tender dreamy aurora lullaby in gentle B natural minor)
	{
		"is_minor": true,
		"chords": [
			{"bass": 47, "pad": [54, 59, 62], "arp": [59, 62, 66, 69, 73]}, # Bm7
			{"bass": 43, "pad": [50, 55, 59], "arp": [55, 59, 62, 66, 71]}, # Gmaj7
			{"bass": 50, "pad": [57, 62, 66], "arp": [62, 66, 69, 73, 76]}, # Dmaj9
			{"bass": 45, "pad": [52, 57, 61], "arp": [57, 61, 64, 69, 73]}, # A
			{"bass": 47, "pad": [54, 59, 62], "arp": [59, 62, 66, 73, 74]}, # Bm9
			{"bass": 43, "pad": [50, 54, 59], "arp": [55, 59, 62, 66, 71]}, # Gmaj7
			{"bass": 40, "pad": [52, 55, 59], "arp": [52, 55, 59, 62, 66]}, # Em7
			{"bass": 45, "pad": [52, 57, 62], "arp": [57, 62, 64, 69, 73]}, # A6sus4
		],
	},
]

var _seed_suites: Array[Dictionary] = []
var _movement_order: Array[int] = [0, 1, 2, 3]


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

	var key_choices := [-3, -2, -1, 0, 1, 2, 3, 4]
	_key_transpose = key_choices[rng.randi() % key_choices.size()]
	_seed_bpm_offset = rng.randf_range(-4.0, 5.0)

	_movement_order = [0, 1, 2, 3]
	for i in range(_movement_order.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp := _movement_order[i]
		_movement_order[i] = _movement_order[j]
		_movement_order[j] = tmp
	_cur_movement = _movement_order[0]
	_cur_section = 0
	_bars_in_movement = 0

	_seed_suites.clear()
	for m_idx in range(BASE_MOVEMENTS.size()):
		var base_mv: Dictionary = BASE_MOVEMENTS[m_idx]
		var base_chords: Array = base_mv["chords"]
		var t_chords: Array[Dictionary] = []
		for ch: Dictionary in base_chords:
			var t_pad: Array[int] = []
			for n: int in (ch["pad"] as Array):
				t_pad.append(n + _key_transpose)
			var t_arp: Array[int] = []
			for n: int in (ch["arp"] as Array):
				t_arp.append(n + _key_transpose)
			t_chords.append({
				"bass": int(ch["bass"]) + _key_transpose,
				"pad": t_pad,
				"arp": t_arp,
			})

		var meadow_vars: Array[Array] = []
		var arctic_vars: Array[Array] = []
		var flight_vars: Array[Array] = []
		var kalimba_vars: Array[Array] = []

		for sec in range(4):
			meadow_vars.append(_compose_cute_phrase(rng, t_chords, "meadow", sec))
			arctic_vars.append(_compose_cute_phrase(rng, t_chords, "arctic", sec))
			flight_vars.append(_compose_cute_phrase(rng, t_chords, "flight", sec))
			kalimba_vars.append(_compose_cute_phrase(rng, t_chords, "kalimba", sec))

		_seed_suites.append({
			"chords": t_chords,
			"is_minor": bool(base_mv["is_minor"]),
			"meadow": meadow_vars,
			"arctic": arctic_vars,
			"flight": flight_vars,
			"kalimba": kalimba_vars,
		})

	_apply_bar_chord(0)
	for i in range(3):
		_pad_freqs[i] = _pad_targets[i]


func _compose_cute_phrase(rng: RandomNumberGenerator, chords: Array[Dictionary], layer: String, sec: int) -> Array[int]:
	# Composes singable, heartwarming pentatonic-leaning melodies with gentle breathing room
	# across 4 evolving sections (I -> II -> III -> IV) unique to each world seed!
	var out: Array[int] = []
	out.resize(64)
	out.fill(-1)

	var base_pcs: Array[int] = [1, 2, 4, 6, 7, 9, 11] # Warm D major / B natural minor
	var t_scale: Array[int] = []
	for pc: int in base_pcs:
		t_scale.append(posmod(pc + _key_transpose, 12))

	var base_oct := 12 if layer == "arctic" else 0
	var prev_note := int((chords[0]["arp"] as Array)[2]) + base_oct

	# Create a charming repeatable 2-bar motif rhythm so melodies feel genuinely catchy & cozy!
	var motif_slots: Array[int] = [0, 2, 4, 6]
	if rng.randf() < 0.5:
		motif_slots = [0, 3, 4, 6]
	if layer == "flight":
		if sec < 2:
			motif_slots = [0, 3, 5]
		else:
			motif_slots = [0, 2, 4, 6]
	elif layer == "kalimba":
		motif_slots = [1, 3, 5, 7] # Playful off-beat sparkle bounce!

	for bar in range(8):
		var arp: Array = chords[bar]["arp"]
		var c_root := int(arp[0]) + base_oct
		var c_3rd := int(arp[1]) + base_oct
		var c_5th := int(arp[2]) + base_oct
		var c_top := int(arp[4]) + base_oct

		var extra_chance := 0.16 + float(sec) * 0.08
		if layer == "flight":
			extra_chance = 0.10 + float(sec) * 0.06

		for sub in range(8):
			var s8 := bar * 8 + sub
			var on_motif := motif_slots.has(sub)
			if not on_motif and rng.randf() > extra_chance:
				continue

			var note := c_root
			if sub == 0:
				var anchors := [c_root, c_3rd, c_5th, c_3rd]
				note = anchors[(bar + sec) % anchors.size()]
			elif sub == 4:
				note = c_5th if (prev_note < c_5th) else c_3rd
			elif layer == "kalimba":
				note = int(arp[(sub + bar + sec) % arp.size()]) + (12 if sec >= 2 else 0)
			elif rng.randf() < 0.62:
				var step_dir := 1 if (sec == 1 or (bar % 2 == 0 and prev_note < c_top)) else -1
				note = _step_in_scale(prev_note, step_dir, t_scale)
			else:
				note = int(arp[(sub + sec) % arp.size()]) + base_oct

			var min_n := 60 + _key_transpose
			var max_n := 81 + _key_transpose
			if layer == "arctic":
				min_n = 71 + _key_transpose
				max_n = 88 + _key_transpose
			elif layer == "flight":
				min_n = 66 + _key_transpose
				max_n = 84 + _key_transpose
			elif layer == "kalimba":
				min_n = 64 + _key_transpose
				max_n = 84 + _key_transpose

			while note < min_n:
				note += 12
			while note > max_n:
				note -= 12

			out[s8] = note
			prev_note = note

		# Gentle restful breath at the end of bar 3 and bar 7
		if (bar == 3 or bar == 7) and layer != "kalimba":
			out[bar * 8 + 6] = -1
			out[bar * 8 + 7] = -1

	return out


func _step_in_scale(midi: int, dir: int, scale_pcs: Array[int]) -> int:
	var n := midi + dir
	for _i in range(4):
		if scale_pcs.has(posmod(n, 12)):
			return n
		n += dir
	return midi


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


func update_state(north_progress: float, speed_ms: float, is_airborne_glide: bool, is_grounded: bool, is_swimming: bool, delta: float, is_action_boost: bool = false) -> void:
	_target_env["swim"] = 1.0 if is_swimming else 0.0

	var env_a := 1.0 - exp(-delta / 1.5)
	_env_night += (float(_target_env["night"]) - _env_night) * env_a
	_env_rain += (float(_target_env["rain"]) - _env_rain) * env_a
	_env_snow += (float(_target_env["snow"]) - _env_snow) * env_a
	_env_storm += (float(_target_env["storm"]) - _env_storm) * env_a
	_env_alt += (float(_target_env["alt"]) - _env_alt) * env_a
	_env_shore += (float(_target_env["shore"]) - _env_shore) * env_a
	_env_swim += (float(_target_env["swim"]) - _env_swim) * env_a
	_env_gale += (float(_target_env["gale"]) - _env_gale) * (1.0 - exp(-delta / 0.7))
	_env_deliver += (float(_target_env["deliver"]) - _env_deliver) * env_a

	# Soft shimmering wind-chime swell when catching the ocean updraft!
	var want_gale_burst := _env_gale > 0.45
	if want_gale_burst and not _was_gale_burst and music_volume > 0.01:
		_spawn_lift_glissando()
	_was_gale_burst = want_gale_burst

	_target_arctic = clampf(smoothstep(0.08, 0.86, north_progress) + _env_snow * 0.25 + _env_deliver * 0.14, 0.0, 1.0)

	if not is_grounded and not is_swimming:
		_air_time += delta
	else:
		_air_time = 0.0

	var want_flight := is_airborne_glide or (_air_time > 0.35)
	_target_flight = 1.0 if want_flight else 0.0

	if want_flight and not _was_airborne_music and music_volume > 0.01:
		_spawn_lift_glissando()
	_was_airborne_music = want_flight

	_arctic_mix += (_target_arctic - _arctic_mix) * (1.0 - exp(-delta / 2.4))
	var flight_tau := 0.88 if _target_flight > _flight_mix else 1.45
	_flight_mix += (_target_flight - _flight_mix) * (1.0 - exp(-delta / flight_tau))

	# Gentle two-stage EMA smoothing from speed -> breezy, cheerful tempo (78..118 BPM)
	var clamped_spd := clampf(speed_ms, 0.0, 32.0)
	_ema_speed += (clamped_spd - _ema_speed) * (1.0 - exp(-delta / 2.3))

	var raw_energy := clampf(_ema_speed / 12.5, 0.0, 1.0)
	if want_flight:
		raw_energy = maxf(raw_energy, 0.64)
	if is_action_boost:
		raw_energy = maxf(raw_energy, 0.72)
	raw_energy += _env_deliver * 0.18 + _env_gale * 0.14 + _env_storm * 0.12
	raw_energy -= _env_night * 0.10 + _env_swim * 0.18
	raw_energy = clampf(0.32 + raw_energy * 0.68, 0.18, 1.0)

	_target_energy = clampf(raw_energy * clampf(rock_drive, 0.0, 1.5), 0.0, 1.0)
	_energy_mix += (_target_energy - _energy_mix) * (1.0 - exp(-delta / 1.15))

	# Comfortable Goldilocks tempo band driven by user's Max BPM slider!
	var bpm_span := maxf(max_bpm - 96.0, 4.0)
	var target_bpm := 96.0 + clampf(_seed_bpm_offset, -2.0, 3.0) + clampf(_ema_speed / 24.0, 0.0, 1.0) * (bpm_span * 0.78)
	target_bpm += _flight_mix * 4.0 + _env_deliver * 2.5 + _env_gale * 2.5 + mix_metal * 4.5
	target_bpm -= _env_night * 2.5 + _env_swim * 3.0
	target_bpm = clampf(target_bpm, 94.0, max_bpm)

	_current_bpm += (target_bpm - _current_bpm) * (1.0 - exp(-delta / 1.25))


func _pick_next_movement() -> int:
	if _env_night > 0.65 and _cur_movement != 3:
		return 3 # Starlight Wish at night & under aurora!
	if _flight_mix > 0.55 and _cur_movement != 2:
		return 2 # Cloud Drift while soaring gently!
	if (_arctic_mix > 0.58 or _env_deliver > 0.45) and _cur_movement != 1:
		return 1 # Snow Globe in the festive Arctic & delivery run!
	var pos := _movement_order.find(_cur_movement)
	return _movement_order[(pos + 1) % _movement_order.size()]


func get_status_label() -> String:
	var is_min := (not _seed_suites.is_empty()) and bool(_seed_suites[_cur_movement]["is_minor"])
	var key_lbl := KEY_NAMES[posmod(2 + _key_transpose, 12)] if not is_min else (KEY_NAMES[posmod(11 + _key_transpose, 12)] + "m")
	var mv_lbl := MOVEMENT_NAMES[_cur_movement]
	var sec_lbl := SECTION_NAMES[_cur_section]
	return "♪ %s %s (%s) • %d BPM" % [mv_lbl, sec_lbl, key_lbl, int(round(_current_bpm))]


func _midi_to_hz(midi: int) -> float:
	return 440.0 * pow(2.0, (float(midi) - 69.0) / 12.0)


func _fast_noise() -> float:
	var x := _rng_state
	x ^= (x << 13) & 0xFFFFFFFF
	x ^= (x >> 17) & 0xFFFFFFFF
	x ^= (x << 5) & 0xFFFFFFFF
	_rng_state = x
	return float(x & 0xFFFF) / 32768.0 - 1.0


func _apply_bar_chord(bar_idx: int) -> void:
	if _seed_suites.is_empty():
		return
	var chords: Array = _seed_suites[_cur_movement]["chords"]
	var chord: Dictionary = chords[bar_idx % chords.size()]
	var pad_notes: Array = chord["pad"]
	for i in range(3):
		_pad_targets[i] = _midi_to_hz(int(pad_notes[i]))


func _add_voice(v: Dictionary) -> void:
	if _voices.size() >= MAX_VOICES:
		var drop_idx := 0
		var max_age := -1.0
		for i in range(_voices.size()):
			var age_frac := float(_voices[i]["age"]) / maxf(float(_voices[i]["dur"]), 0.01)
			if age_frac > max_age:
				max_age = age_frac
				drop_idx = i
		_voices.remove_at(drop_idx)
	_voices.append(v)


func _spawn_note(kind: String, midi: int, dur: float, amp: float, pan: float = 0.0, delay: float = 0.0) -> void:
	if amp <= 0.004 or midi < 0:
		return
	var pan_l := clampf(sqrt(0.5 * (1.0 - pan)), 0.0, 1.0)
	var pan_r := clampf(sqrt(0.5 * (1.0 + pan)), 0.0, 1.0)
	_add_voice({
		"kind": kind,
		"freq": _midi_to_hz(midi),
		"age": -delay,
		"dur": dur,
		"amp": amp,
		"pan_l": pan_l,
		"pan_r": pan_r,
		"phase": 0.0,
		"state": 0.0,
	})


func _spawn_soft_perc(kind: String, amp: float, pan: float = 0.0, pitch_mult: float = 1.0) -> void:
	if amp <= 0.004:
		return
	var pan_l := clampf(sqrt(0.5 * (1.0 - pan)), 0.0, 1.0)
	var pan_r := clampf(sqrt(0.5 * (1.0 + pan)), 0.0, 1.0)
	var dur := 0.14
	if kind == "softkick":
		dur = 0.19
	elif kind == "snare":
		dur = 0.17
	elif kind == "hihat":
		dur = 0.065
	elif kind == "crash":
		dur = 1.15
	elif kind == "tom":
		dur = 0.24
	_add_voice({
		"kind": kind,
		"freq": (3650.0 + absf(_fast_noise()) * 260.0) if kind == "sleigh" else (150.0 * pitch_mult),
		"age": 0.0,
		"dur": dur,
		"amp": amp,
		"pan_l": pan_l,
		"pan_r": pan_r,
		"phase": 0.0,
		"phase2": 0.0,
		"state": 0.0,
	})


func _soft_warm(x: float, drive: float) -> float:
	var d := x * drive
	return d / (1.0 + absf(d) * 0.75)


func _spawn_lift_glissando() -> void:
	if _seed_suites.is_empty():
		return
	var chords: Array = _seed_suites[_cur_movement]["chords"]
	var chord: Dictionary = chords[_cur_bar % chords.size()]
	var arp: Array = chord["arp"]
	for i in range(arp.size()):
		var note := int(arp[i]) + (12 if i >= 3 else 0)
		var kind := "celesta" if (_arctic_mix > 0.45 or _env_night > 0.55) else "harp"
		_spawn_note(kind, note, 1.55, 0.058, lerpf(-0.55, 0.55, float(i) / 4.0), float(i) * 0.068)


func _trigger_step(step: int) -> void:
	if _seed_suites.is_empty():
		return
	var s8 := step % 64
	var bar := int(s8 / 8)
	var sub := s8 % 8
	_cur_bar = bar

	if s8 == 0:
		_cur_section = (_cur_section + 1) % 4
		_bars_in_movement += 8
		var env_want := _pick_next_movement()
		if _bars_in_movement >= 16 or env_want != _cur_movement:
			_cur_movement = env_want
			_bars_in_movement = 0

	var mv: Dictionary = _seed_suites[_cur_movement]
	var chords: Array = mv["chords"]
	var chord: Dictionary = chords[bar]
	var arp: Array = chord["arp"]
	var bass_root := int(chord["bass"])
	var sec := _cur_section

	var ground_mix := 1.0 - _flight_mix
	var meadow_mix := (1.0 - _arctic_mix) * ground_mix
	var arctic_ground_mix := _arctic_mix * ground_mix
	var e := _energy_mix
	var beat_dur := 60.0 / maxf(_current_bpm, 40.0)

	# 1. Warm breathing pad chord + Gothic Pipe Organ + bouncy bassline
	var rock_amt := clampf(e * mix_rock + mix_metal * 0.35, 0.0, 1.5)
	if sub == 0:
		_apply_bar_chord(bar)
		if bar == 0 and rock_amt > 0.25:
			_spawn_soft_perc("crash", clampf(0.095 * rock_amt, 0.0, 0.16), 0.22)
		if mix_gothic > 0.06:
			var pnotes: Array = chord["pad"]
			var org_lvl := 0.062 * mix_gothic * (0.65 + e * 0.35)
			_spawn_note("organ", int(pnotes[0]), beat_dur * 3.8, org_lvl, -0.32)
			_spawn_note("organ", int(pnotes[2]), beat_dur * 3.6, org_lvl * 0.78, 0.32)
		if (_arctic_mix > 0.25 or _env_night > 0.62 or mix_gothic > 0.30) and maxf(mix_holiday, mix_gothic) > 0.05:
			var ch_lvl := maxf(_arctic_mix * mix_holiday, maxf(_env_night * 0.55 * mix_holiday, mix_gothic * 0.58))
			_spawn_note("chime_bell", bass_root + 24, beat_dur * 3.6, 0.052 * ch_lvl, 0.20 if (bar % 2 == 0) else -0.20)
	if rock_amt < 0.24:
		if sub == 0:
			_spawn_note("bass", bass_root, beat_dur * 3.1, 0.135, -0.05)
		elif sub == 4:
			_spawn_note("bass", bass_root + 7, beat_dur * 2.1, 0.092, 0.05)
	else:
		var b_acc := 1.12 if (sub == 0 or sub == 4) else (0.86 if sub % 2 == 0 else 0.68)
		var b_note := bass_root + (12 if (sub == 3 or sub == 7) else (7 if sub == 5 else 0))
		_spawn_note("rbass", b_note, beat_dur * 0.62, clampf(lerpf(0.088, 0.132, clampf(rock_amt, 0.0, 1.0)) * b_acc, 0.0, 0.16), 0.0)

	# 2. Upbeat rock drum groove + optional Metal double-kick thunder!
	if rock_amt > 0.18 and _env_swim < 0.55:
		var p_lvl := smoothstep(0.18, 0.90, rock_amt)
		var want_kick := (sub == 0) or (sub == 4 and rock_amt > 0.26) or (sub == 3 and rock_amt > 0.55)
		if mix_metal > 0.25 and (sub == 6 or sub == 7):
			want_kick = true
		if want_kick:
			var k_acc := 1.05 if sub == 0 else (0.90 if sub == 4 else 0.72)
			_spawn_soft_perc("softkick", clampf(0.20 * p_lvl * k_acc * (1.0 + mix_metal * 0.22), 0.0, 0.30), 0.0)
			_kick_duck = maxf(_kick_duck, 0.30 * p_lvl * k_acc)
			if mix_metal > 0.45 and (sub == 0 or sub == 3 or sub == 6):
				_spawn_soft_perc("softkick", 0.15 * mix_metal * p_lvl, 0.0) # Staggered punch flavor
		if rock_amt > 0.26 and (sub == 2 or sub == 6):
			_spawn_soft_perc("snare", clampf(0.125 * smoothstep(0.26, 0.85, rock_amt) * (1.0 + mix_metal * 0.22), 0.0, 0.19), 0.05)
		if rock_amt > 0.22:
			_spawn_soft_perc("hihat", 0.052 * p_lvl * (1.0 if sub % 2 == 0 else 0.64), 0.24 if sub % 2 == 0 else -0.20)
		if bar == 7 and rock_amt > 0.38 and sub >= (4 if mix_metal > 0.35 else 5):
			var idx := sub - 4
			var tp := [1.30, 1.15, 0.98, 0.82]
			_spawn_soft_perc("tom", clampf(0.12 * p_lvl * (1.0 + mix_metal * 0.2), 0.0, 0.18), lerpf(-0.40, 0.40, float(idx) / 3.0), tp[clampi(idx, 0, 3)])

	# 3. Rhythm guitar power chords (clean-crunch Rock -> palm-muted Metal chugs!)
	if rock_amt > 0.26:
		var g_lvl := smoothstep(0.26, 0.95, rock_amt)
		if sub == 0 or sub == 4:
			var g_kind := "eguitar_hi" if mix_metal > 0.48 else "eguitar"
			_spawn_note(g_kind, bass_root + 12, beat_dur * 1.9, clampf(0.068 * g_lvl * (1.0 + mix_metal * 0.25), 0.0, 0.11), -0.52 if sub == 0 else 0.52)
			_spawn_note(g_kind, bass_root + 19, beat_dur * 1.75, clampf(0.048 * g_lvl * (1.0 + mix_metal * 0.25), 0.0, 0.085), 0.52 if sub == 0 else -0.52)
		elif (sub == 2 or sub == 6 or (sub == 3 and rock_amt > 0.58) or (mix_metal > 0.35)):
			var chug_kind := "eguitar_hi" if mix_metal > 0.35 else "eguitar"
			_spawn_note(chug_kind, bass_root + 12, beat_dur * (0.42 if mix_metal > 0.35 else 0.58), clampf(0.046 * g_lvl * (1.0 + mix_metal * 0.22), 0.0, 0.075), -0.44 if sub % 2 == 0 else 0.44)

	# 3b. Castlevania baroque Harpsichord sweeping arpeggios when Gothic slider is up!
	if mix_gothic > 0.06:
		var h_arp := int(arp[(sub + bar) % arp.size()])
		_spawn_note("harpsi", h_arp + (12 if sub % 2 == 1 else 0), beat_dur * 0.52, clampf(0.062 * mix_gothic, 0.0, 0.095), -0.48 if sub % 2 == 0 else 0.48)
		if mix_gothic > 0.55:
			_spawn_note("harpsi", int(arp[4]) + 12, beat_dur * 0.40, clampf(0.042 * mix_gothic, 0.0, 0.068), 0.48 if sub % 2 == 0 else -0.48, beat_dur * 0.25)

	# 4. Gentle airy harp / celesta accompaniment (controlled by Cute & Holiday sliders!)
	var arp_midi := int(arp[(sub + bar) % arp.size()])
	var arp_pan := -0.42 if (sub % 2 == 0) else 0.42
	if _flight_mix > 0.10 and mix_cute > 0.05:
		var sky_note := arp_midi + (12 if (sub == 3 or sub == 7) else 0)
		var sky_kind := "celesta" if (_arctic_mix > 0.50 or _env_snow > 0.35) else "harp"
		_spawn_note(sky_kind, sky_note, beat_dur * 1.75, 0.058 * _flight_mix * mix_cute, arp_pan)
	if ground_mix > 0.15 and (sub % 2 == 0) and mix_cute > 0.05:
		var g_kind := "celesta" if (_arctic_mix > 0.48 or _env_night > 0.62) else "harp"
		var g_note := arp_midi + (12 if (_arctic_mix > 0.52 or _env_snow > 0.30) else 0)
		_spawn_note(g_kind, g_note, beat_dur * 2.0, 0.056 * ground_mix * mix_cute, arp_pan * 0.85)
	if (_env_shore > 0.32 or _env_swim > 0.20) and (sub == 1 or sub == 5) and mix_cute > 0.05:
		_spawn_note("harp", arp_midi + 12, beat_dur * 1.9, 0.044 * maxf(_env_shore * 0.72, _env_swim) * mix_cute, -arp_pan)
	if (_env_night > 0.55 or _env_snow > 0.40) and (sub == 3 or sub == 7) and maxf(mix_cute, mix_holiday) > 0.05:
		_spawn_note("celesta", arp_midi + 24, beat_dur * 2.3, 0.034 * maxf(_env_night * 0.68, _env_snow * 0.72) * maxf(mix_cute, mix_holiday * 0.8), 0.55 if sub == 3 else -0.55)

	# 5. Cute playful wooden kalimba bounce
	var k_note := int(((mv["kalimba"] as Array)[sec] as Array)[s8])
	if k_note >= 0 and e > 0.32 and mix_cute > 0.06:
		var k_lvl := smoothstep(0.32, 0.85, e) * (0.75 + _env_deliver * 0.35) * mix_cute
		_spawn_note("kalimba", k_note, beat_dur * 1.35, clampf(0.058 * k_lvl, 0.0, 0.09), 0.30 if (sub % 2 == 0) else -0.30)

	# 6. Joyous sleigh bells (controlled by Holiday Sparkle slider!)
	var sleigh_drive := maxf(_arctic_mix, maxf(_env_snow * 0.72, _env_deliver * 0.68)) * mix_holiday
	if sleigh_drive > 0.10:
		var s_gain := pow(minf(sleigh_drive, 1.5), 1.08) * (0.72 + _flight_mix * 0.22 + e * 0.20)
		if sub == 0 or sub == 2 or sub == 4 or sub == 6:
			_spawn_soft_perc("sleigh", clampf(0.048 * s_gain * (1.0 if (sub == 2 or sub == 6) else 0.68), 0.0, 0.088), 0.34 if (sub == 2 or sub == 6) else -0.30)
		elif (_ema_speed > 8.5 or _env_deliver > 0.4 or mix_holiday > 1.05) and (sub == 3 or sub == 7):
			_spawn_soft_perc("sleigh", clampf(0.032 * s_gain, 0.0, 0.060), 0.22 if sub == 3 else -0.22)

	# 7. Crossfading melodies (felt piano, celesta, pan flute & singing electric lead!)
	var m_note := int(((mv["meadow"] as Array)[sec] as Array)[s8])
	if m_note >= 0 and meadow_mix > 0.04 and mix_cute > 0.05:
		_spawn_note("piano", m_note, beat_dur * 2.1, clampf(0.132 * meadow_mix * mix_cute, 0.0, 0.16), -0.10)

	var a_note := int(((mv["arctic"] as Array)[sec] as Array)[s8])
	if a_note >= 0 and sleigh_drive > 0.06:
		var a_w := arctic_ground_mix + sleigh_drive * (_flight_mix * 0.52)
		_spawn_note("celesta", a_note, beat_dur * 2.25, clampf(0.115 * minf(a_w, 1.1) * maxf(mix_holiday, mix_cute * 0.6), 0.0, 0.14), 0.14)

	var f_note := int(((mv["flight"] as Array)[sec] as Array)[s8])
	if f_note >= 0 and (_flight_mix > 0.05 or _env_alt > 0.62) and mix_cute > 0.05:
		var f_w := maxf(_flight_mix, (_env_alt - 0.55) * 0.65)
		_spawn_note("flute", f_note, beat_dur * 2.85, clampf(0.128 * f_w * mix_cute, 0.0, 0.15), 0.04)

	# Singing electric guitar lead (clean-crunch in Rock, twin-harmonized shred in Metal/Gothic!)
	if (rock_amt > 0.44 and (sec == 1 or sec == 3 or _flight_mix > 0.45)) or mix_metal > 0.25:
		var lead_src := f_note if _flight_mix > 0.40 else (a_note - 12 if _arctic_mix > 0.55 else m_note)
		if lead_src >= 0:
			var lead_kind := "shred" if mix_metal > 0.42 else "elead"
			var l_lvl := clampf(0.072 * smoothstep(0.30, 0.95, rock_amt) * (1.0 + mix_metal * 0.35), 0.0, 0.13)
			_spawn_note(lead_kind, lead_src, beat_dur * 1.45, l_lvl, -0.06 if mix_metal > 0.4 else 0.12)
			if mix_metal > 0.42 or mix_gothic > 0.55:
				_spawn_note(lead_kind, lead_src + 4 if not bool(mv["is_minor"]) else lead_src + 3, beat_dur * 1.25, l_lvl * 0.56, 0.36)


func _process(delta: float) -> void:
	if _playback == null or music_volume <= 0.005:
		return

	var frames := _playback.get_frames_available()
	if frames <= 0:
		return

	var dt := _dt
	var beats_per_sec := _current_bpm / 60.0
	var pad_glide := 0.00042
	var pad_cut := lerpf(0.038, 0.095, clampf(_flight_mix * 0.58 + _env_alt * 0.28 + _arctic_mix * 0.22 - _env_night * 0.10, 0.0, 1.0))
	var pad_gain := 0.048 + _flight_mix * 0.018 + _env_night * 0.014 + _arctic_mix * 0.010
	var arctic_shimmer := clampf(_arctic_mix * 0.32 + _env_snow * 0.22 + _env_night * 0.16, 0.0, 0.55)
	var rev_fb := lerpf(0.32, 0.50, clampf(_env_night * 0.52 + _flight_mix * 0.42 + _env_swim * 0.35 + _arctic_mix * 0.22, 0.0, 1.0))
	var rev_wet := lerpf(0.28, 0.48, clampf(_env_night * 0.50 + _flight_mix * 0.40 + _env_swim * 0.35 + _arctic_mix * 0.24, 0.0, 1.0))

	for _i in range(frames):
		_beat_pos += beats_per_sec * dt
		var cur_step := int(floor(_beat_pos * 2.0))
		if cur_step != _step_idx:
			_step_idx = cur_step
			_trigger_step(_step_idx)

		_kick_duck *= 0.9992

		# Warm breathing stereo pad (subtly dances with the kick groove!)
		_pad_lfo_t += dt
		var breath := (0.80 + 0.20 * sin(_pad_lfo_t * 0.34)) * (1.0 - _kick_duck * 0.45)
		var pad_sum_l := 0.0
		var pad_sum_r := 0.0
		for p in range(3):
			_pad_freqs[p] += (_pad_targets[p] - _pad_freqs[p]) * pad_glide
			var f: float = _pad_freqs[p]
			var ph_l: float = _pad_phases_l[p] + f * 0.9985 * TAU * dt
			var ph_r: float = _pad_phases_r[p] + f * 1.0015 * TAU * dt
			if ph_l > TAU:
				ph_l -= TAU
			if ph_r > TAU:
				ph_r -= TAU
			_pad_phases_l[p] = ph_l
			_pad_phases_r[p] = ph_r
			pad_sum_l += sin(ph_l) + sin(ph_l * 2.0) * (0.12 + arctic_shimmer * 0.18)
			pad_sum_r += sin(ph_r) + sin(ph_r * 2.0) * (0.12 + arctic_shimmer * 0.18)

		_pad_lp_l += (pad_sum_l - _pad_lp_l) * pad_cut
		_pad_lp_r += (pad_sum_r - _pad_lp_r) * pad_cut
		var dry_l := _pad_lp_l * pad_gain * breath
		var dry_r := _pad_lp_r * pad_gain * breath
		var rev_in_l := dry_l
		var rev_in_r := dry_r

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
			var ph: float = float(v["phase"])
			var sig := 0.0
			var send_rev := 0.88

			if kind == "piano":
				ph += f * TAU * dt
				var env := minf(age / 0.018, 1.0) * exp(-t * 3.0)
				sig = (sin(ph) * 0.80 + sin(ph * 2.0) * 0.15 * exp(-t * 5.0) + sin(ph * 3.0) * 0.05 * exp(-t * 8.0)) * env * amp
			elif kind == "harp":
				ph += f * TAU * dt
				var env := minf(age / 0.009, 1.0) * exp(-t * 3.6)
				sig = (sin(ph) * 0.76 + sin(ph * 2.0) * 0.18 * exp(-t * 6.0) + sin(ph * 3.0) * 0.06 * exp(-t * 9.0)) * env * amp
			elif kind == "celesta":
				ph += f * TAU * dt
				var env := minf(age / 0.007, 1.0) * exp(-t * 3.4)
				sig = (sin(ph) * 0.70 + sin(ph * 2.0) * 0.17 * exp(-t * 4.5) + sin(ph * 3.01) * 0.13 * exp(-t * 7.2)) * env * amp
			elif kind == "kalimba":
				# Cute warm woody thumb-piano pluck!
				ph += f * TAU * dt
				var env := minf(age / 0.005, 1.0) * exp(-t * 5.2)
				sig = (sin(ph) * 0.82 + sin(ph * 2.0) * 0.12 * exp(-t * 9.0) + sin(ph * 4.0) * 0.06 * exp(-t * 14.0)) * env * amp
			elif kind == "chime_bell":
				ph += f * TAU * dt
				var env := minf(age / 0.014, 1.0) * exp(-t * 2.6)
				sig = (sin(ph) * 0.68 + sin(ph * 2.0) * 0.20 * exp(-t * 3.8) + sin(ph * 2.76) * 0.12 * exp(-t * 6.4)) * env * amp
			elif kind == "flute":
				# Sweet airy ocarina/pan-flute lead for peaceful sky gliding!
				var vib := 1.0 + sin(age * 5.2 * TAU) * 0.0042 * smoothstep(0.10, 0.36, t)
				ph += f * vib * TAU * dt
				var env := sin(minf(t * 4.5, 1.0) * PI * 0.5) * exp(-t * 1.45) * (1.0 - smoothstep(0.80, 1.0, t))
				var breath_n := _fast_noise() * 0.036 * exp(-t * 3.2)
				sig = (sin(ph) * 0.86 + sin(ph * 2.0) * 0.10 + breath_n) * env * amp
			elif kind == "bass":
				ph += f * TAU * dt
				var env := minf(age / 0.022, 1.0) * exp(-t * 2.5)
				sig = (sin(ph) * 0.88 + sin(ph * 2.0) * 0.12 * exp(-t * 4.2)) * env * amp
				send_rev = 0.20
			elif kind == "softkick":
				var kf := 48.0 + 102.0 * exp(-age * 36.0)
				ph += kf * TAU * dt
				var click := _fast_noise() * exp(-age * 180.0) * 0.18
				sig = _soft_warm(sin(ph) * exp(-age * 16.5) + click, 1.25) * amp
				send_rev = 0.08
			elif kind == "snare":
				var sf := 182.0 - 48.0 * minf(age * 16.0, 1.0)
				ph += sf * TAU * dt
				var body := sin(ph) * exp(-age * 24.0) * 0.52
				var n := _fast_noise()
				var hp: float = float(v["state"]) + (n - float(v["state"])) * 0.16
				v["state"] = hp
				sig = _soft_warm(body + (n - hp) * exp(-age * 20.0) * 0.78, 1.2) * amp
				send_rev = 0.36
			elif kind == "hihat":
				ph += 5120.0 * TAU * dt
				var n := _fast_noise()
				var hp: float = float(v["state"]) + (n - float(v["state"])) * 0.42
				v["state"] = hp
				sig = ((n - hp) * 0.70 + sin(ph) * 0.16) * exp(-age * 46.0) * amp
				send_rev = 0.18
			elif kind == "crash":
				ph += 3480.0 * TAU * dt
				var n := _fast_noise()
				var hp: float = float(v["state"]) + (n - float(v["state"])) * 0.28
				v["state"] = hp
				sig = ((n - hp) * 0.78 + sin(ph) * 0.10) * exp(-t * 3.8) * amp
				send_rev = 0.60
			elif kind == "tom":
				var tf := f * (0.68 + 0.50 * exp(-age * 18.0))
				ph += tf * TAU * dt
				sig = _soft_warm(sin(ph) * 0.88 + sin(ph * 1.5) * 0.18, 1.2) * minf(age / 0.005, 1.0) * exp(-age * 11.0) * amp
				send_rev = 0.30
			elif kind == "eguitar" or kind == "eguitar_hi":
				var ph2: float = float(v["phase2"]) if v.has("phase2") else 0.0
				ph += f * TAU * dt
				ph2 += f * 1.498 * TAU * dt
				v["phase2"] = ph2
				var raw_g := (sin(ph) + 0.48 * sin(ph * 2.0) + 0.24 * sin(ph * 3.0)) * 0.58 + (sin(ph2) + 0.40 * sin(ph2 * 2.0)) * 0.42
				var driven := _soft_warm(raw_g, 4.0 if kind == "eguitar_hi" else 2.15)
				var st1: float = float(v["state"]) + (driven - float(v["state"])) * (0.28 if kind == "eguitar_hi" else 0.24)
				v["state"] = st1
				sig = st1 * minf(age / 0.006, 1.0) * exp(-t * (4.4 if kind == "eguitar_hi" else 2.8)) * amp
				send_rev = 0.44 if kind == "eguitar_hi" else 0.54
			elif kind == "elead" or kind == "shred":
				var is_shred := (kind == "shred")
				var vib := 1.0 + sin(age * (6.8 if is_shred else 5.8) * TAU) * (0.0068 if is_shred else 0.0052) * smoothstep(0.08, 0.30, t)
				ph += f * vib * TAU * dt
				var raw_l := sin(ph) + (0.64 if is_shred else 0.48) * sin(ph * 2.0) + (0.36 if is_shred else 0.24) * sin(ph * 3.0)
				var driven := _soft_warm(raw_l * 0.58, 4.6 if is_shred else 2.1)
				var st1: float = float(v["state"]) + (driven - float(v["state"])) * (0.34 if is_shred else 0.28)
				v["state"] = st1
				sig = st1 * minf(age / 0.010, 1.0) * exp(-t * 1.9) * (1.0 - smoothstep(0.84, 1.0, t)) * amp
				send_rev = 0.74
			elif kind == "organ":
				ph += f * TAU * dt
				var draw := sin(ph * 0.5) * 0.34 + sin(ph) * 0.44 + sin(ph * 1.5) * 0.24 + sin(ph * 2.0) * 0.28 + sin(ph * 3.0) * 0.14
				var st1: float = float(v["state"]) + (draw - float(v["state"])) * 0.24
				v["state"] = st1
				sig = _soft_warm(st1 * 0.88, 1.4) * minf(age / 0.028, 1.0) * (1.0 - smoothstep(0.76, 1.0, t)) * amp
				send_rev = 0.88
			elif kind == "harpsi":
				ph += f * TAU * dt
				var bh := sin(ph) * 0.48 + sin(ph * 2.0) * 0.42 + sin(ph * 3.0) * 0.30 + sin(ph * 4.0) * 0.20
				var st1: float = float(v["state"]) + (bh - float(v["state"])) * 0.50
				v["state"] = st1
				sig = st1 * minf(age / 0.003, 1.0) * exp(-t * 5.2) * amp
				send_rev = 0.64
			elif kind == "rbass":
				ph += f * TAU * dt
				var raw_b := sin(ph) * 0.84 + sin(ph * 2.0) * 0.24 * exp(-t * 3.6) + sin(ph * 3.0) * 0.10 * exp(-t * 5.2)
				sig = _soft_warm(raw_b, 1.45) * minf(age / 0.008, 1.0) * exp(-t * 3.4) * amp * (1.0 - _kick_duck * 0.28)
				send_rev = 0.12
			elif kind == "shaker":
				var n := _fast_noise()
				var hp: float = float(v["state"]) + (n - float(v["state"])) * 0.38
				v["state"] = hp
				sig = (n - hp) * sin(t * PI) * amp
				send_rev = 0.35
			elif kind == "sleigh":
				ph += f * TAU * dt
				var env := minf(age / 0.008, 1.0) * exp(-t * 6.0)
				var rings := sin(ph) * 0.36 + sin(ph * 1.21) * 0.30 + sin(ph * 1.45) * 0.22 + sin(ph * 1.71) * 0.16
				var n := _fast_noise()
				var hp_prev: float = float(v["state"]) + (n - float(v["state"])) * 0.35
				v["state"] = hp_prev
				sig = (rings * 0.62 + (n - hp_prev) * 0.48 * 0.38) * env * amp

			v["phase"] = ph
			v["age"] = age
			var pl: float = float(v["pan_l"])
			var pr: float = float(v["pan_r"])
			dry_l += sig * pl
			dry_r += sig * pr
			rev_in_l += sig * pl * send_rev
			rev_in_r += sig * pr * send_rev
			j -= 1

		var tap_l := _dly_l[_dly_idx_l]
		var tap_r := _dly_r[_dly_idx_r]
		_dly_lp_l += (tap_l - _dly_lp_l) * 0.28
		_dly_lp_r += (tap_r - _dly_lp_r) * 0.28

		_dly_l[_dly_idx_l] = clampf(rev_in_l + _dly_lp_r * rev_fb, -1.0, 1.0)
		_dly_r[_dly_idx_r] = clampf(rev_in_r + _dly_lp_l * rev_fb, -1.0, 1.0)
		_dly_idx_l += 1
		if _dly_idx_l >= _dly_len_l:
			_dly_idx_l = 0
		_dly_idx_r += 1
		if _dly_idx_r >= _dly_len_r:
			_dly_idx_r = 0

		var out_l := dry_l + _dly_lp_l * rev_wet
		var out_r := dry_r + _dly_lp_r * rev_wet

		out_l = clampf(out_l * 1.12 / (1.0 + absf(out_l) * 0.42), -0.84, 0.84)
		out_r = clampf(out_r * 1.12 / (1.0 + absf(out_r) * 0.42), -0.84, 0.84)
		_playback.push_frame(Vector2(out_l, out_r))

	if _pad_lfo_t > 10000.0:
		_pad_lfo_t -= 10000.0
	if _beat_pos > 16384.0:
		_beat_pos -= 16384.0
