class_name MusicSystem
extends Node

@export_range(0.0, 1.0) var music_volume: float = 0.65
@export_range(0.0, 1.5) var rock_drive: float = 1.25

var _player_stream: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _mix_rate: float = 22050.0
var _dt: float = 1.0 / 22050.0

var _rng_state: int = 1357924681
var _world_seed: int = 42
var _key_transpose: int = 0 # Seed-driven key shift (-4..+3 semitones) so each world sounds unique!
var _seed_bpm_offset: float = 0.0
var _seed_harpsi_boost: float = 1.0

# Core interactive blends
var _target_arctic: float = 0.0
var _arctic_mix: float = 0.0
var _target_flight: float = 0.0
var _flight_mix: float = 0.0
var _was_airborne_music: bool = false
var _air_time: float = 0.0

# Dynamic Rock Energy (default eager for Castlevania / gothic rock punch!)
var _energy_mix: float = 0.36
var _target_energy: float = 0.36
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

# EMA-smoothed speed -> musical tempo (16th-note clock for blistering Castlevania runs!)
var _ema_speed: float = 0.0
var _current_bpm: float = 104.0
var _beat_pos: float = 0.0
var _step_idx: int = -1
var _cur_bar: int = 0
var _cur_section: int = 0 # Evolves progressively 0 -> 1 -> 2 -> 3 (Motif -> Sequence -> Baroque Cascade -> Climax Shred!)
var _cur_movement: int = 0
var _bars_in_movement: int = 0

# Warm evolving stereo pad / cathedral organ bed
var _pad_freqs: Array[float] = [220.0, 329.63, 369.99]
var _pad_targets: Array[float] = [220.0, 329.63, 369.99]
var _pad_phases_l: Array[float] = [0.0, 0.0, 0.0]
var _pad_phases_r: Array[float] = [0.0, 0.0, 0.0]
var _pad_lp_l: float = 0.0
var _pad_lp_r: float = 0.0
var _pad_lfo_t: float = 0.0

var _voices: Array[Dictionary] = []
const MAX_VOICES: int = 30

# Stereo ping-pong gothic hall delay/reverb ring buffers
var _dly_l: PackedFloat32Array = PackedFloat32Array()
var _dly_r: PackedFloat32Array = PackedFloat32Array()
var _dly_len_l: int = 3989
var _dly_len_r: int = 5393
var _dly_idx_l: int = 0
var _dly_idx_r: int = 0
var _dly_lp_l: float = 0.0
var _dly_lp_r: float = 0.0

const MOVEMENT_NAMES: Array[String] = [
	"Vampire Spire",
	"Gothic Nocturne",
	"Horizon Drive",
	"Arctic Blitz",
]

const SECTION_NAMES: Array[String] = [
	"I",
	"II",
	"III",
	"IV",
]

# Key names around B minor / D major (root pc 11 = B)
const KEY_NAMES: Array[String] = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]

# 4 Progressive Movements anchored in Castlevania Harmonic Minor & Heroic Rock!
# Every seed transposes the entire suite AND procedurally composes unique progressive melody banks!
const BASE_MOVEMENTS: Array[Dictionary] = [
	# 0: Vampire Spire (CLASSIC CASTLEVANIA Andalusian descent: Bm - A - G - F#7!)
	{
		"harm_minor": true,
		"gothic": true,
		"chords": [
			{"bass": 35, "pad": [54, 59, 62], "arp": [59, 62, 66, 71, 74], "power": 47}, # Bm
			{"bass": 33, "pad": [52, 57, 61], "arp": [57, 61, 64, 69, 73], "power": 45}, # A
			{"bass": 31, "pad": [50, 55, 59], "arp": [55, 59, 62, 67, 71], "power": 43}, # G
			{"bass": 30, "pad": [54, 58, 61], "arp": [54, 58, 61, 66, 70], "power": 42}, # F#7!
			{"bass": 35, "pad": [54, 59, 62], "arp": [59, 62, 66, 71, 74], "power": 47}, # Bm
			{"bass": 40, "pad": [52, 55, 59], "arp": [52, 55, 59, 64, 67], "power": 40}, # Em
			{"bass": 31, "pad": [50, 55, 59], "arp": [55, 59, 62, 67, 74], "power": 43}, # G
			{"bass": 42, "pad": [52, 58, 61], "arp": [54, 58, 61, 64, 70], "power": 42}, # F#7!
		],
	},
	# 1: Gothic Nocturne (Symphony of the Night baroque harmonic-minor drama!)
	{
		"harm_minor": true,
		"gothic": true,
		"chords": [
			{"bass": 35, "pad": [54, 59, 62], "arp": [59, 62, 66, 71, 74], "power": 47}, # Bm
			{"bass": 43, "pad": [50, 55, 59], "arp": [55, 59, 62, 67, 71], "power": 43}, # G
			{"bass": 40, "pad": [52, 55, 59], "arp": [52, 55, 59, 64, 67], "power": 40}, # Em
			{"bass": 42, "pad": [54, 58, 61], "arp": [54, 58, 61, 66, 70], "power": 42}, # F#7
			{"bass": 35, "pad": [54, 59, 62], "arp": [59, 62, 66, 71, 74], "power": 47}, # Bm
			{"bass": 38, "pad": [54, 57, 62], "arp": [62, 66, 69, 74, 78], "power": 50}, # D
			{"bass": 43, "pad": [50, 55, 59], "arp": [55, 59, 62, 67, 74], "power": 43}, # G
			{"bass": 42, "pad": [52, 58, 61], "arp": [54, 58, 61, 64, 70], "power": 42}, # F#7!
		],
	},
	# 2: Horizon Drive (Sonic-speed heroic D Major rock anthem)
	{
		"harm_minor": false,
		"gothic": false,
		"chords": [
			{"bass": 38, "pad": [57, 62, 66], "arp": [62, 66, 69, 74, 76], "power": 50}, # D5
			{"bass": 35, "pad": [54, 59, 62], "arp": [59, 62, 66, 71, 73], "power": 47}, # Bm
			{"bass": 43, "pad": [50, 55, 59], "arp": [55, 59, 62, 66, 71], "power": 43}, # Gmaj7
			{"bass": 45, "pad": [52, 57, 61], "arp": [57, 61, 64, 69, 73], "power": 45}, # A
			{"bass": 38, "pad": [57, 64, 66], "arp": [62, 66, 69, 74, 78], "power": 50}, # Dmaj9
			{"bass": 42, "pad": [49, 54, 57], "arp": [54, 57, 61, 66, 69], "power": 42}, # F#m
			{"bass": 43, "pad": [50, 55, 59], "arp": [55, 59, 62, 66, 71], "power": 43}, # G
			{"bass": 45, "pad": [52, 57, 61], "arp": [57, 61, 64, 69, 76], "power": 45}, # A
		],
	},
	# 3: Arctic Blitz (Castlevania × Sonic × Trans-Siberian Orchestra holiday shred!)
	{
		"harm_minor": true,
		"gothic": true,
		"chords": [
			{"bass": 43, "pad": [54, 59, 62], "arp": [55, 59, 62, 66, 71], "power": 43}, # Gmaj7
			{"bass": 45, "pad": [52, 57, 61], "arp": [57, 61, 64, 69, 76], "power": 45}, # A
			{"bass": 35, "pad": [54, 59, 62], "arp": [59, 62, 66, 71, 74], "power": 47}, # Bm
			{"bass": 42, "pad": [54, 58, 61], "arp": [54, 58, 61, 66, 70], "power": 42}, # F#7!
			{"bass": 43, "pad": [54, 59, 62], "arp": [55, 59, 62, 67, 74], "power": 43}, # G
			{"bass": 40, "pad": [52, 55, 59], "arp": [52, 55, 59, 64, 71], "power": 40}, # Em
			{"bass": 42, "pad": [52, 58, 61], "arp": [54, 58, 61, 66, 70], "power": 42}, # F#7!
			{"bass": 35, "pad": [54, 59, 62], "arp": [59, 62, 66, 71, 78], "power": 47}, # Bm!
		],
	},
]

# Seed-generated progressive melody suites:
# _seed_suites[movement_idx] = {
#   "chords": [...transposed...],
#   "harm_minor": bool,
#   "gothic": bool,
#   "meadow": Array[Array[int]] (4 progressive 64-step phrases!),
#   "arctic": Array[Array[int]],
#   "flight": Array[Array[int]],
#   "rock":   Array[Array[int]] (4 escalating neoclassical shred phrases!),
#   "pedal_dir": int (1 or -1 baroque harpsichord sweep pattern)
# }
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

	# Each world seed picks its own gothic rock key transposition, tempo feel & movement order!
	var key_choices := [-4, -3, -2, -1, 0, 1, 2, 3]
	_key_transpose = key_choices[rng.randi() % key_choices.size()]
	_seed_bpm_offset = rng.randf_range(-4.0, 7.0)
	_seed_harpsi_boost = rng.randf_range(0.85, 1.25)

	# Deterministically shuffle opening movement while favoring gothic Castlevania starts!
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
		var is_hm: bool = bool(base_mv["harm_minor"])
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
				"power": int(ch["power"]) + _key_transpose,
			})

		var meadow_vars: Array[Array] = []
		var arctic_vars: Array[Array] = []
		var flight_vars: Array[Array] = []
		var rock_vars: Array[Array] = []

		for sec in range(4):
			meadow_vars.append(_compose_progressive_phrase(rng, t_chords, is_hm, "meadow", sec))
			arctic_vars.append(_compose_progressive_phrase(rng, t_chords, is_hm, "arctic", sec))
			flight_vars.append(_compose_progressive_phrase(rng, t_chords, is_hm, "flight", sec))
			rock_vars.append(_compose_progressive_phrase(rng, t_chords, is_hm, "rock", sec))

		_seed_suites.append({
			"chords": t_chords,
			"harm_minor": is_hm,
			"gothic": bool(base_mv["gothic"]),
			"meadow": meadow_vars,
			"arctic": arctic_vars,
			"flight": flight_vars,
			"rock": rock_vars,
			"pedal_dir": 1 if (rng.randi() % 2 == 0) else -1,
			"motif_style": rng.randi() % 3,
		})

	_apply_bar_chord(0)
	for i in range(3):
		_pad_freqs[i] = _pad_targets[i]


func _compose_progressive_phrase(rng: RandomNumberGenerator, chords: Array[Dictionary], is_hm: bool, layer: String, sec: int) -> Array[int]:
	# Procedurally composes an expressive, baroque/Castlevania/Sonic 8-bar melody (64 eighth-note slots)
	# that evolves across 4 progressive sections:
	#   sec 0: Core motif statement
	#   sec 1: Rising sequence variation + passing tones
	#   sec 2: Baroque diminution (faster runs & pedal-point leaps!)
	#   sec 3: Climactic octave-lifted finale shred!
	var out: Array[int] = []
	out.resize(64)
	out.fill(-1)

	var scale_pcs: Array[int] = [1, 2, 4, 6, 7, 10, 11]
	if not is_hm:
		scale_pcs = [1, 2, 4, 6, 7, 9, 11]
	# Transpose scale pitch classes into the seed's active key
	var t_scale: Array[int] = []
	for pc: int in scale_pcs:
		t_scale.append(posmod(pc + _key_transpose, 12))

	# Choose a memorable 4-step rhythmic motif shape per layer & section
	var step_idx := rng.randi() % 3
	var prev_note := int((chords[0]["arp"] as Array)[2]) + (12 if layer == "arctic" else 0)
	var base_oct_shift := 12 if (layer == "arctic" or (layer == "rock" and sec == 3)) else 0

	for bar in range(8):
		var arp: Array = chords[bar]["arp"]
		var chord_root := int(arp[0]) + base_oct_shift
		var chord_3rd := int(arp[1]) + base_oct_shift
		var chord_5th := int(arp[2]) + base_oct_shift
		var chord_top := int(arp[4]) + base_oct_shift

		var density := 0.50
		if layer == "meadow":
			density = 0.48 + float(sec) * 0.08
		elif layer == "arctic":
			density = 0.62 + float(sec) * 0.09
		elif layer == "flight":
			density = 0.42 + float(sec) * 0.11
		elif layer == "rock":
			density = 0.72 + float(sec) * 0.095 # escalates up to near-continuous Castlevania shred!

		for sub in range(8):
			var s8 := bar * 8 + sub
			var force_hit := (sub == 0) or (sub == 4 and rng.randf() < 0.75)
			if not force_hit and rng.randf() > density:
				continue

			var note := chord_root
			if layer == "rock" and sec >= 2:
				# Classic Castlevania neoclassical pedal-point sweep!
				# Alternates soaring upper chord pedal with ascending/descending chord tones!
				var pedal := chord_top if (sec == 3 or (bar % 2 == 1)) else chord_5th
				if sub % 2 == 0:
					note = pedal
				else:
					var pick_i := (sub + bar + step_idx) % arp.size()
					note = int(arp[pick_i]) + (12 if (sec == 3 and pick_i >= 2) else 0)
			elif layer == "rock" and (sub == 2 or sub == 6):
				# Dramatic neoclassical leaps to 3rd / 5th / octave
				note = chord_5th if (bar % 2 == 0) else chord_3rd + (12 if rng.randf() < 0.35 else 0)
			elif sub == 0:
				# Strong musical anchor on bar downbeat (varies progressively per section!)
				var anchors := [chord_root, chord_5th, chord_3rd, chord_top]
				note = anchors[(bar + sec) % anchors.size()]
			elif sub == 4:
				# Half-bar answer note creating call-and-response phrasing
				note = chord_5th if (prev_note <= chord_3rd) else chord_3rd
			else:
				# Smooth stepwise scale motion blended with chord-tone pulls!
				if rng.randf() < 0.52:
					var dir := 1 if (sec == 1 or (bar < 4 and rng.randf() < 0.65)) else -1
					note = _step_in_scale(prev_note, dir, t_scale)
				else:
					note = int(arp[(sub + step_idx) % arp.size()]) + base_oct_shift

			# Keep every layer cleanly inside its sweet register!
			var min_n := 60 + _key_transpose
			var max_n := 86 + _key_transpose
			if layer == "meadow":
				min_n = 60 + _key_transpose
				max_n = 79 + _key_transpose
			elif layer == "arctic":
				min_n = 71 + _key_transpose
				max_n = 89 + _key_transpose
			elif layer == "rock":
				min_n = 66 + _key_transpose
				max_n = 88 + _key_transpose

			while note < min_n:
				note += 12
			while note > max_n:
				note -= 12

			out[s8] = note
			prev_note = note

		# Dramatic resolution breather at end of bar 7
		if bar == 7 and layer != "rock":
			out[62] = -1
			out[63] = -1

	return out


func _step_in_scale(midi: int, dir: int, scale_pcs: Array[int]) -> int:
	var n := midi + dir
	for _i in range(4):
		if scale_pcs.has(posmod(n, 12)):
			return n
		n += dir
	return midi


func _diatonic_harmony(midi: int, is_hm: bool) -> int:
	var base_scale: Array[int] = [1, 2, 4, 6, 7, 10, 11]
	if not is_hm:
		base_scale = [1, 2, 4, 6, 7, 9, 11]
	var scale_pcs: Array[int] = []
	for p: int in base_scale:
		scale_pcs.append(posmod(p + _key_transpose, 12))
	scale_pcs.sort()
	var pc := posmod(midi, 12)
	var idx := scale_pcs.find(pc)
	if idx < 0:
		return midi + 3
	var target_pc := int(scale_pcs[(idx + 2) % scale_pcs.size()])
	var diff := posmod(target_pc - pc, 12)
	var up := midi + diff
	return up - 12 if up >= 86 else up


func set_volume(val: float) -> void:
	music_volume = clampf(val, 0.0, 1.0)
	if _player_stream != null:
		_player_stream.volume_db = linear_to_db(maxf(music_volume, 0.0005))
		_player_stream.stream_paused = music_volume <= 0.005


func set_rock_drive(val: float) -> void:
	rock_drive = clampf(val, 0.0, 1.5)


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

	var env_a := 1.0 - exp(-delta / 1.35)
	_env_night += (float(_target_env["night"]) - _env_night) * env_a
	_env_rain += (float(_target_env["rain"]) - _env_rain) * env_a
	_env_snow += (float(_target_env["snow"]) - _env_snow) * env_a
	_env_storm += (float(_target_env["storm"]) - _env_storm) * env_a
	_env_alt += (float(_target_env["alt"]) - _env_alt) * env_a
	_env_shore += (float(_target_env["shore"]) - _env_shore) * env_a
	_env_swim += (float(_target_env["swim"]) - _env_swim) * env_a
	_env_gale += (float(_target_env["gale"]) - _env_gale) * (1.0 - exp(-delta / 0.5))
	_env_deliver += (float(_target_env["deliver"]) - _env_deliver) * env_a

	var want_gale_burst := _env_gale > 0.42
	if want_gale_burst and not _was_gale_burst and music_volume > 0.01:
		_spawn_drum("crash", 0.175, 0.0)
		_spawn_lift_glissando()
	_was_gale_burst = want_gale_burst

	_target_arctic = clampf(smoothstep(0.08, 0.86, north_progress) + _env_snow * 0.25 + _env_deliver * 0.15, 0.0, 1.0)

	if not is_grounded and not is_swimming:
		_air_time += delta
	else:
		_air_time = 0.0

	var want_flight := is_airborne_glide or (_air_time > 0.35)
	_target_flight = 1.0 if want_flight else 0.0

	if want_flight and not _was_airborne_music and music_volume > 0.01:
		_spawn_lift_glissando()
		if _energy_mix > 0.18 or rock_drive > 0.35:
			_spawn_drum("crash", 0.165 * clampf(0.50 + rock_drive * 0.52, 0.0, 1.25), 0.18)
	_was_airborne_music = want_flight

	_arctic_mix += (_target_arctic - _arctic_mix) * (1.0 - exp(-delta / 2.2))
	var flight_tau := 0.72 if _target_flight > _flight_mix else 1.35
	_flight_mix += (_target_flight - _flight_mix) * (1.0 - exp(-delta / flight_tau))

	# EMA-smoothed speed -> relentless Castlevania / Sonic rock tempo!
	var clamped_spd := clampf(speed_ms, 0.0, 38.0)
	_ema_speed += (clamped_spd - _ema_speed) * (1.0 - exp(-delta / 1.95))

	var raw_energy := clampf(_ema_speed / 10.5, 0.0, 1.0)
	if want_flight:
		raw_energy = maxf(raw_energy, 0.78)
	if is_action_boost:
		raw_energy = maxf(raw_energy, 0.84)
	raw_energy += _env_storm * 0.32 + _env_rain * 0.14 + _env_gale * 0.36 + _env_deliver * 0.22 + _env_night * 0.14
	raw_energy -= _env_swim * 0.26
	raw_energy = clampf(0.24 + raw_energy * 0.76, 0.10, 1.0)

	_target_energy = clampf(raw_energy * rock_drive, 0.0, 1.0)
	if rock_drive > 1.0:
		_target_energy = clampf(lerpf(_target_energy, 1.0, (rock_drive - 1.0) * 1.45), 0.0, 1.0)
	var energy_tau := 0.72 if _target_energy > _energy_mix else 1.45
	_energy_mix += (_target_energy - _energy_mix) * (1.0 - exp(-delta / energy_tau))

	var target_bpm := 94.0 + _seed_bpm_offset + clampf(_ema_speed / 24.0, 0.0, 1.0) * 60.0
	target_bpm += _flight_mix * 8.0 + _env_gale * 8.0 + _env_storm * 5.0 + _energy_mix * 5.0
	target_bpm -= _env_swim * 8.0
	target_bpm = clampf(target_bpm, 84.0, 166.0)

	_current_bpm += (target_bpm - _current_bpm) * (1.0 - exp(-delta / 1.15))


func _pick_next_movement() -> int:
	var gothic_bias := _env_night * 0.85 + _env_storm * 0.78 + _env_rain * 0.36
	var blitz_bias := _flight_mix * 0.78 + _env_alt * 0.55 + _env_deliver * 0.72 + _env_gale * 0.65

	if blitz_bias > 0.68 and _cur_movement != 3:
		return 3 # Arctic Blitz!
	if gothic_bias > 0.56 and _cur_movement != 0 and _cur_movement != 1:
		return 0 if (_cur_section % 2 == 0) else 1 # Vampire Spire / Gothic Nocturne!
	var pos := _movement_order.find(_cur_movement)
	return _movement_order[(pos + 1) % _movement_order.size()]


func get_status_label() -> String:
	var key_lbl := KEY_NAMES[posmod(11 + _key_transpose, 12)] + ("m" if bool(_seed_suites[_cur_movement]["harm_minor"]) else "")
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


func _soft_tube(x: float, drive: float) -> float:
	var d := x * drive
	return d / (1.0 + absf(d) * 0.78)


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
		"phase2": 0.0,
		"state": 0.0,
		"state2": 0.0,
	})


func _spawn_drum(kind: String, amp: float, pan: float = 0.0, delay: float = 0.0, pitch_mult: float = 1.0) -> void:
	if amp <= 0.004:
		return
	var pan_l := clampf(sqrt(0.5 * (1.0 - pan)), 0.0, 1.0)
	var pan_r := clampf(sqrt(0.5 * (1.0 + pan)), 0.0, 1.0)
	var dur := 0.22
	if kind == "kick":
		dur = 0.19
	elif kind == "snare":
		dur = 0.19
	elif kind == "hat":
		dur = 0.055
	elif kind == "hat_open":
		dur = 0.22
	elif kind == "crash":
		dur = 1.40
	elif kind == "tom":
		dur = 0.28
	_add_voice({
		"kind": kind,
		"freq": 162.0 * pitch_mult,
		"age": -delay,
		"dur": dur,
		"amp": amp,
		"pan_l": pan_l,
		"pan_r": pan_r,
		"phase": 0.0,
		"phase2": 0.0,
		"state": 0.0,
		"state2": 0.0,
	})


func _spawn_sleigh_bell(amp: float, pan: float = 0.0, delay: float = 0.0) -> void:
	if amp <= 0.004:
		return
	var pan_l := clampf(sqrt(0.5 * (1.0 - pan)), 0.0, 1.0)
	var pan_r := clampf(sqrt(0.5 * (1.0 + pan)), 0.0, 1.0)
	_add_voice({
		"kind": "sleigh",
		"freq": 3650.0 + absf(_fast_noise()) * 280.0,
		"age": -delay,
		"dur": 0.125,
		"amp": amp,
		"pan_l": pan_l,
		"pan_r": pan_r,
		"phase": 0.0,
		"phase2": 0.0,
		"state": 0.0,
		"state2": 0.0,
	})


func _spawn_lift_glissando() -> void:
	if _seed_suites.is_empty():
		return
	var chords: Array = _seed_suites[_cur_movement]["chords"]
	var chord: Dictionary = chords[_cur_bar % chords.size()]
	var arp: Array = chord["arp"]
	var use_gothic := bool(_seed_suites[_cur_movement]["gothic"]) or _env_night > 0.50
	for i in range(arp.size()):
		var note := int(arp[i]) + (12 if i >= 3 else 0)
		var kind := "harpsi" if use_gothic else ("celesta" if _arctic_mix > 0.50 else "harp")
		_spawn_note(kind, note, 1.15, 0.072, lerpf(-0.55, 0.55, float(i) / 4.0), float(i) * 0.042)


func _trigger_step_16(step16: int) -> void:
	if _seed_suites.is_empty():
		return
	var s16 := step16 % 128
	var bar := int(s16 / 16)
	var sub16 := s16 % 16
	var is_eighth := (sub16 % 2 == 0)
	var sub := int(sub16 / 2)
	var s8 := bar * 8 + sub
	_cur_bar = bar

	# Progress continuously through 4 escalating melody sections (I -> II -> III -> IV)
	# and shift movements cleanly on downbeats!
	if s16 == 0:
		_cur_section = (_cur_section + 1) % 4
		_bars_in_movement += 8
		var env_want := _pick_next_movement()
		var env_urgency := maxf(_env_night * 0.85 + _env_storm * 0.78, _flight_mix * 0.78 + _env_deliver * 0.72)
		if _bars_in_movement >= 16 or (env_want != _cur_movement and env_urgency > 0.68):
			_cur_movement = env_want
			_bars_in_movement = 0
			_spawn_drum("crash", 0.175, 0.0)

	var mv: Dictionary = _seed_suites[_cur_movement]
	var chords: Array = mv["chords"]
	var chord: Dictionary = chords[bar]
	var arp: Array = chord["arp"]
	var bass_root := int(chord["bass"])
	var power_root := int(chord["power"])
	var is_hm: bool = bool(mv["harm_minor"])
	var is_gothic: bool = bool(mv["gothic"]) or _env_night > 0.55
	var pedal_dir: int = int(mv["pedal_dir"])

	var ground_mix := 1.0 - _flight_mix
	var meadow_mix := (1.0 - _arctic_mix) * ground_mix
	var arctic_ground_mix := _arctic_mix * ground_mix
	var e := _energy_mix
	var sec := _cur_section
	var is_chorus := (sec == 1 or sec == 3)
	var beat_dur := 60.0 / maxf(_current_bpm, 40.0)
	var sixteenth_dur := beat_dur * 0.25

	# --- 16TH-NOTE CASTLEVANIA / SONIC ENGINE ---
	# A. Relentless Galloping Double-Kick Metal Drums!
	if e > 0.16:
		var d_lvl := smoothstep(0.16, 0.80, e) * (1.0 - _env_swim * 0.42)
		var want_kick := false
		var k_acc := 1.0
		if sub16 == 0 or sub16 == 8:
			want_kick = true
			k_acc = 1.12 if sub16 == 0 else 0.96
		elif e > 0.40 and (sub16 == 3 or sub16 == 6 or sub16 == 10 or sub16 == 14):
			want_kick = true
			k_acc = 0.78
		elif (sec >= 2 and e > 0.58) and (sub16 == 2 or sub16 == 11 or sub16 == 15):
			want_kick = true
			k_acc = 0.68
		if want_kick:
			_spawn_drum("kick", 0.31 * d_lvl * k_acc, 0.0)
			_kick_duck = maxf(_kick_duck, 0.44 * d_lvl * k_acc)

		# Snare crack on 2 & 4 + aggressive ghost hits in climax sections!
		if e > 0.24 and (sub16 == 4 or sub16 == 12):
			_spawn_drum("snare", 0.195 * smoothstep(0.24, 0.76, e) * (1.12 if is_chorus else 0.95), 0.04)
		elif (e > 0.62 or sec == 3) and (sub16 == 7 or sub16 == 15) and bar != 7:
			_spawn_drum("snare", 0.082 * d_lvl, -0.06)

		# Driving 16th-note Sonic hi-hats (open sizzle on chorus off-beats!)
		if e > 0.22:
			var h_lvl := smoothstep(0.22, 0.76, e)
			if is_chorus and e > 0.52 and (sub16 == 10 or sub16 == 14):
				_spawn_drum("hat_open", 0.092 * h_lvl, 0.30)
			elif is_eighth or e > 0.52 or is_gothic:
				var h_acc := 1.0 if (sub16 % 4 == 0) else (0.74 if is_eighth else 0.50)
				_spawn_drum("hat", 0.070 * h_lvl * h_acc, 0.26 if (sub16 % 2 == 0) else -0.22)

		# Blistering baroque tom-and-snare turnaround cascade on bar 3 & bar 7!
		if (bar == 7 and sub16 >= 8) or (bar == 3 and (e > 0.62 or sec >= 2) and sub16 >= 12):
			var idx := (sub16 - 8) if bar == 7 else (sub16 - 12)
			var tom_p := lerpf(1.38, 0.66, float(idx) / 7.0)
			if idx % 2 == 0:
				_spawn_drum("tom", 0.18 * d_lvl, lerpf(-0.52, 0.52, float(idx) / 7.0), 0.0, tom_p)
			else:
				_spawn_drum("snare", 0.16 * d_lvl, lerpf(-0.28, 0.28, float(idx) / 7.0))

	# B. Signature CASTLEVANIA 16th-note PEDAL-POINT HARPSICHORD Runs!
	if is_gothic or (e > 0.58 and is_chorus):
		var pedal_note := int(arp[4]) + (12 if sec >= 2 else 0)
		var arpi := posmod((sub16 * pedal_dir + bar), arp.size())
		var h_note := pedal_note if (sub16 % 2 == 1) else int(arp[arpi])
		var h_amp := (0.076 if is_gothic else 0.048) * _seed_harpsi_boost * (0.72 + e * 0.42)
		var h_pan := -0.56 if (sub16 % 2 == 0) else 0.56
		_spawn_note("harpsi", h_note, sixteenth_dur * 2.15, h_amp, h_pan)

	# C. Blistering 16th-note Neoclassical Guitar Shred flourishes in Climax Section IV!
	if sec == 3 and e > 0.58 and (bar == 3 or bar == 7) and sub16 >= 8:
		var s_note := int(arp[posmod(sub16, arp.size())]) + 12
		_spawn_note("shred", s_note, sixteenth_dur * 1.4, 0.092 * e, 0.22 if sub16 % 2 == 0 else -0.22)

	if not is_eighth:
		return

	# --- 8TH-NOTE HARMONIC & MELODIC LAYERS ---
	if sub == 0:
		_apply_bar_chord(bar)
		if (bar == 0 or bar == 4) and (e > 0.26 or _env_gale > 0.30 or is_gothic):
			_spawn_drum("crash", 0.16 * maxf(e, 0.55 if is_gothic else _env_gale) * (1.16 if is_chorus else 0.90), -0.26 if bar == 0 else 0.26)
		# Towering Gothic Cathedral Pipe Organ chords on every single bar!
		if is_gothic or _arctic_mix > 0.32 or e > 0.44:
			var org_lvl := (0.088 if is_gothic else 0.056) * clampf(0.50 + e * 0.65, 0.50, 1.22)
			var pnotes: Array = chord["pad"]
			_spawn_note("organ", int(pnotes[0]), beat_dur * 3.85, org_lvl, -0.34)
			_spawn_note("organ", int(pnotes[1]), beat_dur * 3.65, org_lvl * 0.72, 0.0)
			_spawn_note("organ", int(pnotes[2]), beat_dur * 3.70, org_lvl * 0.80, 0.34)
		if _arctic_mix > 0.20 or is_gothic:
			_spawn_note("chime_bell", bass_root + 36, beat_dur * 3.8, 0.068 * maxf(_arctic_mix, 0.72 if is_gothic else 0.0), 0.22 if (bar % 2 == 0) else -0.22)

	# Punchy Sonic / Gothic Synth-Brass Stabs on dramatic beats
	if (is_chorus or _flight_mix > 0.38 or _env_gale > 0.32 or is_gothic) and e > 0.40 and (sub == 0 or sub == 3 or sub == 6):
		var br_lvl := 0.060 * smoothstep(0.40, 0.96, e) * (1.18 if is_chorus else 0.86)
		var pnotes: Array = chord["pad"]
		_spawn_note("brass", int(pnotes[0]) + 12, beat_dur * 0.65, br_lvl, -0.44)
		_spawn_note("brass", int(pnotes[2]) + 12, beat_dur * 0.65, br_lvl * 0.85, 0.44)

	if _env_storm > 0.26 and (sub == 0 or sub == 5):
		_spawn_drum("tom", 0.155 * _env_storm, -0.35 if sub == 0 else 0.35, 0.0, 0.68 if sub == 0 else 0.86)

	# Driving Sonic / Metal Octave Bass
	if e < 0.28:
		if sub == 0:
			_spawn_note("bass", bass_root + 12, beat_dur * 2.8, 0.14, -0.05)
		elif sub == 4:
			_spawn_note("bass", bass_root + 19, beat_dur * 1.9, 0.095, 0.06)
	else:
		var rb_amp := lerpf(0.092, 0.148, e) * (1.12 if is_chorus else 0.96)
		var rb_note := bass_root + (12 if (sub % 2 == 1) else 0)
		if sub == 5:
			rb_note = bass_root + 7
		elif sub == 7:
			rb_note = bass_root + 12
		var accent := 1.18 if (sub == 0 or sub == 4) else (0.95 if (sub % 2 == 0) else 0.84)
		_spawn_note("rbass", rb_note, beat_dur * 0.56, rb_amp * accent, 0.0)

	# Heavy Twin-Tracked Power Chords & Galloping Metal Chugs
	if e > 0.20:
		var g_lvl := smoothstep(0.20, 0.86, e) * (1.22 if is_chorus else 0.95) * (1.0 + _env_gale * 0.20)
		if sub == 0 or (sub == 4 and (is_chorus or e > 0.42 or is_gothic)):
			var pan_s := -0.64 if sub == 0 else 0.64
			var ring_d := beat_dur * (2.2 if e > 0.56 else 1.45)
			_spawn_note("eguitar", power_root, ring_d, 0.118 * g_lvl, pan_s)
			_spawn_note("eguitar", power_root + 7, ring_d * 0.94, 0.082 * g_lvl, -pan_s)
		elif e > 0.34:
			_spawn_note("echug", power_root, beat_dur * 0.38, 0.072 * g_lvl * (1.0 if (sub % 2 == 0) else 0.82), -0.52 if (sub % 2 == 0) else 0.52)

	# Environment sparkles (water ripples, aurora bells, soaring harp/celesta)
	var arp_midi := int(arp[(sub + bar) % arp.size()])
	var arp_pan := -0.44 if (sub % 2 == 0) else 0.44
	if (_flight_mix > 0.12 or _env_alt > 0.55) and not is_gothic:
		_spawn_note("celesta" if (_arctic_mix > 0.52 or _env_snow > 0.35) else "harp", arp_midi + (12 if (sub == 3 or sub == 7) else 0), beat_dur * 1.35, 0.062 * maxf(_flight_mix, _env_alt * 0.55), arp_pan)
	if (_env_shore > 0.35 or _env_swim > 0.25) and (sub == 1 or sub == 5):
		_spawn_note("harp", arp_midi + 12, beat_dur * 1.6, 0.048 * maxf(_env_shore * 0.72, _env_swim), -arp_pan)
	if (_env_night > 0.55 or _env_snow > 0.45) and (sub == 3 or sub == 7):
		_spawn_note("celesta", arp_midi + 24, beat_dur * 2.1, 0.040 * maxf(_env_night * 0.70, _env_snow * 0.75), 0.58 if sub == 3 else -0.58)

	# Trans-Siberian Gothic Holiday Sleigh Bells!
	var sleigh_drive := maxf(_arctic_mix, maxf(_env_snow * 0.75, _env_deliver * 0.72))
	if sleigh_drive > 0.10:
		var sleigh_gain := pow(sleigh_drive, 1.05) * (0.82 + _flight_mix * 0.30 + e * 0.38)
		if sub % 2 == 0:
			_spawn_sleigh_bell(0.068 * sleigh_gain * (1.0 if (sub == 2 or sub == 6) else 0.76), 0.38 if (sub == 2 or sub == 6) else -0.34)
		elif _ema_speed > 5.5 or _flight_mix > 0.28 or e > 0.42:
			_spawn_sleigh_bell(0.046 * sleigh_gain, 0.26 if (sub == 3 or sub == 7) else -0.26)

	# Seed-Generated Progressive Melodies (indexed by active section 0..3!)
	var m_note := int(((mv["meadow"] as Array)[sec] as Array)[s8])
	if m_note >= 0 and meadow_mix > 0.04 and e < 0.70:
		_spawn_note("piano", m_note, beat_dur * 1.75, 0.122 * meadow_mix * (1.0 - e * 0.45), -0.10)

	var a_note := int(((mv["arctic"] as Array)[sec] as Array)[s8])
	if a_note >= 0 and sleigh_drive > 0.06:
		_spawn_note("celesta", a_note, beat_dur * 1.95, 0.118 * minf(arctic_ground_mix + sleigh_drive * (_flight_mix * 0.55 + e * 0.32), 1.22), 0.16)

	var f_note := int(((mv["flight"] as Array)[sec] as Array)[s8])
	if f_note >= 0 and (_flight_mix > 0.06 or _env_alt > 0.65):
		_spawn_note("flute", f_note, beat_dur * 2.55, 0.118 * maxf(_flight_mix, (_env_alt - 0.55) * 0.75) * (1.0 - e * 0.32), 0.05)

	if e > 0.30:
		var lead_lvl := smoothstep(0.30, 0.90, e) * (1.0 + _env_gale * 0.22)
		var lead_note := int(((mv["rock"] as Array)[sec] as Array)[s8])
		if lead_note >= 0:
			_spawn_note("shred", lead_note, beat_dur * (0.94 if is_gothic else 1.22), 0.122 * lead_lvl, -0.12)
			# Iconic diatonic Castlevania twin-guitar harmony!
			if is_chorus or e > 0.58 or _flight_mix > 0.42 or is_gothic:
				var harm_note := _diatonic_harmony(lead_note, is_hm)
				_spawn_note("shred", harm_note, beat_dur * 0.88, 0.068 * lead_lvl, 0.36)


func _process(delta: float) -> void:
	if _playback == null or music_volume <= 0.005:
		return

	var frames := _playback.get_frames_available()
	if frames <= 0:
		return

	var dt := _dt
	var beats_per_sec := _current_bpm / 60.0
	var pad_glide := 0.00048
	var is_goth_mv := (not _seed_suites.is_empty()) and bool(_seed_suites[_cur_movement]["gothic"])
	var pad_cut := lerpf(0.048, 0.158, clampf(_flight_mix * 0.50 + _env_alt * 0.35 + _env_gale * 0.35 + _energy_mix * 0.35, 0.0, 1.0))
	var pad_gain := 0.044 + _flight_mix * 0.020 + _env_night * 0.016 + _arctic_mix * 0.010
	var arctic_shimmer := clampf(_arctic_mix * 0.36 + _env_snow * 0.22 + _env_night * 0.18, 0.0, 0.65)
	var rev_fb := lerpf(0.28, 0.50, clampf(_env_night * 0.52 + _flight_mix * 0.38 + _env_swim * 0.32 + (0.28 if is_goth_mv else 0.0), 0.0, 1.0))
	var rev_wet := lerpf(0.24, 0.44, clampf(_env_night * 0.50 + _flight_mix * 0.35 + _env_swim * 0.32 + (0.18 if is_goth_mv else 0.0), 0.0, 1.0))

	for _i in range(frames):
		_beat_pos += beats_per_sec * dt
		var cur_step16 := int(floor(_beat_pos * 4.0))
		if cur_step16 != _step_idx:
			_step_idx = cur_step16
			_trigger_step_16(_step_idx)

		_kick_duck *= 0.9991

		_pad_lfo_t += dt
		var breath := (0.84 + 0.16 * sin(_pad_lfo_t * 0.42)) * (1.0 - _kick_duck * 0.58)
		var pad_sum_l := 0.0
		var pad_sum_r := 0.0
		for p in range(3):
			_pad_freqs[p] += (_pad_targets[p] - _pad_freqs[p]) * pad_glide
			var f: float = _pad_freqs[p]
			var ph_l: float = _pad_phases_l[p] + f * 0.9980 * TAU * dt
			var ph_r: float = _pad_phases_r[p] + f * 1.0020 * TAU * dt
			if ph_l > TAU:
				ph_l -= TAU
			if ph_r > TAU:
				ph_r -= TAU
			_pad_phases_l[p] = ph_l
			_pad_phases_r[p] = ph_r
			pad_sum_l += sin(ph_l) + sin(ph_l * 2.0) * (0.16 + arctic_shimmer * 0.22 + _energy_mix * 0.10)
			pad_sum_r += sin(ph_r) + sin(ph_r * 2.0) * (0.16 + arctic_shimmer * 0.22 + _energy_mix * 0.10)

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
			var send_rev := 0.80

			if kind == "kick":
				var kick_f := 44.0 + 136.0 * exp(-age * 44.0)
				ph += kick_f * TAU * dt
				var env := exp(-age * 18.0)
				var click := _fast_noise() * exp(-age * 225.0) * 0.36
				sig = _soft_tube((sin(ph) * env + click) * 1.28, 1.60) * amp
				send_rev = 0.06
			elif kind == "snare":
				var sn_f := 196.0 - 58.0 * minf(age * 18.0, 1.0)
				ph += sn_f * TAU * dt
				var body := sin(ph) * exp(-age * 26.0) * 0.58
				var n := _fast_noise()
				var hp: float = float(v["state"]) + (n - float(v["state"])) * 0.14
				v["state"] = hp
				var wire := (n - hp) * exp(-age * 20.0) * 0.94
				sig = _soft_tube(body + wire, 1.48) * amp
				send_rev = 0.44
			elif kind == "hat" or kind == "hat_open":
				ph += 5240.0 * TAU * dt
				var n := _fast_noise()
				var hp: float = float(v["state"]) + (n - float(v["state"])) * 0.44
				v["state"] = hp
				var dec := 54.0 if kind == "hat" else 10.5
				sig = ((n - hp) * 0.72 + sin(ph) * 0.18 + sin(ph * 1.37) * 0.14) * exp(-age * dec) * amp
				send_rev = 0.20
			elif kind == "crash":
				ph += 3520.0 * TAU * dt
				var n := _fast_noise()
				var hp: float = float(v["state"]) + (n - float(v["state"])) * 0.28
				var lp: float = float(v["state2"]) + ((n - hp) - float(v["state2"])) * 0.68
				v["state"] = hp
				v["state2"] = lp
				sig = (lp * 0.84 + sin(ph) * 0.12 + sin(ph * 1.43) * 0.08) * exp(-t * 3.5) * amp
				send_rev = 0.68
			elif kind == "tom":
				var tf := f * (0.64 + 0.56 * exp(-age * 20.0))
				ph += tf * TAU * dt
				var env := minf(age / 0.004, 1.0) * exp(-age * 11.0)
				sig = _soft_tube(sin(ph) * 0.88 + sin(ph * 1.52) * 0.22, 1.48) * env * amp
				send_rev = 0.36
			elif kind == "organ":
				ph += f * TAU * dt
				var draw := sin(ph * 0.5) * 0.36 + sin(ph) * 0.46 + sin(ph * 1.5) * 0.26 + sin(ph * 2.0) * 0.30 + sin(ph * 3.0) * 0.18 + sin(ph * 4.0) * 0.12
				var env := minf(age / 0.026, 1.0) * (1.0 - smoothstep(0.76, 1.0, t))
				var st1: float = float(v["state"]) + (draw - float(v["state"])) * 0.24
				v["state"] = st1
				sig = _soft_tube(st1 * 0.90, 1.55) * env * amp
				send_rev = 0.90
			elif kind == "harpsi":
				ph += f * TAU * dt
				var body_h := sin(ph) * 0.48 + sin(ph * 2.0) * 0.44 + sin(ph * 3.0) * 0.32 + sin(ph * 4.0) * 0.24 + sin(ph * 5.0) * 0.16
				var env := minf(age / 0.003, 1.0) * exp(-t * 5.2)
				var st1: float = float(v["state"]) + (body_h - float(v["state"])) * 0.50
				v["state"] = st1
				sig = st1 * env * amp
				send_rev = 0.65
			elif kind == "brass":
				var ph2: float = float(v["phase2"])
				ph += f * 0.996 * TAU * dt
				ph2 += f * 1.004 * TAU * dt
				v["phase2"] = ph2
				var raw_br := (sin(ph) + 0.6 * sin(ph * 2.0) + 0.38 * sin(ph * 3.0) + 0.22 * sin(ph * 4.0) + sin(ph2) + 0.55 * sin(ph2 * 2.0)) * 0.36
				var cut_b := lerpf(0.08, 0.38, exp(-t * 4.2))
				var st1: float = float(v["state"]) + (raw_br - float(v["state"])) * cut_b
				v["state"] = st1
				var env := minf(age / 0.012, 1.0) * exp(-t * 2.7)
				sig = _soft_tube(st1, 1.65) * env * amp
				send_rev = 0.58
			elif kind == "eguitar" or kind == "echug":
				var ph2: float = float(v["phase2"])
				ph += f * TAU * dt
				ph2 += f * 1.498 * TAU * dt
				v["phase2"] = ph2
				var raw_g := (sin(ph) + 0.58 * sin(ph * 2.0) + 0.36 * sin(ph * 3.0) + 0.22 * sin(ph * 4.0)) * 0.55
				raw_g += (sin(ph2) + 0.50 * sin(ph2 * 2.0) + 0.28 * sin(ph2 * 3.0)) * 0.44
				var driven := _soft_tube(raw_g, 4.1 if kind == "eguitar" else 4.4)
				var cab_cut := 0.27 if kind == "eguitar" else 0.17
				var st1: float = float(v["state"]) + (driven - float(v["state"])) * cab_cut
				var st2: float = float(v["state2"]) + (st1 - float(v["state2"])) * (cab_cut * 1.15)
				v["state"] = st1
				v["state2"] = st2
				var env := minf(age / 0.005, 1.0) * (exp(-t * 2.0) if kind == "eguitar" else exp(-t * 7.0))
				sig = st2 * env * amp
				send_rev = 0.50 if kind == "eguitar" else 0.20
			elif kind == "shred":
				var vib := 1.0 + sin(age * 7.0 * TAU) * 0.0074 * smoothstep(0.05, 0.25, t)
				ph += f * vib * TAU * dt
				var raw_l := sin(ph) + 0.70 * sin(ph * 2.0) + 0.46 * sin(ph * 3.0) + 0.28 * sin(ph * 4.0) + 0.16 * sin(ph * 5.0)
				var driven := _soft_tube(raw_l * 0.56, 5.0)
				var st1: float = float(v["state"]) + (driven - float(v["state"])) * 0.35
				var st2: float = float(v["state2"]) + (st1 - float(v["state2"])) * 0.40
				v["state"] = st1
				v["state2"] = st2
				var env := minf(age / 0.008, 1.0) * exp(-t * 1.85) * (1.0 - smoothstep(0.84, 1.0, t))
				sig = st2 * env * amp
				send_rev = 0.80
			elif kind == "rbass":
				ph += f * TAU * dt
				var raw_b := sin(ph) * 0.80 + sin(ph * 2.0) * 0.36 * exp(-t * 3.2) + sin(ph * 3.0) * 0.18 * exp(-t * 4.8)
				var env := minf(age / 0.005, 1.0) * exp(-t * 4.0)
				sig = _soft_tube(raw_b, 1.95) * env * amp * (1.0 - _kick_duck * 0.35)
				send_rev = 0.08
			elif kind == "piano":
				ph += f * TAU * dt
				var env := minf(age / 0.014, 1.0) * exp(-t * 3.1)
				sig = (sin(ph) * 0.78 + sin(ph * 2.0) * 0.16 * exp(-t * 5.0) + sin(ph * 3.0) * 0.06 * exp(-t * 7.5)) * env * amp
			elif kind == "harp":
				ph += f * TAU * dt
				var env := minf(age / 0.007, 1.0) * exp(-t * 3.8)
				sig = (sin(ph) * 0.74 + sin(ph * 2.0) * 0.20 * exp(-t * 6.0) + sin(ph * 3.0) * 0.06 * exp(-t * 9.0)) * env * amp
			elif kind == "celesta":
				ph += f * TAU * dt
				var env := minf(age / 0.005, 1.0) * exp(-t * 3.6)
				sig = (sin(ph) * 0.68 + sin(ph * 2.0) * 0.18 * exp(-t * 4.5) + sin(ph * 3.01) * 0.14 * exp(-t * 7.2)) * env * amp
			elif kind == "chime_bell":
				ph += f * TAU * dt
				var env := minf(age / 0.010, 1.0) * exp(-t * 2.7)
				sig = (sin(ph) * 0.64 + sin(ph * 2.0) * 0.22 * exp(-t * 3.8) + sin(ph * 2.76) * 0.14 * exp(-t * 6.2)) * env * amp
			elif kind == "flute":
				var vib := 1.0 + sin(age * 5.8 * TAU) * 0.0045 * smoothstep(0.08, 0.35, t)
				ph += f * vib * TAU * dt
				var env := sin(minf(t * 4.5, 1.0) * PI * 0.5) * exp(-t * 1.45) * (1.0 - smoothstep(0.82, 1.0, t))
				var breath_n := _fast_noise() * 0.045 * exp(-t * 3.0)
				sig = (sin(ph) * 0.84 + sin(ph * 2.0) * 0.11 + breath_n) * env * amp
			elif kind == "bass":
				ph += f * TAU * dt
				var env := minf(age / 0.016, 1.0) * exp(-t * 2.6)
				sig = (sin(ph) * 0.86 + sin(ph * 2.0) * 0.14 * exp(-t * 4.0)) * env * amp
				send_rev = 0.16
			elif kind == "sleigh":
				ph += f * TAU * dt
				var env := minf(age / 0.006, 1.0) * exp(-t * 6.0)
				var rings := sin(ph) * 0.36 + sin(ph * 1.21) * 0.30 + sin(ph * 1.45) * 0.22 + sin(ph * 1.71) * 0.18
				var n := _fast_noise()
				var hp_prev: float = float(v["state"]) + (n - float(v["state"])) * 0.35
				v["state"] = hp_prev
				sig = (rings * 0.62 + (n - hp_prev) * 0.52 * 0.38) * env * amp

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
		_dly_lp_l += (tap_l - _dly_lp_l) * 0.32
		_dly_lp_r += (tap_r - _dly_lp_r) * 0.32

		_dly_l[_dly_idx_l] = clampf(rev_in_l + _dly_lp_r * rev_fb, -1.25, 1.25)
		_dly_r[_dly_idx_r] = clampf(rev_in_r + _dly_lp_l * rev_fb, -1.25, 1.25)
		_dly_idx_l += 1
		if _dly_idx_l >= _dly_len_l:
			_dly_idx_l = 0
		_dly_idx_r += 1
		if _dly_idx_r >= _dly_len_r:
			_dly_idx_r = 0

		var out_l := dry_l + _dly_lp_l * rev_wet
		var out_r := dry_r + _dly_lp_r * rev_wet

		out_l = clampf(out_l * 1.24 / (1.0 + absf(out_l) * 0.58), -0.92, 0.92)
		out_r = clampf(out_r * 1.24 / (1.0 + absf(out_r) * 0.58), -0.92, 0.92)
		_playback.push_frame(Vector2(out_l, out_r))

	if _pad_lfo_t > 10000.0:
		_pad_lfo_t -= 10000.0
	if _beat_pos > 16384.0:
		_beat_pos -= 16384.0
