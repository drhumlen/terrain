class_name MusicSystem
extends Node

@export_range(0.0, 1.0) var music_volume: float = 0.58

var _player_stream: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _mix_rate: float = 22050.0
var _dt: float = 1.0 / 22050.0

# Continuous PRNG for silky sleigh-bell sparkle
var _rng_state: int = 1357924681

# Interactive musical state
var _target_arctic: float = 0.0
var _arctic_mix: float = 0.0

var _target_flight: float = 0.0
var _flight_mix: float = 0.0
var _was_airborne_music: bool = false
var _air_time: float = 0.0

# EMA-smoothed speed -> musical tempo (no jarring tempo swings!)
var _ema_speed: float = 0.0
var _current_bpm: float = 82.0
var _beat_pos: float = 0.0
var _step_idx: int = -1 # Eighth-note step counter (0..63 across 8 bars)
var _cur_bar: int = 0

# Warm evolving stereo pad voices (3 chord tones)
var _pad_freqs: Array[float] = [220.0, 329.63, 369.99]
var _pad_targets: Array[float] = [220.0, 329.63, 369.99]
var _pad_phases_l: Array[float] = [0.0, 0.0, 0.0]
var _pad_phases_r: Array[float] = [0.0, 0.0, 0.0]
var _pad_lp_l: float = 0.0
var _pad_lp_r: float = 0.0
var _pad_lfo_t: float = 0.0

# Polyphonic voice pool (capped cleanly for rock-solid FPS)
var _voices: Array[Dictionary] = []
const MAX_VOICES: int = 16

# Lightweight stereo ping-pong hall delay/reverb ring buffers
var _dly_l: PackedFloat32Array = PackedFloat32Array()
var _dly_r: PackedFloat32Array = PackedFloat32Array()
var _dly_len_l: int = 4189 # ~190 ms at 22050 Hz (prime-ish to avoid metallic ringing)
var _dly_len_r: int = 5623 # ~255 ms at 22050 Hz
var _dly_idx_l: int = 0
var _dly_idx_r: int = 0
var _dly_lp_l: float = 0.0
var _dly_lp_r: float = 0.0

# Shared D Major harmonic progression (8 bars, 4 beats/bar = 64 eighth notes)
# Because Meadow, Arctic, and Flight share this exact chord spine, crossfades
# are always 100% harmonically seamless and consonant!
const CHORDS: Array[Dictionary] = [
	{"bass": 50, "pad": [57, 64, 66], "arp": [62, 66, 69, 76, 74]}, # Dmaj9
	{"bass": 47, "pad": [54, 61, 62], "arp": [59, 62, 66, 73, 69]}, # Bm9
	{"bass": 43, "pad": [50, 54, 57], "arp": [55, 59, 62, 66, 69]}, # Gmaj7
	{"bass": 45, "pad": [52, 61, 64], "arp": [57, 62, 64, 73, 76]}, # A6sus4 -> A
	{"bass": 50, "pad": [57, 64, 66], "arp": [62, 66, 69, 74, 78]}, # Dmaj9
	{"bass": 42, "pad": [49, 52, 57], "arp": [54, 57, 61, 64, 69]}, # F#m7
	{"bass": 43, "pad": [50, 54, 59], "arp": [55, 59, 62, 66, 71]}, # Gmaj7
	{"bass": 40, "pad": [47, 55, 61], "arp": [52, 55, 59, 64, 73]}, # Em9 -> A7
]

# 1. Warm pastoral meadow melody (64 eighth-note steps, -1 = rest)
const MELODY_MEADOW: Array[int] = [
	66, -1, 69, -1, 71, -1, 69, 66, # Dmaj9
	64, -1, -1, 62, 66, -1, -1, -1, # Bm9
	71, -1, 74, -1, 69, -1, 66, -1, # Gmaj7
	64, -1, 66, 64, 61, -1, -1, -1, # A
	66, -1, 69, -1, 74, -1, 73, 69, # Dmaj9
	69, -1, -1, 66, 64, -1, -1, -1, # F#m7
	67, -1, 71, -1, 69, -1, 66, 62, # Gmaj7
	64, -1, 67, -1, 64, -1, 61, -1, # Em/A
]

# 2. Sparkling winter / Christmas music-box melody (original carol motif in D major)
const MELODY_ARCTIC: Array[int] = [
	81, -1, 78, -1, 76, 74, 69, -1, # Dmaj9
	74, -1, 78, -1, 76, -1, 73, -1, # Bm9
	71, -1, 79, -1, 78, 74, 71, -1, # Gmaj7
	76, -1, 81, -1, 79, 78, 76, -1, # A
	78, -1, 81, -1, 83, 81, 78, -1, # Dmaj9
	81, -1, 73, -1, 78, -1, 76, -1, # F#m7
	74, -1, 83, -1, 81, -1, 78, 74, # Gmaj7
	79, -1, 76, -1, 73, -1, 74, -1, # Em/A
]

# 3. Soaring airborne gliding theme (expansive open-sky flute/ocarina contour)
const MELODY_FLIGHT: Array[int] = [
	69, -1, -1, 74, 76, -1, 78, -1, # Dmaj9
	78, -1, -1, -1, -1, 76, 74, -1, # Bm9
	79, -1, -1, 78, 76, -1, 74, -1, # Gmaj7
	76, -1, -1, -1, -1, 69, 73, -1, # A
	74, -1, -1, 78, 81, -1, -1, -1, # Dmaj9
	78, -1, 76, -1, 73, -1, -1, -1, # F#m7
	71, -1, -1, 74, 79, -1, 78, -1, # Gmaj7
	76, -1, -1, 73, 74, -1, -1, -1, # Em/A
]


func _ready() -> void:
	_dly_l.resize(_dly_len_l)
	_dly_r.resize(_dly_len_r)
	_dly_l.fill(0.0)
	_dly_r.fill(0.0)
	_apply_bar_chord(0)
	for i in range(3):
		_pad_freqs[i] = _pad_targets[i]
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


func set_volume(val: float) -> void:
	music_volume = clampf(val, 0.0, 1.0)
	if _player_stream != null:
		_player_stream.volume_db = linear_to_db(maxf(music_volume, 0.0005))
		_player_stream.stream_paused = music_volume <= 0.005


func update_state(north_progress: float, speed_ms: float, is_airborne_glide: bool, is_grounded: bool, is_swimming: bool, delta: float) -> void:
	# 1. Arctic / Christmas blend follows player latitude toward the North Pole
	_target_arctic = smoothstep(0.10, 0.88, clampf(north_progress, 0.0, 1.0))

	# 2. Airborne flight theme triggers on gliding/flying or sustained cliff jumps
	if not is_grounded and not is_swimming:
		_air_time += delta
	else:
		_air_time = 0.0

	var want_flight := is_airborne_glide or (_air_time > 0.35)
	_target_flight = 1.0 if want_flight else 0.0

	# Trigger a delicate rising wind-harp glissando right as you lift off into flight!
	if want_flight and not _was_airborne_music and music_volume > 0.01:
		_spawn_lift_glissando()
	_was_airborne_music = want_flight

	# Smooth crossfade envelopes (slow enough to feel orchestral & magical)
	var arctic_alpha := 1.0 - exp(-delta / 2.4)
	_arctic_mix += (_target_arctic - _arctic_mix) * arctic_alpha

	var flight_tau := 0.85 if _target_flight > _flight_mix else 1.45
	var flight_alpha := 1.0 - exp(-delta / flight_tau)
	_flight_mix += (_target_flight - _flight_mix) * flight_alpha

	# 3. Two-stage EMA smoothing from movement speed -> musical tempo (BPM)
	var clamped_spd := clampf(speed_ms, 0.0, 34.0)
	var spd_alpha := 1.0 - exp(-delta / 2.2)
	_ema_speed += (clamped_spd - _ema_speed) * spd_alpha

	# Map smoothed speed smoothly: 0 m/s -> 78 BPM, 6 m/s -> 90, 13 m/s -> 108, 30+ m/s -> 134
	var target_bpm := 78.0 + clampf(_ema_speed / 28.0, 0.0, 1.0) * 56.0
	target_bpm += _flight_mix * 4.0 # Subtle buoyant breeze lift while airborne
	target_bpm = clampf(target_bpm, 76.0, 136.0)

	var bpm_alpha := 1.0 - exp(-delta / 1.15)
	_current_bpm += (target_bpm - _current_bpm) * bpm_alpha


func get_status_label() -> String:
	var region := "Meadow"
	if _arctic_mix >= 0.72:
		region = "North Pole"
	elif _arctic_mix >= 0.34:
		region = "Frostland"
	var state := "Flight" if _flight_mix >= 0.45 else region
	if _flight_mix >= 0.45 and _arctic_mix >= 0.45:
		state = "Arctic Flight"
	return "♪ %s  •  %d BPM" % [state, int(round(_current_bpm))]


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
	var chord: Dictionary = CHORDS[bar_idx % CHORDS.size()]
	var pad_notes: Array = chord["pad"]
	for i in range(3):
		_pad_targets[i] = _midi_to_hz(int(pad_notes[i]))


func _add_voice(v: Dictionary) -> void:
	if _voices.size() >= MAX_VOICES:
		# Softly steal the quietest / oldest non-bell voice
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
		"dur": 0.14,
		"amp": amp,
		"pan_l": pan_l,
		"pan_r": pan_r,
		"phase": 0.0,
		"state": 0.0,
		"state2": 0.0,
	})


func _spawn_lift_glissando() -> void:
	var chord: Dictionary = CHORDS[_cur_bar % CHORDS.size()]
	var arp: Array = chord["arp"]
	for i in range(arp.size()):
		var note := int(arp[i]) + (12 if i >= 3 else 0)
		var kind := "celesta" if _arctic_mix > 0.55 else "harp"
		_spawn_note(kind, note, 1.35, 0.072, lerpf(-0.55, 0.55, float(i) / 4.0), float(i) * 0.062)


func _trigger_step(step: int) -> void:
	var s := step % 64
	var bar := int(s / 8)
	var sub := s % 8 # 0..7 eighth notes within the bar
	_cur_bar = bar

	var chord: Dictionary = CHORDS[bar]
	var arp: Array = chord["arp"]
	var ground_mix := 1.0 - _flight_mix
	var meadow_mix := (1.0 - _arctic_mix) * ground_mix
	var arctic_ground_mix := _arctic_mix * ground_mix
	var beat_dur := 60.0 / maxf(_current_bpm, 40.0)

	# 1. Chord pad glides cleanly on each bar downbeat
	if sub == 0:
		_apply_bar_chord(bar)
		# Soft woody bass anchor on downbeat
		var bass_midi := int(chord["bass"])
		_spawn_note("bass", bass_midi, beat_dur * 2.8, 0.145, -0.05)

		# Cathedral winter bell chime gently announces each bar near the North Pole
		if _arctic_mix > 0.25:
			_spawn_note("chime_bell", bass_midi + 24, beat_dur * 3.8, 0.062 * _arctic_mix, 0.18 if (bar % 2 == 0) else -0.18)

	# Secondary gentle bass root-fifth pulse on beat 3
	if sub == 4:
		var fifth_midi := int(chord["bass"]) + 7
		var bass_amp := 0.095 if _flight_mix < 0.5 else 0.115
		_spawn_note("bass", fifth_midi, beat_dur * 1.9, bass_amp, 0.06)

	# 2. Gentle rolling arpeggio accompaniment (speeds up & spreads wider during flight!)
	var arp_midi := int(arp[(sub + bar) % arp.size()])
	var arp_pan := -0.42 if (sub % 2 == 0) else 0.42
	if _flight_mix > 0.12:
		# Skyward cascading harp/chime 8th notes create exhilarating airborne motion
		var sky_note := arp_midi + (12 if (sub == 3 or sub == 7) else 0)
		var sky_kind := "celesta" if _arctic_mix > 0.58 else "harp"
		_spawn_note(sky_kind, sky_note, beat_dur * 1.45, 0.072 * _flight_mix, arp_pan)
	if ground_mix > 0.15 and (sub % 2 == 0):
		var g_kind := "celesta" if _arctic_mix > 0.52 else "harp"
		var g_note := arp_midi + (12 if _arctic_mix > 0.55 else 0)
		_spawn_note(g_kind, g_note, beat_dur * 1.85, 0.062 * ground_mix, arp_pan * 0.85)

	# 3. Festive sleigh bells awaken smoothly as you journey north into the snow!
	if _arctic_mix > 0.10:
		var sleigh_gain := pow(_arctic_mix, 1.05) * (0.78 + _flight_mix * 0.35)
		if sub == 0 or sub == 2 or sub == 4 or sub == 6:
			var accent := 1.0 if (sub == 2 or sub == 6) else 0.72
			_spawn_sleigh_bell(0.068 * sleigh_gain * accent, 0.38 if (sub == 2 or sub == 6) else -0.32)
		elif (_ema_speed > 7.5 or _flight_mix > 0.35) and (sub == 3 or sub == 7):
			# Joyful upbeat double-jingle when dashing or soaring through the Arctic!
			_spawn_sleigh_bell(0.044 * sleigh_gain, 0.25 if sub == 3 else -0.25)

	# 4. Interactive Crossfading Melodies (shared D Major spine!)
	var m_note := MELODY_MEADOW[s]
	if m_note >= 0 and meadow_mix > 0.04:
		_spawn_note("piano", m_note, beat_dur * 1.95, 0.148 * meadow_mix, -0.10)

	var a_note := MELODY_ARCTIC[s]
	if a_note >= 0 and _arctic_mix > 0.06:
		# Keep a delicate winter sparkle even while flying over the North Pole!
		var a_weight := arctic_ground_mix + (_arctic_mix * _flight_mix * 0.55)
		_spawn_note("celesta", a_note, beat_dur * 2.15, 0.125 * a_weight, 0.14)

	var f_note := MELODY_FLIGHT[s]
	if f_note >= 0 and _flight_mix > 0.06:
		# Soaring pan-flute/ocarina lead rising above the clouds (stays warm while celesta sparkles high)
		_spawn_note("flute", f_note, beat_dur * 2.85, 0.142 * _flight_mix, 0.05)


func _process(delta: float) -> void:
	if _playback == null or music_volume <= 0.005:
		return

	var frames := _playback.get_frames_available()
	if frames <= 0:
		return

	var dt := _dt
	var beats_per_sec := _current_bpm / 60.0
	var pad_glide := 0.00045
	var pad_cut := lerpf(0.045, 0.105, clampf(_flight_mix * 0.7 + _arctic_mix * 0.35, 0.0, 1.0))
	var pad_gain := 0.052 + _flight_mix * 0.022 + _arctic_mix * 0.012
	var arctic_shimmer := _arctic_mix * 0.38
	var rev_fb := lerpf(0.32, 0.44, clampf(_flight_mix * 0.65 + _arctic_mix * 0.5, 0.0, 1.0))
	var rev_wet := lerpf(0.28, 0.42, clampf(_flight_mix * 0.6 + _arctic_mix * 0.45, 0.0, 1.0))

	for _i in range(frames):
		# Advance musical clock in eighth notes
		_beat_pos += beats_per_sec * dt
		var cur_step := int(floor(_beat_pos * 2.0))
		if cur_step != _step_idx:
			_step_idx = cur_step
			_trigger_step(_step_idx)

		# 1. Warm evolving stereo pad (shifts smoothly: warm strings -> frosty choir -> open sky!)
		_pad_lfo_t += dt
		var breath := 0.80 + 0.20 * sin(_pad_lfo_t * 0.38)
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
			pad_sum_l += sin(ph_l) + sin(ph_l * 2.0) * (0.14 + arctic_shimmer * 0.22)
			pad_sum_r += sin(ph_r) + sin(ph_r * 2.0) * (0.14 + arctic_shimmer * 0.22)

		_pad_lp_l += (pad_sum_l - _pad_lp_l) * pad_cut
		_pad_lp_r += (pad_sum_r - _pad_lp_r) * pad_cut
		var dry_l := _pad_lp_l * pad_gain * breath
		var dry_r := _pad_lp_r * pad_gain * breath

		# 2. Polyphonic voices (felt piano, harp, music-box celesta, soaring flute, sleigh bells, bass)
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

			if kind == "piano":
				# Warm felt piano: soft round attack, gentle woody 2nd/3rd harmonics
				ph += f * TAU * dt
				var env := minf(age / 0.016, 1.0) * exp(-t * 3.1)
				sig = (sin(ph) * 0.78 + sin(ph * 2.0) * 0.16 * exp(-t * 5.0) + sin(ph * 3.0) * 0.06 * exp(-t * 7.5)) * env * amp
			elif kind == "harp":
				# Crisp singing harp pluck with delicate crystalline tail
				ph += f * TAU * dt
				var env := minf(age / 0.008, 1.0) * exp(-t * 3.8)
				sig = (sin(ph) * 0.74 + sin(ph * 2.0) * 0.20 * exp(-t * 6.0) + sin(ph * 3.0) * 0.06 * exp(-t * 9.0)) * env * amp
			elif kind == "celesta":
				# Sparkling winter music-box bell!
				ph += f * TAU * dt
				var env := minf(age / 0.006, 1.0) * exp(-t * 3.6)
				sig = (sin(ph) * 0.68 + sin(ph * 2.0) * 0.18 * exp(-t * 4.5) + sin(ph * 3.01) * 0.14 * exp(-t * 7.2)) * env * amp
			elif kind == "chime_bell":
				# Deep resonant cathedral/holiday chime on Arctic bar downbeats
				ph += f * TAU * dt
				var env := minf(age / 0.012, 1.0) * exp(-t * 2.8)
				sig = (sin(ph) * 0.64 + sin(ph * 2.0) * 0.22 * exp(-t * 3.8) + sin(ph * 2.76) * 0.14 * exp(-t * 6.2)) * env * amp
			elif kind == "flute":
				# Expressive soaring pan-flute / ocarina lead with gentle wind vibrato
				var vib := 1.0 + sin(age * 5.6 * TAU) * 0.0045 * smoothstep(0.08, 0.35, t)
				ph += f * vib * TAU * dt
				var env := sin(minf(t * 4.5, 1.0) * PI * 0.5) * exp(-t * 1.45) * (1.0 - smoothstep(0.82, 1.0, t))
				var breath_n := _fast_noise() * 0.045 * exp(-t * 3.0)
				sig = (sin(ph) * 0.84 + sin(ph * 2.0) * 0.11 + breath_n) * env * amp
			elif kind == "bass":
				# Soft warm acoustic upright/pluck bass anchoring the progression
				ph += f * TAU * dt
				var env := minf(age / 0.018, 1.0) * exp(-t * 2.6)
				sig = (sin(ph) * 0.86 + sin(ph * 2.0) * 0.14 * exp(-t * 4.0)) * env * amp
			elif kind == "sleigh":
				# Shimmering festive metallic sleigh bells!
				ph += f * TAU * dt
				var env := minf(age / 0.007, 1.0) * exp(-t * 5.8)
				var rings := sin(ph) * 0.36 + sin(ph * 1.21) * 0.30 + sin(ph * 1.45) * 0.22 + sin(ph * 1.71) * 0.18
				var n := _fast_noise()
				var hp_prev: float = float(v["state"])
				hp_prev += (n - hp_prev) * 0.35
				v["state"] = hp_prev
				var crisp := (n - hp_prev) * 0.52
				sig = (rings * 0.62 + crisp * 0.38) * env * amp

			v["phase"] = ph
			v["age"] = age
			dry_l += sig * float(v["pan_l"])
			dry_r += sig * float(v["pan_r"])
			j -= 1

		# 3. Lush stereo ping-pong hall delay/reverb (gives cinematic depth for almost zero CPU)
		var tap_l := _dly_l[_dly_idx_l]
		var tap_r := _dly_r[_dly_idx_r]
		_dly_lp_l += (tap_l - _dly_lp_l) * 0.30
		_dly_lp_r += (tap_r - _dly_lp_r) * 0.30

		_dly_l[_dly_idx_l] = dry_l + _dly_lp_r * rev_fb
		_dly_r[_dly_idx_r] = dry_r + _dly_lp_l * rev_fb
		_dly_idx_l += 1
		if _dly_idx_l >= _dly_len_l:
			_dly_idx_l = 0
		_dly_idx_r += 1
		if _dly_idx_r >= _dly_len_r:
			_dly_idx_r = 0

		var out_l := dry_l + _dly_lp_l * rev_wet
		var out_r := dry_r + _dly_lp_r * rev_wet

		# Warm soft-clip limiter so layered chords & sleigh bells never harshly clip
		out_l = clampf(out_l * 1.15 / (1.0 + absf(out_l) * 0.45), -0.88, 0.88)
		out_r = clampf(out_r * 1.15 / (1.0 + absf(out_r) * 0.45), -0.88, 0.88)
		_playback.push_frame(Vector2(out_l, out_r))

	if _pad_lfo_t > 10000.0:
		_pad_lfo_t -= 10000.0
	if _beat_pos > 16384.0:
		_beat_pos -= 16384.0
