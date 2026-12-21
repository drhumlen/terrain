class_name MusicSystem
extends Node

@export_range(0.0, 1.0) var music_volume: float = 0.62
@export_range(0.0, 1.5) var rock_drive: float = 1.0

var _player_stream: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _mix_rate: float = 22050.0
var _dt: float = 1.0 / 22050.0

# Continuous PRNG for drums, sleigh-bell sparkle & filtered air
var _rng_state: int = 1357924681

# Interactive musical state
var _target_arctic: float = 0.0
var _arctic_mix: float = 0.0

var _target_flight: float = 0.0
var _flight_mix: float = 0.0
var _was_airborne_music: bool = false
var _air_time: float = 0.0

# Dynamic Rock Energy (0 = serene cozy acoustic -> 1 = full rock-orchestral overdrive!)
var _energy_mix: float = 0.18
var _target_energy: float = 0.18
var _kick_duck: float = 0.0 # Subtle sidechain pump on pads & bass when kick hits

# EMA-smoothed speed -> musical tempo (no jarring tempo swings!)
var _ema_speed: float = 0.0
var _current_bpm: float = 86.0
var _beat_pos: float = 0.0
var _step_idx: int = -1 # Continuous 8th-note step counter
var _cur_bar: int = 0
var _cur_section: int = 0 # 0 = A (Verse/Explore), 1 = B (Chorus/Peak)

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
const MAX_VOICES: int = 24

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
# Meadow, Arctic Christmas, Flight, and Rock layers all lock onto this exact spine
# so every crossfade & overdrive swell stays 100% harmonically tight!
const CHORDS: Array[Dictionary] = [
	{"bass": 38, "pad": [57, 64, 66], "arp": [62, 66, 69, 76, 74], "power": 50}, # Dmaj9 / D5
	{"bass": 35, "pad": [54, 61, 62], "arp": [59, 62, 66, 73, 69], "power": 47}, # Bm9 / B5
	{"bass": 43, "pad": [50, 54, 57], "arp": [55, 59, 62, 66, 69], "power": 43}, # Gmaj7 / G5
	{"bass": 45, "pad": [52, 61, 64], "arp": [57, 62, 64, 73, 76], "power": 45}, # A6sus4 -> A5
	{"bass": 38, "pad": [57, 64, 66], "arp": [62, 66, 69, 74, 78], "power": 50}, # Dmaj9 / D5
	{"bass": 42, "pad": [49, 52, 57], "arp": [54, 57, 61, 64, 69], "power": 42}, # F#m7 / F#5
	{"bass": 43, "pad": [50, 54, 59], "arp": [55, 59, 62, 66, 71], "power": 43}, # Gmaj7 / G5
	{"bass": 40, "pad": [47, 55, 61], "arp": [52, 55, 59, 64, 73], "power": 40}, # Em9 -> A7 / E5
]

# 1. Warm pastoral meadow melody (64 eighth-note steps, -1 = rest)
const MELODY_MEADOW: Array[int] = [
	66, -1, 69, -1, 71, -1, 69, 66, # D
	64, -1, -1, 62, 66, -1, -1, -1, # Bm
	71, -1, 74, -1, 69, -1, 66, -1, # G
	64, -1, 66, 64, 61, -1, -1, -1, # A
	66, -1, 69, -1, 74, -1, 73, 69, # D
	69, -1, -1, 66, 64, -1, -1, -1, # F#m
	67, -1, 71, -1, 69, -1, 66, 62, # G
	64, -1, 67, -1, 64, -1, 61, -1, # Em/A
]

# 2. Sparkling winter / Christmas music-box melody (carol-inspired D major motif)
const MELODY_ARCTIC: Array[int] = [
	81, -1, 78, -1, 76, 74, 69, -1, # D
	74, -1, 78, -1, 76, -1, 73, -1, # Bm
	71, -1, 79, -1, 78, 74, 71, -1, # G
	76, -1, 81, -1, 79, 78, 76, -1, # A
	78, -1, 81, -1, 83, 81, 78, -1, # D
	81, -1, 73, -1, 78, -1, 76, -1, # F#m
	74, -1, 83, -1, 81, -1, 78, 74, # G
	79, -1, 76, -1, 73, -1, 74, -1, # Em/A
]

# 3. Soaring airborne gliding theme (expansive open-sky flute/lead contour)
const MELODY_FLIGHT: Array[int] = [
	69, -1, -1, 74, 76, -1, 78, -1, # D
	78, -1, -1, -1, -1, 76, 74, -1, # Bm
	79, -1, -1, 78, 76, -1, 74, -1, # G
	76, -1, -1, -1, -1, 69, 73, -1, # A
	74, -1, -1, 78, 81, -1, -1, -1, # D
	78, -1, 76, -1, 73, -1, -1, -1, # F#m
	71, -1, -1, 74, 79, -1, 78, -1, # G
	76, -1, -1, 73, 74, -1, -1, -1, # Em/A
]

# 4. Anthemic rock chorus counter-riff (soaring Trans-Siberian / adventure lead!)
const MELODY_ROCK: Array[int] = [
	74, -1, 74, 76, 78, -1, 74, -1, # D
	78, -1, 76, 74, 73, -1, 69, -1, # Bm
	71, -1, 74, -1, 79, -1, 78, 74, # G
	76, -1, 76, 78, 76, -1, 73, -1, # A
	74, -1, 78, -1, 81, -1, 78, 74, # D
	81, -1, 78, 76, 73, -1, -1, -1, # F#m
	71, -1, 74, 78, 79, -1, 78, 76, # G
	76, -1, 73, 69, 74, -1, -1, -1, # Em/A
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


func set_rock_drive(val: float) -> void:
	rock_drive = clampf(val, 0.0, 1.5)


func update_state(north_progress: float, speed_ms: float, is_airborne_glide: bool, is_grounded: bool, is_swimming: bool, delta: float, is_action_boost: bool = false) -> void:
	# 1. Arctic / Christmas blend follows player latitude toward the North Pole
	_target_arctic = smoothstep(0.10, 0.88, clampf(north_progress, 0.0, 1.0))

	# 2. Airborne flight theme triggers on gliding/flying or sustained cliff jumps
	if not is_grounded and not is_swimming:
		_air_time += delta
	else:
		_air_time = 0.0

	var want_flight := is_airborne_glide or (_air_time > 0.35)
	_target_flight = 1.0 if want_flight else 0.0

	# Dramatic lift-off flourish: rising harp glissando + crash cymbal swell when rocking!
	if want_flight and not _was_airborne_music and music_volume > 0.01:
		_spawn_lift_glissando()
		if _energy_mix > 0.25 or rock_drive > 0.45:
			_spawn_drum("crash", 0.14 * clampf(0.45 + rock_drive * 0.55, 0.0, 1.15), 0.18)
	_was_airborne_music = want_flight

	# Smooth crossfade envelopes
	var arctic_alpha := 1.0 - exp(-delta / 2.4)
	_arctic_mix += (_target_arctic - _arctic_mix) * arctic_alpha

	var flight_tau := 0.80 if _target_flight > _flight_mix else 1.45
	var flight_alpha := 1.0 - exp(-delta / flight_tau)
	_flight_mix += (_target_flight - _flight_mix) * flight_alpha

	# 3. Two-stage EMA smoothing from movement speed -> musical tempo (BPM)
	var clamped_spd := clampf(speed_ms, 0.0, 34.0)
	var spd_alpha := 1.0 - exp(-delta / 2.1)
	_ema_speed += (clamped_spd - _ema_speed) * spd_alpha

	# Dynamic rock energy rises organically with speed, gliding, sprinting/sliding & rock_drive dial
	var raw_energy := clampf(_ema_speed / 15.0, 0.0, 1.0)
	if want_flight:
		raw_energy = maxf(raw_energy, 0.58)
	if is_action_boost:
		raw_energy = maxf(raw_energy, 0.66)
	raw_energy = clampf(0.14 + raw_energy * 0.86, 0.0, 1.0)
	# Allow rock_drive slider (0.0 = pure acoustic, 1.0 = dynamic, 1.5 = cranked!)
	_target_energy = clampf(raw_energy * rock_drive, 0.0, 1.0)
	if rock_drive > 1.0:
		_target_energy = clampf(lerpf(_target_energy, 1.0, (rock_drive - 1.0) * 1.4), 0.0, 1.0)

	var energy_tau := 0.9 if _target_energy > _energy_mix else 1.65
	_energy_mix += (_target_energy - _energy_mix) * (1.0 - exp(-delta / energy_tau))

	# Map smoothed speed smoothly: 0 m/s -> 82 BPM, 6 m/s -> 95, 13 m/s -> 114, 28+ m/s -> 142
	var target_bpm := 82.0 + clampf(_ema_speed / 26.0, 0.0, 1.0) * 56.0
	target_bpm += _flight_mix * 5.0
	target_bpm += _energy_mix * 4.0
	target_bpm = clampf(target_bpm, 78.0, 144.0)

	var bpm_alpha := 1.0 - exp(-delta / 1.15)
	_current_bpm += (target_bpm - _current_bpm) * bpm_alpha


func get_status_label() -> String:
	var region := "Meadow"
	if _arctic_mix >= 0.72:
		region = "North Pole"
	elif _arctic_mix >= 0.34:
		region = "Frostland"
	var flavor := ""
	if _energy_mix >= 0.68:
		flavor = " Rock"
	elif _energy_mix >= 0.36:
		flavor = " Pulse"
	var state := region + flavor
	if _flight_mix >= 0.45:
		if _arctic_mix >= 0.45:
			state = "Arctic" + flavor + " Flight"
		else:
			state = "Sky" + flavor + " Flight"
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


func _soft_tube(x: float, drive: float) -> float:
	# Smooth warm tube-style waveshaper (rich harmonic grit, zero harsh digital fuzz)
	var d := x * drive
	return d / (1.0 + absf(d) * 0.85)


func _apply_bar_chord(bar_idx: int) -> void:
	var chord: Dictionary = CHORDS[bar_idx % CHORDS.size()]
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
	var dur := 0.24
	if kind == "kick":
		dur = 0.22
	elif kind == "snare":
		dur = 0.20
	elif kind == "hat":
		dur = 0.065
	elif kind == "hat_open":
		dur = 0.24
	elif kind == "crash":
		dur = 1.45
	elif kind == "tom":
		dur = 0.28
	_add_voice({
		"kind": kind,
		"freq": 155.0 * pitch_mult,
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
		"dur": 0.135,
		"amp": amp,
		"pan_l": pan_l,
		"pan_r": pan_r,
		"phase": 0.0,
		"phase2": 0.0,
		"state": 0.0,
		"state2": 0.0,
	})


func _spawn_lift_glissando() -> void:
	var chord: Dictionary = CHORDS[_cur_bar % CHORDS.size()]
	var arp: Array = chord["arp"]
	for i in range(arp.size()):
		var note := int(arp[i]) + (12 if i >= 3 else 0)
		var kind := "celesta" if _arctic_mix > 0.55 else "harp"
		_spawn_note(kind, note, 1.35, 0.068, lerpf(-0.55, 0.55, float(i) / 4.0), float(i) * 0.056)


func _trigger_step(step: int) -> void:
	var s := step % 64
	var bar := int(s / 8)
	var sub := s % 8 # 0..7 eighth notes within the bar
	_cur_bar = bar
	_cur_section = int(step / 64) % 2 # Alternates Verse (A) and Chorus (B)

	var chord: Dictionary = CHORDS[bar]
	var arp: Array = chord["arp"]
	var bass_root := int(chord["bass"])
	var power_root := int(chord["power"])
	var ground_mix := 1.0 - _flight_mix
	var meadow_mix := (1.0 - _arctic_mix) * ground_mix
	var arctic_ground_mix := _arctic_mix * ground_mix
	var e := _energy_mix
	var is_chorus := (_cur_section == 1)
	var beat_dur := 60.0 / maxf(_current_bpm, 40.0)
	var eighth_dur := beat_dur * 0.5

	# 1. Downbeat chord pad glide + dramatic chorus crash!
	if sub == 0:
		_apply_bar_chord(bar)
		if bar == 0 and e > 0.30:
			_spawn_drum("crash", 0.14 * e * (1.15 if is_chorus else 0.85), -0.22 if is_chorus else 0.22)
		elif bar == 4 and is_chorus and e > 0.45:
			_spawn_drum("crash", 0.11 * e, 0.28)

		# Cathedral winter bell chime gently rings over the North Pole downbeats
		if _arctic_mix > 0.25:
			_spawn_note("chime_bell", bass_root + 36, beat_dur * 3.8, 0.058 * _arctic_mix, 0.18 if (bar % 2 == 0) else -0.18)

	# 2. Driving Bass (blends smoothly from warm plucked acoustic -> tight picked rock bass!)
	if e < 0.34:
		if sub == 0:
			_spawn_note("bass", bass_root + 12, beat_dur * 2.8, 0.14, -0.05)
		elif sub == 4:
			_spawn_note("bass", bass_root + 19, beat_dur * 1.9, 0.095, 0.06)
	else:
		# Pumping driving 8th-note rock bassline locking tightly with kick!
		var rb_amp := lerpf(0.08, 0.135, e) * (1.08 if is_chorus else 0.96)
		var rb_note := bass_root + (12 if (sub == 3 or sub == 7) else 0)
		if sub == 5:
			rb_note = bass_root + 7 # Energetic fifth rock pickup
		var accent := 1.15 if (sub == 0 or sub == 4) else (0.95 if (sub % 2 == 0) else 0.72)
		_spawn_note("rbass", rb_note, eighth_dur * 1.18, rb_amp * accent, 0.0)

	# 3. Overdriven Twin-Tracked Electric Guitar Power Chords!
	# Emerges seamlessly as energy builds: palm-muted chugs -> wide ringing anthemic chords!
	if e > 0.26:
		var g_lvl := smoothstep(0.26, 0.92, e) * (1.12 if is_chorus else 0.88)
		if sub == 0:
			# Big ringing stereo power chord on the downbeat (root + 5th + warm cab)!
			var ring_dur := beat_dur * (2.6 if e > 0.62 else 1.55)
			_spawn_note("eguitar", power_root, ring_dur, 0.105 * g_lvl, -0.58)
			_spawn_note("eguitar", power_root + 7, ring_dur * 0.92, 0.072 * g_lvl, 0.58)
		elif sub == 4 and (is_chorus or e > 0.52):
			_spawn_note("eguitar", power_root, beat_dur * 1.8, 0.090 * g_lvl, 0.54)
			_spawn_note("eguitar", power_root + 7, beat_dur * 1.65, 0.062 * g_lvl, -0.54)
		elif e > 0.42 and (sub == 2 or sub == 3 or sub == 6 or sub == 7):
			# Tight rhythmic palm-muted chug driving momentum forward!
			var chug_amp := 0.056 * g_lvl * (1.0 if (sub == 2 or sub == 6) else 0.78)
			var chug_pan := -0.45 if (sub % 2 == 0) else 0.45
			_spawn_note("echug", power_root, eighth_dur * 0.78, chug_amp, chug_pan)

	# 4. Dynamic Live-Style Drum Kit (Kick, Snare, Hi-Hats & Turnaround Tom Fills!)
	if e > 0.20:
		var d_lvl := smoothstep(0.20, 0.85, e)
		# Kick pattern: heartbeat pulse -> full rock kick groove
		var want_kick := (sub == 0) or (sub == 4 and e > 0.34) or (sub == 3 and e > 0.64) or (sub == 6 and is_chorus and e > 0.55)
		if want_kick:
			var k_acc := 1.0 if sub == 0 else (0.86 if sub == 4 else 0.68)
			_spawn_drum("kick", 0.29 * d_lvl * k_acc, 0.0)
			_kick_duck = maxf(_kick_duck, 0.38 * d_lvl * k_acc)

		# Snare crack on backbeat 2 & 4 (sub 2 & 6)
		if e > 0.32 and (sub == 2 or sub == 6):
			var s_lvl := smoothstep(0.32, 0.80, e)
			_spawn_drum("snare", 0.175 * s_lvl * (1.08 if is_chorus else 0.94), 0.04)

		# Crisp driving hi-hats (8th notes, opening on chorus/high energy beats!)
		if e > 0.28:
			var h_lvl := smoothstep(0.28, 0.78, e)
			var h_acc := 1.0 if (sub % 2 == 0) else 0.64
			if is_chorus and e > 0.62 and sub == 6:
				_spawn_drum("hat_open", 0.088 * h_lvl, 0.32)
			else:
				_spawn_drum("hat", 0.072 * h_lvl * h_acc, 0.28 if (sub % 2 == 0) else -0.18)

		# Energetic drum tom fill on the last half of bar 7 to launch the next section!
		if bar == 7 and e > 0.45 and sub >= 4:
			var tom_pitches := [1.22, 1.08, 0.92, 0.78]
			var idx := sub - 4
			_spawn_drum("tom", 0.165 * d_lvl, lerpf(-0.45, 0.45, float(idx) / 3.0), 0.0, tom_pitches[idx])
			if sub == 7:
				_spawn_drum("snare", 0.14 * d_lvl, 0.08, eighth_dur * 0.45)

	# 5. Rolling arpeggio sparkles (harp / celesta weaving cleanly through the rock guitars!)
	var arp_midi := int(arp[(sub + bar) % arp.size()])
	var arp_pan := -0.42 if (sub % 2 == 0) else 0.42
	if _flight_mix > 0.12:
		var sky_note := arp_midi + (12 if (sub == 3 or sub == 7) else 0)
		var sky_kind := "celesta" if _arctic_mix > 0.56 else "harp"
		_spawn_note(sky_kind, sky_note, beat_dur * 1.4, 0.068 * _flight_mix, arp_pan)
	if ground_mix > 0.15 and (sub % 2 == 0):
		var g_kind := "celesta" if _arctic_mix > 0.52 else "harp"
		var g_note := arp_midi + (12 if _arctic_mix > 0.55 else 0)
		_spawn_note(g_kind, g_note, beat_dur * 1.8, 0.058 * ground_mix * (1.0 - e * 0.25), arp_pan * 0.85)

	# 6. Festive sleigh bells awaken smoothly heading north (Christmas Rock!)
	if _arctic_mix > 0.10:
		var sleigh_gain := pow(_arctic_mix, 1.05) * (0.78 + _flight_mix * 0.30 + e * 0.35)
		if sub == 0 or sub == 2 or sub == 4 or sub == 6:
			var accent := 1.0 if (sub == 2 or sub == 6) else 0.72
			_spawn_sleigh_bell(0.066 * sleigh_gain * accent, 0.38 if (sub == 2 or sub == 6) else -0.32)
		elif (_ema_speed > 6.5 or _flight_mix > 0.30 or e > 0.45) and (sub % 2 == 1):
			_spawn_sleigh_bell(0.044 * sleigh_gain, 0.25 if (sub == 3 or sub == 7) else -0.25)

	# 7. Interactive Crossfading Melodies + Singing Overdriven Lead Guitar!
	var m_note := MELODY_MEADOW[s]
	if m_note >= 0 and meadow_mix > 0.04:
		_spawn_note("piano", m_note, beat_dur * 1.9, 0.135 * meadow_mix * (1.0 - e * 0.35), -0.10)

	var a_note := MELODY_ARCTIC[s]
	if a_note >= 0 and _arctic_mix > 0.06:
		var a_weight := arctic_ground_mix + (_arctic_mix * _flight_mix * 0.55) + (_arctic_mix * e * 0.30)
		_spawn_note("celesta", a_note, beat_dur * 2.1, 0.118 * minf(a_weight, 1.15), 0.16)

	var f_note := MELODY_FLIGHT[s]
	if f_note >= 0 and _flight_mix > 0.06:
		_spawn_note("flute", f_note, beat_dur * 2.75, 0.128 * _flight_mix * (1.0 - e * 0.28), 0.05)

	# When rocking hard (sprinting, sliding, diving, flying!), unleash the soaring Lead Guitar!
	if e > 0.46:
		var lead_lvl := smoothstep(0.46, 0.96, e)
		var lead_note := MELODY_ROCK[s] if (is_chorus or e > 0.72) else (f_note if _flight_mix > 0.4 else (a_note - 12 if _arctic_mix > 0.58 else m_note))
		if lead_note >= 0:
			_spawn_note("elead", lead_note, beat_dur * 1.65, 0.112 * lead_lvl, -0.06)
			# Classic harmonized twin-lead third/fifth shimmer on high-energy chorus flights!
			if is_chorus and (e > 0.72 or _flight_mix > 0.55) and (sub == 0 or sub == 4):
				_spawn_note("elead", lead_note + 7, beat_dur * 1.45, 0.052 * lead_lvl, 0.36)


func _process(delta: float) -> void:
	if _playback == null or music_volume <= 0.005:
		return

	var frames := _playback.get_frames_available()
	if frames <= 0:
		return

	var dt := _dt
	var beats_per_sec := _current_bpm / 60.0
	var pad_glide := 0.00045
	var pad_cut := lerpf(0.045, 0.125, clampf(_flight_mix * 0.65 + _arctic_mix * 0.25 + _energy_mix * 0.35, 0.0, 1.0))
	var pad_gain := 0.048 + _flight_mix * 0.020 + _arctic_mix * 0.012
	var arctic_shimmer := _arctic_mix * 0.38
	var rev_fb := lerpf(0.30, 0.42, clampf(_flight_mix * 0.55 + _arctic_mix * 0.45, 0.0, 1.0))
	var rev_wet := lerpf(0.24, 0.38, clampf(_flight_mix * 0.5 + _arctic_mix * 0.4, 0.0, 1.0))

	for _i in range(frames):
		# Advance musical clock in eighth notes
		_beat_pos += beats_per_sec * dt
		var cur_step := int(floor(_beat_pos * 2.0))
		if cur_step != _step_idx:
			_step_idx = cur_step
			_trigger_step(_step_idx)

		# Smooth kick sidechain ducking recovery (~160 ms breathing pump!)
		_kick_duck *= 0.9992

		# 1. Warm evolving stereo pad (breathes subtly against the kick drum!)
		_pad_lfo_t += dt
		var breath := (0.82 + 0.18 * sin(_pad_lfo_t * 0.38)) * (1.0 - _kick_duck * 0.55)
		var pad_sum_l := 0.0
		var pad_sum_r := 0.0
		for p in range(3):
			_pad_freqs[p] += (_pad_targets[p] - _pad_freqs[p]) * pad_glide
			var f: float = _pad_freqs[p]
			var ph_l: float = _pad_phases_l[p] + f * 0.9982 * TAU * dt
			var ph_r: float = _pad_phases_r[p] + f * 1.0018 * TAU * dt
			if ph_l > TAU:
				ph_l -= TAU
			if ph_r > TAU:
				ph_r -= TAU
			_pad_phases_l[p] = ph_l
			_pad_phases_r[p] = ph_r
			pad_sum_l += sin(ph_l) + sin(ph_l * 2.0) * (0.14 + arctic_shimmer * 0.22 + _energy_mix * 0.08)
			pad_sum_r += sin(ph_r) + sin(ph_r * 2.0) * (0.14 + arctic_shimmer * 0.22 + _energy_mix * 0.08)

		_pad_lp_l += (pad_sum_l - _pad_lp_l) * pad_cut
		_pad_lp_r += (pad_sum_r - _pad_lp_r) * pad_cut
		var dry_l := _pad_lp_l * pad_gain * breath
		var dry_r := _pad_lp_r * pad_gain * breath
		var rev_in_l := dry_l
		var rev_in_r := dry_r

		# 2. Polyphonic voices (acoustic + rock kit + tube-driven guitars + winter bells)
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
			var send_rev := 0.85

			if kind == "kick":
				# Punchy analog-style rock kick drum (tight low-end thump + beater click)
				var kick_f := 46.0 + 115.0 * exp(-age * 36.0)
				ph += kick_f * TAU * dt
				var env := exp(-age * 16.5)
				var click := _fast_noise() * exp(-age * 190.0) * 0.28
				sig = _soft_tube((sin(ph) * env + click) * 1.15, 1.4) * amp
				send_rev = 0.08
			elif kind == "snare":
				# Snappy live-room rock snare (woody shell tone + crisp wire crack)
				var sn_f := 188.0 - 52.0 * minf(age * 16.0, 1.0)
				ph += sn_f * TAU * dt
				var body := sin(ph) * exp(-age * 24.0) * 0.56
				var n := _fast_noise()
				var hp: float = float(v["state"]) + (n - float(v["state"])) * 0.14
				v["state"] = hp
				var wire := (n - hp) * exp(-age * 19.0) * 0.88
				sig = _soft_tube(body + wire, 1.35) * amp
				send_rev = 0.42
			elif kind == "hat" or kind == "hat_open":
				# Crisp shimmering hi-hat metallic tick / open wash
				ph += 5120.0 * TAU * dt
				var n := _fast_noise()
				var hp: float = float(v["state"]) + (n - float(v["state"])) * 0.42
				v["state"] = hp
				var dec := 48.0 if kind == "hat" else 9.5
				var tick := ((n - hp) * 0.72 + sin(ph) * 0.18 + sin(ph * 1.37) * 0.14) * exp(-age * dec)
				sig = tick * amp
				send_rev = 0.22
			elif kind == "crash":
				# Wide luminous crash cymbal swell on liftoff & chorus hits
				ph += 3480.0 * TAU * dt
				var n := _fast_noise()
				var hp: float = float(v["state"]) + (n - float(v["state"])) * 0.28
				var lp: float = float(v["state2"]) + ((n - hp) - float(v["state2"])) * 0.65
				v["state"] = hp
				v["state2"] = lp
				var wash := (lp * 0.82 + sin(ph) * 0.12 + sin(ph * 1.43) * 0.08) * exp(-t * 3.8)
				sig = wash * amp
				send_rev = 0.65
			elif kind == "tom":
				# Deep booming rock rack/floor tom for bar-7 turnaround fills
				var tf := f * (0.68 + 0.52 * exp(-age * 18.0))
				ph += tf * TAU * dt
				var env := minf(age / 0.004, 1.0) * exp(-age * 10.5)
				sig = _soft_tube(sin(ph) * 0.88 + sin(ph * 1.52) * 0.20, 1.3) * env * amp
				send_rev = 0.35
			elif kind == "eguitar" or kind == "echug":
				# Warm tube-overdriven electric guitar power chord through a speaker-cab LPF!
				var ph2: float = float(v["phase2"])
				ph += f * TAU * dt
				ph2 += f * 1.498 * TAU * dt # Classic thick power-chord 5th!
				v["phase2"] = ph2
				var raw_g := (sin(ph) + 0.52 * sin(ph * 2.0) + 0.30 * sin(ph * 3.0) + 0.18 * sin(ph * 4.0)) * 0.55
				raw_g += (sin(ph2) + 0.45 * sin(ph2 * 2.0) + 0.24 * sin(ph2 * 3.0)) * 0.42
				var drive_amt := 3.1 if kind == "eguitar" else 3.6
				var driven := _soft_tube(raw_g, drive_amt)
				# 2-stage speaker-cabinet low-pass rolloff kills harsh fizz and gives rock warmth!
				var cab_cut := 0.24 if kind == "eguitar" else 0.15
				var st1: float = float(v["state"]) + (driven - float(v["state"])) * cab_cut
				var st2: float = float(v["state2"]) + (st1 - float(v["state2"])) * (cab_cut * 1.15)
				v["state"] = st1
				v["state2"] = st2
				var env := minf(age / 0.007, 1.0) * (exp(-t * 2.1) if kind == "eguitar" else exp(-t * 6.5))
				sig = st2 * env * amp
				send_rev = 0.52 if kind == "eguitar" else 0.22
			elif kind == "elead":
				# Singing sustaining overdriven rock lead guitar with expressive vibrato!
				var vib := 1.0 + sin(age * 6.2 * TAU) * 0.0065 * smoothstep(0.06, 0.28, t)
				ph += f * vib * TAU * dt
				var raw_l := sin(ph) + 0.58 * sin(ph * 2.0) + 0.34 * sin(ph * 3.0) + 0.18 * sin(ph * 4.0)
				var driven := _soft_tube(raw_l * 0.58, 3.4)
				var st1: float = float(v["state"]) + (driven - float(v["state"])) * 0.30
				var st2: float = float(v["state2"]) + (st1 - float(v["state2"])) * 0.34
				v["state"] = st1
				v["state2"] = st2
				var env := minf(age / 0.014, 1.0) * exp(-t * 1.85) * (1.0 - smoothstep(0.84, 1.0, t))
				sig = st2 * env * amp
				send_rev = 0.78
			elif kind == "rbass":
				# Tight picked driving electric rock bass (sits cleanly under guitars!)
				ph += f * TAU * dt
				var raw_b := sin(ph) * 0.82 + sin(ph * 2.0) * 0.28 * exp(-t * 3.5) + sin(ph * 3.0) * 0.14 * exp(-t * 5.0)
				var env := minf(age / 0.006, 1.0) * exp(-t * 3.8)
				sig = _soft_tube(raw_b, 1.65) * env * amp * (1.0 - _kick_duck * 0.35)
				send_rev = 0.10
			elif kind == "piano":
				ph += f * TAU * dt
				var env := minf(age / 0.016, 1.0) * exp(-t * 3.1)
				sig = (sin(ph) * 0.78 + sin(ph * 2.0) * 0.16 * exp(-t * 5.0) + sin(ph * 3.0) * 0.06 * exp(-t * 7.5)) * env * amp
			elif kind == "harp":
				ph += f * TAU * dt
				var env := minf(age / 0.008, 1.0) * exp(-t * 3.8)
				sig = (sin(ph) * 0.74 + sin(ph * 2.0) * 0.20 * exp(-t * 6.0) + sin(ph * 3.0) * 0.06 * exp(-t * 9.0)) * env * amp
			elif kind == "celesta":
				ph += f * TAU * dt
				var env := minf(age / 0.006, 1.0) * exp(-t * 3.6)
				sig = (sin(ph) * 0.68 + sin(ph * 2.0) * 0.18 * exp(-t * 4.5) + sin(ph * 3.01) * 0.14 * exp(-t * 7.2)) * env * amp
			elif kind == "chime_bell":
				ph += f * TAU * dt
				var env := minf(age / 0.012, 1.0) * exp(-t * 2.8)
				sig = (sin(ph) * 0.64 + sin(ph * 2.0) * 0.22 * exp(-t * 3.8) + sin(ph * 2.76) * 0.14 * exp(-t * 6.2)) * env * amp
			elif kind == "flute":
				var vib := 1.0 + sin(age * 5.6 * TAU) * 0.0045 * smoothstep(0.08, 0.35, t)
				ph += f * vib * TAU * dt
				var env := sin(minf(t * 4.5, 1.0) * PI * 0.5) * exp(-t * 1.45) * (1.0 - smoothstep(0.82, 1.0, t))
				var breath_n := _fast_noise() * 0.045 * exp(-t * 3.0)
				sig = (sin(ph) * 0.84 + sin(ph * 2.0) * 0.11 + breath_n) * env * amp
			elif kind == "bass":
				ph += f * TAU * dt
				var env := minf(age / 0.018, 1.0) * exp(-t * 2.6)
				sig = (sin(ph) * 0.86 + sin(ph * 2.0) * 0.14 * exp(-t * 4.0)) * env * amp
				send_rev = 0.16
			elif kind == "sleigh":
				ph += f * TAU * dt
				var env := minf(age / 0.007, 1.0) * exp(-t * 5.8)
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

		# 3. Lush stereo ping-pong hall delay/reverb (separate send keeps drums tight & punchy!)
		var tap_l := _dly_l[_dly_idx_l]
		var tap_r := _dly_r[_dly_idx_r]
		_dly_lp_l += (tap_l - _dly_lp_l) * 0.30
		_dly_lp_r += (tap_r - _dly_lp_r) * 0.30

		_dly_l[_dly_idx_l] = clampf(rev_in_l + _dly_lp_r * rev_fb, -1.2, 1.2)
		_dly_r[_dly_idx_r] = clampf(rev_in_r + _dly_lp_l * rev_fb, -1.2, 1.2)
		_dly_idx_l += 1
		if _dly_idx_l >= _dly_len_l:
			_dly_idx_l = 0
		_dly_idx_r += 1
		if _dly_idx_r >= _dly_len_r:
			_dly_idx_r = 0

		var out_l := dry_l + _dly_lp_l * rev_wet
		var out_r := dry_r + _dly_lp_r * rev_wet

		# Warm master bus compression / soft-clip limiter for tight punchy rock loudness!
		out_l = clampf(out_l * 1.18 / (1.0 + absf(out_l) * 0.55), -0.90, 0.90)
		out_r = clampf(out_r * 1.18 / (1.0 + absf(out_r) * 0.55), -0.90, 0.90)
		_playback.push_frame(Vector2(out_l, out_r))

	if _pad_lfo_t > 10000.0:
		_pad_lfo_t -= 10000.0
	if _beat_pos > 16384.0:
		_beat_pos -= 16384.0
