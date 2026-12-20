class_name WindSystem
extends Node3D

@export var base_wind_dir: Vector2 = Vector2(0.86, 0.51)
@export var base_wind_speed: float = 2.2

var _terrain: TerrainGenerator
var _volcanoes: VolcanoSystem
var _warm_spots: Array[Vector3] = []
var _thermal_mm: MultiMeshInstance3D
var _gust_mm: MultiMeshInstance3D
var _thermal_mat: ShaderMaterial
var _gust_mat: ShaderMaterial

var _time_acc: float = 0.0
var _sun_heat: float = 0.65
var _storm_boost: float = 0.0
var _squall_timer: float = 16.0
var _squall_active_left: float = 0.0
var _squall_strength: float = 0.0
var _squall_dir: Vector2 = Vector2(1.0, 0.0)


func _ready() -> void:
	_setup_resources()


func _setup_resources() -> void:
	if _thermal_mat == null:
		var sh := load("res://shaders/wind_streaks.gdshader") as Shader
		_thermal_mat = ShaderMaterial.new()
		_thermal_mat.shader = sh
		_thermal_mat.set_shader_parameter("is_thermal", 1.0)
		_thermal_mat.set_shader_parameter("streak_color", Color(1.0, 0.94, 0.80))

	if _gust_mat == null:
		var sh := load("res://shaders/wind_streaks.gdshader") as Shader
		_gust_mat = ShaderMaterial.new()
		_gust_mat.shader = sh
		_gust_mat.set_shader_parameter("is_thermal", 0.0)
		_gust_mat.set_shader_parameter("streak_color", Color(0.90, 0.95, 1.0))

	if _thermal_mm == null:
		_thermal_mm = MultiMeshInstance3D.new()
		_thermal_mm.name = "ThermalUpdraftRibbons"
		_thermal_mm.material_override = _thermal_mat
		_thermal_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_thermal_mm.custom_aabb = AABB(Vector3(-2000.0, -100.0, -2000.0), Vector3(4000.0, 600.0, 4000.0))
		add_child(_thermal_mm)

	if _gust_mm == null:
		_gust_mm = MultiMeshInstance3D.new()
		_gust_mm.name = "RidgeWindRibbons"
		_gust_mm.material_override = _gust_mat
		_gust_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_gust_mm.custom_aabb = AABB(Vector3(-2000.0, -100.0, -2000.0), Vector3(4000.0, 600.0, 4000.0))
		add_child(_gust_mm)


func populate(terrain: TerrainGenerator, volcanoes: VolcanoSystem) -> void:
	_setup_resources()
	_terrain = terrain
	_volcanoes = volcanoes
	_warm_spots.clear()

	var rng := RandomNumberGenerator.new()
	rng.seed = terrain.noise_seed * 7129 + 557

	var half := terrain.terrain_size * 0.44
	var water_y := terrain.water_level

	# 1. Place warm water thermal zones over sunlit lakes & ponds
	var thermal_anchors: Array[Vector3] = []
	var attempts := 0
	while _warm_spots.size() < 12 and attempts < 1400:
		attempts += 1
		var wx := rng.randf_range(-half, half)
		var wz := rng.randf_range(-half, half)
		var wy := terrain.get_height_at(wx, wz)
		if wy < water_y - 0.8:
			var spot := Vector3(wx, water_y + 1.0, wz)
			_warm_spots.append(spot)
			# Visible spiraling ribbons rising over each warm water thermal
			for _k in range(6):
				thermal_anchors.append(spot)

	# 2. Strong visible fiery-warm spiraling updrafts over each volcano crater!
	if _volcanoes != null:
		for v: Dictionary in _volcanoes._volcano_data:
			var c: Vector3 = v["center"]
			var top_y := c.y + float(v["height"]) - 4.0
			var v_spot := Vector3(c.x, top_y, c.z)
			for _k in range(12):
				thermal_anchors.append(v_spot)

	# Build thermal MultiMesh
	var ribbon := QuadMesh.new()
	ribbon.size = Vector2(1.0, 1.0)
	var tmm := MultiMesh.new()
	tmm.transform_format = MultiMesh.TRANSFORM_3D
	tmm.use_custom_data = true
	tmm.mesh = ribbon
	tmm.instance_count = thermal_anchors.size()
	for i in range(thermal_anchors.size()):
		tmm.set_instance_transform(i, Transform3D(Basis.IDENTITY, thermal_anchors[i]))
		tmm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	_thermal_mm.multimesh = tmm

	# 3. Sweeping visible ridge & valley wind gust streaks
	var gust_anchors: Array[Vector3] = []
	attempts = 0
	while gust_anchors.size() < 95 and attempts < 1200:
		attempts += 1
		var wx := rng.randf_range(-half, half)
		var wz := rng.randf_range(-half, half)
		var wy := terrain.get_height_at(wx, wz)
		if wy > water_y + 22.0 or rng.randf() < 0.25:
			gust_anchors.append(Vector3(wx, maxf(wy, water_y) + rng.randf_range(8.0, 48.0), wz))

	var gmm := MultiMesh.new()
	gmm.transform_format = MultiMesh.TRANSFORM_3D
	gmm.use_custom_data = true
	gmm.mesh = ribbon
	gmm.instance_count = gust_anchors.size()
	for i in range(gust_anchors.size()):
		gmm.set_instance_transform(i, Transform3D(Basis.IDENTITY, gust_anchors[i]))
		gmm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	_gust_mm.multimesh = gmm


func update_weather(sun_elev: float, storm_amt: float) -> void:
	_sun_heat = clampf(0.18 + clampf(sun_elev * 1.4, 0.0, 1.0) * 0.82, 0.16, 1.0)
	_storm_boost = clampf(storm_amt, 0.0, 1.0)


func sample_wind_at(world_pos: Vector3) -> Dictionary:
	if _terrain == null:
		return {"velocity": Vector3.ZERO, "turbulence": 0.0, "label": ""}

	var wind_dir := base_wind_dir.normalized().rotated(sin(_time_acc * 0.09) * 0.28)
	var wind_spd := base_wind_speed * (1.0 + _storm_boost * 2.2)
	var vel := Vector3(wind_dir.x * wind_spd, 0.0, wind_dir.y * wind_spd)
	var turbulence := _storm_boost * 0.45
	var label := ""

	# Occasional challenging wind squalls & shifting chop that push gliders off course!
	if _squall_strength > 0.05:
		var chop := sin(_time_acc * 3.8 + world_pos.x * 0.08) * cos(_time_acc * 2.7 + world_pos.z * 0.08)
		var gust_spd := 11.5 * _squall_strength
		vel.x += _squall_dir.x * gust_spd
		vel.z += _squall_dir.y * gust_spd
		vel.y += chop * 4.8 * _squall_strength
		turbulence = maxf(turbulence, 0.90 * _squall_strength)
		label = "Strong Gusts"

	var pos_xz := Vector2(world_pos.x, world_pos.z)

	# 1. Volcano super-heated crater thermals (BIG lift for soaring above the clouds!)
	if _volcanoes != null:
		for v: Dictionary in _volcanoes._volcano_data:
			var c: Vector3 = v["center"]
			var top_y := c.y + float(v["height"])
			var d := pos_xz.distance_to(Vector2(c.x, c.z))
			var therm_r := float(v["radius"]) * 0.72
			if d < therm_r and world_pos.y > c.y + 10.0 and world_pos.y < top_y + 150.0:
				var falloff := 1.0 - smoothstep(therm_r * 0.25, therm_r, d)
				var h_fade := 1.0 - smoothstep(top_y + 85.0, top_y + 150.0, world_pos.y)
				var lift := 22.0 * falloff * h_fade
				vel.y = maxf(vel.y, lift)
				turbulence = maxf(turbulence, 0.85 * falloff)
				if lift > 4.0:
					label = "Volcano Thermal"

	# 2. Warm water buoyant evaporation updrafts (strongest in warm sunlight!)
	var ground_y := _terrain.get_height_at(world_pos.x, world_pos.z)
	if ground_y < _terrain.water_level - 0.3 and world_pos.y < _terrain.water_level + 115.0:
		var h_fade := 1.0 - smoothstep(_terrain.water_level + 55.0, _terrain.water_level + 115.0, world_pos.y)
		var w_lift := (3.6 + 6.8 * _sun_heat) * h_fade
		if w_lift > vel.y:
			vel.y = w_lift
			if w_lift > 4.5 and label.is_empty():
				label = "Warm Water Lift"

	for ws: Vector3 in _warm_spots:
		var d := pos_xz.distance_to(Vector2(ws.x, ws.z))
		if d < 52.0 and world_pos.y < ws.y + 120.0:
			var f := (1.0 - smoothstep(10.0, 52.0, d)) * _sun_heat
			var boost := 11.5 * f
			if boost > vel.y:
				vel.y = boost
				turbulence = maxf(turbulence, 0.28 * f)
				if boost > 4.0 and label.is_empty():
					label = "Warm Water Lift"

	# 3. Mountain ridge updrafts & sweeping crosswind turbulence
	var alt_above_water := ground_y - _terrain.water_level
	var height_above_ground := world_pos.y - ground_y
	if alt_above_water > 22.0 and height_above_ground < 42.0:
		var n := _terrain.get_normal_at(world_pos.x, world_pos.z)
		var slope := 1.0 - clampf(n.y, 0.0, 1.0)
		var agl_fade := 1.0 - smoothstep(10.0, 42.0, height_above_ground)
		var ridge_str := clampf((alt_above_water - 22.0) / 48.0, 0.0, 1.0) * agl_fade
		var r_lift := ridge_str * (4.5 + slope * 12.0)
		if r_lift > vel.y:
			vel.y = r_lift
			if r_lift > 4.2 and label.is_empty():
				label = "Ridge Lift"
		# Swirling mountain gusts & turbulence
		var gust := Vector2(
			sin(_time_acc * 1.4 + world_pos.x * 0.04) * 5.2,
			cos(_time_acc * 1.2 + world_pos.z * 0.04) * 5.2
		) * ridge_str * (0.65 + _storm_boost * 0.85)
		vel.x += gust.x
		vel.z += gust.y
		turbulence = maxf(turbulence, ridge_str * 0.65)

	return {
		"velocity": vel,
		"turbulence": clampf(turbulence, 0.0, 1.0),
		"label": label,
	}


func _process(delta: float) -> void:
	_time_acc += delta

	# Periodic challenging wind squalls sweeping across the valley every ~18-32s
	if _squall_active_left > 0.0:
		_squall_active_left -= delta
		var fade_out := clampf(_squall_active_left / 1.5, 0.0, 1.0)
		_squall_strength = lerpf(_squall_strength, fade_out, clampf(delta * 2.8, 0.0, 1.0))
		if _squall_active_left <= 0.0:
			_squall_timer = randf_range(18.0, 32.0)
	else:
		_squall_strength = lerpf(_squall_strength, 0.0, clampf(delta * 2.0, 0.0, 1.0))
		_squall_timer -= delta
		if _squall_timer <= 0.0:
			_squall_active_left = randf_range(4.8, 7.8)
			var ang := randf_range(0.0, TAU)
			_squall_dir = Vector2(cos(ang), sin(ang))
