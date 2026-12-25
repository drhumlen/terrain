class_name WeatherSystem
extends Node3D

signal lightning_struck(intensity: float, distance_m: float, bolt_dir: Vector3)

enum WeatherType {
	SUNNY,
	OVERCAST,
	FOGGY,
	RAINY,
	THUNDERSTORM,
	SNOWY,
	BLIZZARD,
}

const WEATHER_NAMES := {
	WeatherType.SUNNY: "Clear Skies",
	WeatherType.OVERCAST: "Overcast",
	WeatherType.FOGGY: "Dense Fog",
	WeatherType.RAINY: "Rain Shower",
	WeatherType.THUNDERSTORM: "Thunderstorm",
	WeatherType.SNOWY: "Snowfall",
	WeatherType.BLIZZARD: "Blizzard",
}

# Target atmospheric & gameplay parameters for each weather state
const PRESETS := {
	WeatherType.SUNNY: {
		"rain": 0.0, "snow": 0.0, "storm": 0.0,
		"cloud_coverage": 0.28, "storm_darkness": 0.0,
		"fog_mult": 0.72, "vol_mult": 0.75, "low_cloud_mult": 0.55,
		"fog_depth_scale": 1.25, "fog_tint": Color(0.76, 0.84, 0.94), "fog_tint_blend": 0.0,
		"light_mult": 1.0, "ambient_mult": 1.0, "star_vis": 1.0,
		"wave_mult": 0.82, "wind_speed": 2.0, "wind_slant": 0.0,
		"rain_speed": 24.0, "snow_speed": 2.8,
	},
	WeatherType.OVERCAST: {
		"rain": 0.0, "snow": 0.0, "storm": 0.16,
		"cloud_coverage": 0.74, "storm_darkness": 0.30,
		"fog_mult": 1.20, "vol_mult": 1.15, "low_cloud_mult": 1.25,
		"fog_depth_scale": 0.88, "fog_tint": Color(0.58, 0.64, 0.72), "fog_tint_blend": 0.36,
		"light_mult": 0.64, "ambient_mult": 0.95, "star_vis": 0.28,
		"wave_mult": 1.05, "wind_speed": 3.4, "wind_slant": 0.35,
		"rain_speed": 25.0, "snow_speed": 3.1,
	},
	WeatherType.FOGGY: {
		"rain": 0.0, "snow": 0.0, "storm": 0.08,
		"cloud_coverage": 0.80, "storm_darkness": 0.18,
		"fog_mult": 2.55, "vol_mult": 2.20, "low_cloud_mult": 2.15,
		"fog_depth_scale": 0.30, "fog_tint": Color(0.68, 0.74, 0.80), "fog_tint_blend": 0.60,
		"light_mult": 0.56, "ambient_mult": 1.05, "star_vis": 0.12,
		"wave_mult": 0.62, "wind_speed": 1.2, "wind_slant": 0.12,
		"rain_speed": 22.0, "snow_speed": 2.4,
	},
	WeatherType.RAINY: {
		"rain": 0.76, "snow": 0.0, "storm": 0.40,
		"cloud_coverage": 0.86, "storm_darkness": 0.56,
		"fog_mult": 1.50, "vol_mult": 1.45, "low_cloud_mult": 1.45,
		"fog_depth_scale": 0.66, "fog_tint": Color(0.40, 0.47, 0.56), "fog_tint_blend": 0.52,
		"light_mult": 0.48, "ambient_mult": 0.82, "star_vis": 0.08,
		"wave_mult": 1.38, "wind_speed": 5.6, "wind_slant": 0.85,
		"rain_speed": 28.0, "snow_speed": 3.6,
	},
	WeatherType.THUNDERSTORM: {
		"rain": 1.0, "snow": 0.0, "storm": 0.96,
		"cloud_coverage": 0.96, "storm_darkness": 0.92,
		"fog_mult": 1.92, "vol_mult": 1.85, "low_cloud_mult": 1.85,
		"fog_depth_scale": 0.48, "fog_tint": Color(0.24, 0.29, 0.39), "fog_tint_blend": 0.72,
		"light_mult": 0.32, "ambient_mult": 0.68, "star_vis": 0.02,
		"wave_mult": 1.95, "wind_speed": 11.5, "wind_slant": 1.85,
		"rain_speed": 35.0, "snow_speed": 5.5,
	},
	WeatherType.SNOWY: {
		"rain": 0.0, "snow": 1.05, "storm": 0.24,
		"cloud_coverage": 0.80, "storm_darkness": 0.22,
		"fog_mult": 1.42, "vol_mult": 1.35, "low_cloud_mult": 1.35,
		"fog_depth_scale": 0.72, "fog_tint": Color(0.76, 0.84, 0.94), "fog_tint_blend": 0.45,
		"light_mult": 0.68, "ambient_mult": 1.04, "star_vis": 0.16,
		"wave_mult": 0.92, "wind_speed": 3.2, "wind_slant": 0.45,
		"rain_speed": 24.0, "snow_speed": 3.2,
	},
	WeatherType.BLIZZARD: {
		"rain": 0.0, "snow": 2.0, "storm": 1.0,
		"cloud_coverage": 0.96, "storm_darkness": 0.68,
		"fog_mult": 2.75, "vol_mult": 2.35, "low_cloud_mult": 2.35,
		"fog_depth_scale": 0.26, "fog_tint": Color(0.68, 0.77, 0.88), "fog_tint_blend": 0.74,
		"light_mult": 0.42, "ambient_mult": 0.88, "star_vis": 0.02,
		"wave_mult": 1.75, "wind_speed": 12.8, "wind_slant": 2.45,
		"rain_speed": 32.0, "snow_speed": 6.4,
	},
}

@export var auto_cycle: bool = true
@export var min_state_duration: float = 42.0
@export var max_state_duration: float = 88.0
@export var wind_direction: Vector2 = Vector2(0.86, 0.51)

var current_weather: WeatherType = WeatherType.SUNNY
var target_weather: WeatherType = WeatherType.SUNNY

# Live smoothly blended weather state
var cur_state: Dictionary = {}
var _transition_speed: float = 0.24
var _state_timer: float = 55.0
var _snow_line_y: float = 46.0
var _in_snow_zone: bool = false
var _rng := RandomNumberGenerator.new()

# Lightning bolt & flash state
var _lightning_cd: float = 5.0
var _lightning_flash: float = 0.0
var _lightning_pulse_timer: float = 0.0
var _lightning_pulses_left: int = 0
var _lightning_dir_xz: Vector2 = Vector2(0.0, -1.0)
var _bolt_mesh_node: MeshInstance3D
var _bolt_mat: StandardMaterial3D
var _bolt_life: float = 0.0
var _follow_cam: Camera3D


func _ready() -> void:
	cur_state = PRESETS[WeatherType.SUNNY].duplicate()
	_setup_lightning_bolt()


func setup_camera(cam: Camera3D) -> void:
	_follow_cam = cam


func _setup_lightning_bolt() -> void:
	if _bolt_mesh_node != null:
		return
	_bolt_mat = StandardMaterial3D.new()
	_bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bolt_mat.albedo_color = Color(0.82, 0.92, 1.0, 0.95)
	_bolt_mat.emission_enabled = true
	_bolt_mat.emission = Color(0.74, 0.88, 1.0)
	_bolt_mat.emission_energy_multiplier = 12.0
	_bolt_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bolt_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_bolt_mesh_node = MeshInstance3D.new()
	_bolt_mesh_node.name = "LightningBolt"
	_bolt_mesh_node.material_override = _bolt_mat
	_bolt_mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt_mesh_node.visible = false
	add_child(_bolt_mesh_node)


func populate(terrain: TerrainGenerator) -> void:
	_rng.seed = terrain.noise_seed * 6421 + 313
	_snow_line_y = terrain.water_level + terrain.height_scale * 0.44
	_state_timer = _rng.randf_range(38.0, 62.0)
	_lightning_cd = _rng.randf_range(3.5, 7.5)
	_lightning_flash = 0.0
	_bolt_life = 0.0
	if _bolt_mesh_node != null:
		_bolt_mesh_node.visible = false
	if auto_cycle:
		set_weather(WeatherType.SUNNY, true)


func sync_to_terrain(water_level: float, height_scale: float) -> void:
	_snow_line_y = water_level + height_scale * 0.44


func set_auto_cycle(enabled: bool) -> void:
	auto_cycle = enabled
	if enabled:
		_state_timer = _rng.randf_range(min_state_duration * 0.65, max_state_duration * 0.85)


func set_weather(wtype: WeatherType, instant: bool = false) -> void:
	target_weather = wtype
	current_weather = wtype
	_transition_speed = 999.0 if instant else 0.58
	_state_timer = _rng.randf_range(min_state_duration, max_state_duration)
	if wtype == WeatherType.THUNDERSTORM:
		_lightning_cd = _rng.randf_range(1.2, 3.2)
	elif wtype == WeatherType.BLIZZARD:
		_lightning_cd = _rng.randf_range(7.0, 14.0)
	if instant:
		cur_state = PRESETS[wtype].duplicate()


func cycle_weather(step: int) -> WeatherType:
	var count := 7
	var idx := posmod(int(current_weather) + step, count)
	set_auto_cycle(false)
	var next_t := idx as WeatherType
	set_weather(next_t, false)
	_transition_speed = 0.85
	return next_t


func get_weather_label() -> String:
	if _in_snow_zone:
		if current_weather == WeatherType.RAINY:
			return "Snowfall"
		if current_weather == WeatherType.THUNDERSTORM:
			return "Blizzard"
	return WEATHER_NAMES.get(current_weather, "Clear Skies")


func _pick_next_weather(in_snow_zone: bool) -> WeatherType:
	# Natural weighted transitions that favor cohesive arcs instead of random jarring jumps
	var roll := _rng.randf()
	if in_snow_zone:
		match current_weather:
			WeatherType.SUNNY:
				return WeatherType.OVERCAST if roll < 0.58 else (WeatherType.SNOWY if roll < 0.84 else WeatherType.FOGGY)
			WeatherType.OVERCAST:
				if roll < 0.36: return WeatherType.SNOWY
				if roll < 0.58: return WeatherType.BLIZZARD
				if roll < 0.78: return WeatherType.FOGGY
				return WeatherType.SUNNY
			WeatherType.FOGGY:
				if roll < 0.42: return WeatherType.SNOWY
				if roll < 0.72: return WeatherType.OVERCAST
				return WeatherType.SUNNY
			WeatherType.SNOWY:
				if roll < 0.38: return WeatherType.BLIZZARD
				if roll < 0.70: return WeatherType.OVERCAST
				if roll < 0.86: return WeatherType.FOGGY
				return WeatherType.SUNNY
			WeatherType.BLIZZARD:
				return WeatherType.SNOWY if roll < 0.58 else (WeatherType.OVERCAST if roll < 0.88 else WeatherType.FOGGY)
			_:
				return WeatherType.SNOWY
	else:
		match current_weather:
			WeatherType.SUNNY:
				if roll < 0.52: return WeatherType.OVERCAST
				if roll < 0.78: return WeatherType.FOGGY
				return WeatherType.RAINY
			WeatherType.OVERCAST:
				if roll < 0.34: return WeatherType.RAINY
				if roll < 0.56: return WeatherType.THUNDERSTORM
				if roll < 0.78: return WeatherType.FOGGY
				return WeatherType.SUNNY
			WeatherType.FOGGY:
				if roll < 0.42: return WeatherType.SUNNY
				if roll < 0.76: return WeatherType.OVERCAST
				return WeatherType.RAINY
			WeatherType.RAINY:
				if roll < 0.38: return WeatherType.THUNDERSTORM
				if roll < 0.70: return WeatherType.OVERCAST
				if roll < 0.86: return WeatherType.FOGGY
				return WeatherType.SUNNY
			WeatherType.THUNDERSTORM:
				return WeatherType.RAINY if roll < 0.55 else (WeatherType.OVERCAST if roll < 0.85 else WeatherType.FOGGY)
			_:
				return WeatherType.OVERCAST


func update_weather(delta: float, world_pos: Vector3, north_t: float, local_snow_line: float = NAN) -> void:
	var eff_snow_line := _snow_line_y if is_nan(local_snow_line) else local_snow_line
	var in_snow_zone := (world_pos.y >= eff_snow_line - 2.0) or (north_t >= 0.48)
	_in_snow_zone = in_snow_zone

	# Auto mode shifts smoothly between cohesive regional weather states
	if auto_cycle:
		_state_timer -= delta
		if _state_timer <= 0.0:
			var nxt := _pick_next_weather(in_snow_zone)
			set_weather(nxt, false)
			_transition_speed = 0.22
		# Seamlessly swap rain<->snow if the player crosses into/out of the snowy Arctic zone
		elif current_weather == WeatherType.RAINY and in_snow_zone:
			target_weather = WeatherType.SNOWY
			current_weather = WeatherType.SNOWY
			_transition_speed = 0.35
		elif current_weather == WeatherType.THUNDERSTORM and in_snow_zone:
			target_weather = WeatherType.BLIZZARD
			current_weather = WeatherType.BLIZZARD
			_transition_speed = 0.35
		elif current_weather == WeatherType.SNOWY and not in_snow_zone:
			target_weather = WeatherType.RAINY
			current_weather = WeatherType.RAINY
			_transition_speed = 0.35
		elif current_weather == WeatherType.BLIZZARD and not in_snow_zone:
			target_weather = WeatherType.THUNDERSTORM
			current_weather = WeatherType.THUNDERSTORM
			_transition_speed = 0.35

	# Smooth exponential blending of all numeric & color weather fields
	var target: Dictionary = PRESETS[target_weather]
	var t := clampf(delta * _transition_speed, 0.0, 1.0)
	for key in target.keys():
		var tv = target[key]
		if tv is Color:
			var cv: Color = cur_state.get(key, tv)
			cur_state[key] = cv.lerp(tv, t)
		else:
			var fv := float(cur_state.get(key, tv))
			cur_state[key] = lerpf(fv, float(tv), t)

	# Slowly meander wind direction during storms for lively shifting rain/snow angles
	var wind_angle := atan2(wind_direction.y, wind_direction.x) + sin(Time.get_ticks_msec() * 0.00018) * 0.08 * delta
	wind_direction = Vector2(cos(wind_angle), sin(wind_angle)).normalized()

	# --- Lightning strikes & multi-pulse flashes ---
	_lightning_flash = maxf(_lightning_flash - delta * 4.8, 0.0)
	if _bolt_life > 0.0:
		_bolt_life -= delta
		if _bolt_mesh_node != null:
			_bolt_mat.albedo_color.a = clampf(_bolt_life / 0.22, 0.0, 1.0)
			if _bolt_life <= 0.0:
				_bolt_mesh_node.visible = false

	if _lightning_pulses_left > 0:
		_lightning_pulse_timer -= delta
		if _lightning_pulse_timer <= 0.0:
			_lightning_pulses_left -= 1
			_lightning_flash = maxf(_lightning_flash, _rng.randf_range(0.55, 0.95))
			_lightning_pulse_timer = _rng.randf_range(0.06, 0.14)

	var storm_val := float(cur_state["storm"])
	var is_thunder_weather := (current_weather == WeatherType.THUNDERSTORM) or (current_weather == WeatherType.BLIZZARD and _rng.randf() < 0.35)
	if storm_val > 0.62 and (current_weather == WeatherType.THUNDERSTORM or current_weather == WeatherType.BLIZZARD):
		_lightning_cd -= delta
		if _lightning_cd <= 0.0:
			var is_blizzard := (current_weather == WeatherType.BLIZZARD) or _in_snow_zone
			_lightning_cd = _rng.randf_range(9.0, 20.0) if is_blizzard else _rng.randf_range(3.2, 8.8)
			_trigger_lightning(world_pos, 0.55 if is_blizzard else 1.0)
	elif is_thunder_weather and _lightning_cd > 10.0:
		_lightning_cd = _rng.randf_range(3.5, 7.5)


func _trigger_lightning(origin: Vector3, strength_mul: float) -> void:
	var dist := _rng.randf_range(220.0, 950.0)
	# Place bolts mainly in the camera's forward hemisphere so players actually witness them!
	var base_yaw := _rng.randf_range(0.0, TAU)
	if _follow_cam != null:
		var fwd := -_follow_cam.global_basis.z
		base_yaw = atan2(fwd.x, fwd.z) + _rng.randf_range(-1.15, 1.15)
	var dir_xz := Vector2(sin(base_yaw), cos(base_yaw)).normalized()
	_lightning_dir_xz = dir_xz
	_lightning_flash = _rng.randf_range(0.85, 1.25) * strength_mul
	_lightning_pulses_left = _rng.randi_range(1, 2)
	_lightning_pulse_timer = _rng.randf_range(0.07, 0.13)

	var strike_pos := origin + Vector3(dir_xz.x * dist, 0.0, dir_xz.y * dist)
	_spawn_bolt_ribbon(strike_pos, dist)
	emit_signal("lightning_struck", _lightning_flash, dist, Vector3(dir_xz.x, 0.25, dir_xz.y).normalized())


func _spawn_bolt_ribbon(strike_pos: Vector3, dist: float) -> void:
	if _bolt_mesh_node == null:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var top_y := strike_pos.y + 340.0 + _rng.randf_range(-40.0, 70.0)
	var bot_y := strike_pos.y - 35.0
	var width_base := clampf(dist * 0.011, 2.2, 8.5)
	var side_vec := Vector3(-_lightning_dir_xz.y, 0.0, _lightning_dir_xz.x)

	var segs := 14
	var pts: Array[Vector3] = []
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var jitter_x := 0.0 if (i == 0 or i == segs) else _rng.randf_range(-34.0, 34.0) * sin(t * PI)
		var jitter_z := 0.0 if (i == 0 or i == segs) else _rng.randf_range(-24.0, 24.0) * sin(t * PI)
		pts.append(Vector3(strike_pos.x + jitter_x, lerpf(top_y, bot_y, t), strike_pos.z + jitter_z))

	_append_bolt_chain(st, pts, side_vec, width_base)

	# 2 jagged side forks branching downward
	for f_idx in range(2):
		var start_i := _rng.randi_range(3, 8)
		var fork_pts: Array[Vector3] = [pts[start_i]]
		var f_dir := side_vec * (-1.0 if f_idx == 0 else 1.0) * _rng.randf_range(0.65, 1.35)
		var cur_p: Vector3 = pts[start_i]
		for _s in range(4):
			cur_p += f_dir * _rng.randf_range(16.0, 32.0) + Vector3(0.0, -_rng.randf_range(26.0, 48.0), 0.0)
			fork_pts.append(cur_p)
		_append_bolt_chain(st, fork_pts, side_vec, width_base * 0.48)

	_bolt_mesh_node.mesh = st.commit()
	_bolt_mesh_node.visible = true
	_bolt_life = 0.22


func _append_bolt_chain(st: SurfaceTool, pts: Array[Vector3], side_vec: Vector3, width_base: float) -> void:
	for i in range(pts.size() - 1):
		var t0 := float(i) / float(pts.size() - 1)
		var t1 := float(i + 1) / float(pts.size() - 1)
		var w0 := width_base * (1.0 - t0 * 0.55)
		var w1 := width_base * (1.0 - t1 * 0.55)
		var p0a := pts[i] - side_vec * w0
		var p0b := pts[i] + side_vec * w0
		var p1a := pts[i + 1] - side_vec * w1
		var p1b := pts[i + 1] + side_vec * w1
		st.add_vertex(p0a); st.add_vertex(p0b); st.add_vertex(p1b)
		st.add_vertex(p0a); st.add_vertex(p1b); st.add_vertex(p1a)


func get_environment_overrides() -> Dictionary:
	return {
		"cloud_coverage": float(cur_state["cloud_coverage"]),
		"storm_darkness": float(cur_state["storm_darkness"]),
		"fog_mult": float(cur_state["fog_mult"]),
		"vol_mult": float(cur_state["vol_mult"]),
		"fog_depth_scale": float(cur_state["fog_depth_scale"]),
		"fog_tint": cur_state["fog_tint"],
		"fog_tint_blend": float(cur_state["fog_tint_blend"]),
		"light_mult": float(cur_state["light_mult"]),
		"ambient_mult": float(cur_state["ambient_mult"]),
		"star_vis": float(cur_state["star_vis"]),
		"lightning_flash": _lightning_flash,
		"lightning_dir_xz": _lightning_dir_xz,
	}


func get_sample() -> Dictionary:
	var slant := float(cur_state["wind_slant"])
	var wx := wind_direction.x * (1.4 + slant * 8.5)
	var wz := wind_direction.y * (1.4 + slant * 8.5)
	var rain_val := float(cur_state["rain"])
	var snow_val := float(cur_state["snow"])
	var snow_spd := float(cur_state["snow_speed"])
	# Hard rule: if it's freezing cold (North Pole or snowy peaks), precipitation NEVER falls as rain — only snow!
	if _in_snow_zone and rain_val > 0.0:
		snow_val = clampf(maxf(snow_val, rain_val * 1.45 + (0.55 if float(cur_state["storm"]) > 0.7 else 0.0)), 0.0, 2.0)
		snow_spd = maxf(snow_spd, lerpf(3.2, 6.4, clampf(float(cur_state["storm"]), 0.0, 1.0)))
		rain_val = 0.0
	return {
		"type": current_weather,
		"label": get_weather_label(),
		"rain": rain_val,
		"snow": snow_val,
		"storm": float(cur_state["storm"]),
		"low_cloud_mult": float(cur_state["low_cloud_mult"]),
		"wave_mult": float(cur_state["wave_mult"]),
		"wind_x": wx,
		"wind_z": wz,
		"rain_speed": float(cur_state["rain_speed"]),
		"snow_speed": snow_spd,
		"lightning_flash": _lightning_flash,
		"auto": auto_cycle,
	}
