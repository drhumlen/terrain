class_name WeatherSystem
extends Node3D

@export var max_clouds: int = 18
@export var min_clouds: int = 10
@export var wind_direction: Vector2 = Vector2(0.86, 0.51)
@export var wind_speed: float = 9.5

var _terrain: TerrainGenerator
var _cloud_shader: Shader
var _drizzle_shader: Shader
var _puff_mesh: SphereMesh
var _drizzle_quad: QuadMesh
var _vapor_mm: MultiMeshInstance3D
var _vapor_mat: ShaderMaterial

var _clouds: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

var _sun_dir: Vector3 = Vector3(0.4, 0.5, 0.7)
var _sun_color: Color = Color(1.0, 0.85, 0.65)
var _sun_energy: float = 1.6
var _cloud_lit: Color = Color(1.0, 0.94, 0.86)
var _cloud_shadow: Color = Color(0.28, 0.34, 0.48)
var _heat_factor: float = 0.65
var _snow_line_y: float = 46.0
var _time_acc: float = 0.0
var _spawn_timer: float = 0.0


func _ready() -> void:
	_setup_resources()


func _setup_resources() -> void:
	if _cloud_shader == null:
		_cloud_shader = load("res://shaders/cloud_puff.gdshader") as Shader

	if _drizzle_shader == null:
		_drizzle_shader = load("res://shaders/drizzle_curtain.gdshader") as Shader

	if _puff_mesh == null:
		_puff_mesh = SphereMesh.new()
		_puff_mesh.radius = 1.0
		_puff_mesh.height = 1.15
		_puff_mesh.radial_segments = 10
		_puff_mesh.rings = 6

	if _drizzle_quad == null:
		_drizzle_quad = QuadMesh.new()
		_drizzle_quad.size = Vector2(1.0, 1.0)

	if _vapor_mat == null:
		_vapor_mat = ShaderMaterial.new()
		_vapor_mat.shader = load("res://shaders/vapor.gdshader") as Shader

	if _vapor_mm == null:
		_vapor_mm = MultiMeshInstance3D.new()
		_vapor_mm.name = "EvaporationVapor"
		_vapor_mm.material_override = _vapor_mat
		_vapor_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vapor_mm.custom_aabb = AABB(Vector3(-2500.0, -200.0, -2500.0), Vector3(5000.0, 600.0, 5000.0))
		add_child(_vapor_mm)


func populate(terrain: TerrainGenerator) -> void:
	_setup_resources()
	_terrain = terrain
	_snow_line_y = terrain.water_level + terrain.height_scale * 0.44
	_rng.seed = terrain.noise_seed * 6421 + 313

	# Clear previous clouds
	for c: Dictionary in _clouds:
		var node: Node = c["node"]
		if is_instance_valid(node):
			node.queue_free()
	_clouds.clear()

	_populate_evaporation_plumes()

	# Seed initial sky with a lively mix of growing cumulus, heavy rain clouds, and snow clouds
	for i in range(15):
		var half := terrain.terrain_size * 0.56
		var pos := Vector2(_rng.randf_range(-half, half), _rng.randf_range(-half, half))
		var init_moisture := _rng.randf_range(0.32, 0.92)
		# Guarantee a few active clouds near the central lake & valleys right at launch!
		if i < 5:
			var a := (float(i) / 5.0) * TAU + _rng.randf_range(-0.3, 0.3)
			var d := _rng.randf_range(40.0, 175.0)
			pos = Vector2(cos(a) * d, sin(a) * d)
			init_moisture = _rng.randf_range(0.68, 0.94)
		_spawn_cloud(pos, init_moisture)


func _populate_evaporation_plumes() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)

	var positions: Array[Vector3] = []
	var customs: Array[Color] = []
	var half := _terrain.terrain_size * 0.48
	var water_y := _terrain.water_level

	var attempts := 0
	while positions.size() < 220 and attempts < 2400:
		attempts += 1
		var wx := _rng.randf_range(-half, half)
		var wz := _rng.randf_range(-half, half)
		var wy := _terrain.get_height_at(wx, wz)
		# Vapor rises strictly from sunlit open water (central lake, ponds & coastline)!
		if wy < water_y - 0.5:
			positions.append(Vector3(wx, water_y + 0.6, wz))
			customs.append(Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = positions.size()
	for i in range(positions.size()):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, positions[i]))
		mm.set_instance_custom_data(i, customs[i])
	_vapor_mm.multimesh = mm


func _spawn_cloud(pos_xz: Vector2, initial_moisture: float) -> void:
	var root := Node3D.new()
	root.name = "WeatherCloud"

	var mat := ShaderMaterial.new()
	mat.shader = _cloud_shader

	# Build an organic, windswept, flat-bottomed cumulus cluster (never round/UFO-like!)
	var puff_count := _rng.randi_range(8, 12)
	var base_radius := _rng.randf_range(40.0, 68.0)
	var stretch_x := _rng.randf_range(1.1, 1.55)
	var stretch_z := _rng.randf_range(0.68, 1.05)
	for p in range(puff_count):
		var mi := MeshInstance3D.new()
		mi.mesh = _puff_mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if p < 2:
			# Asymmetric overlapping core domes
			mi.position = Vector3(_rng.randf_range(-0.24, 0.24) * stretch_x, _rng.randf_range(0.08, 0.28), _rng.randf_range(-0.18, 0.18) * stretch_z)
			mi.scale = Vector3(_rng.randf_range(0.45, 0.68), _rng.randf_range(0.32, 0.48), _rng.randf_range(0.40, 0.58))
		else:
			var a := (float(p - 2) / float(puff_count - 2)) * TAU + _rng.randf_range(-0.48, 0.48)
			var dist := _rng.randf_range(0.35, 0.92)
			mi.position = Vector3(cos(a) * dist * stretch_x, _rng.randf_range(-0.08, 0.20), sin(a) * dist * stretch_z)
			var ps := _rng.randf_range(0.28, 0.54)
			mi.scale = Vector3(ps * _rng.randf_range(0.95, 1.45), ps * _rng.randf_range(0.44, 0.72), ps * _rng.randf_range(0.85, 1.25))
		root.add_child(mi)

	# Delicate falling drizzle / snowfall streak particles underneath the cloud (no solid cylinder beam!)
	var drizzle_mat := ShaderMaterial.new()
	drizzle_mat.shader = _drizzle_shader

	var drizzle_mm := MultiMesh.new()
	drizzle_mm.transform_format = MultiMesh.TRANSFORM_3D
	drizzle_mm.use_custom_data = true
	drizzle_mm.mesh = _drizzle_quad
	drizzle_mm.instance_count = 48
	for d_i in range(48):
		drizzle_mm.set_instance_transform(d_i, Transform3D.IDENTITY)
		drizzle_mm.set_instance_custom_data(d_i, Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))

	var drizzle_node := MultiMeshInstance3D.new()
	drizzle_node.name = "DrizzleStreaks"
	drizzle_node.multimesh = drizzle_mm
	drizzle_node.material_override = drizzle_mat
	drizzle_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drizzle_node.custom_aabb = AABB(Vector3(-4.0, -40.0, -4.0), Vector3(8.0, 42.0, 8.0))
	drizzle_node.visible = false
	root.add_child(drizzle_node)

	var alt := _terrain.water_level + _rng.randf_range(108.0, 148.0)
	root.position = Vector3(pos_xz.x, alt, pos_xz.y)
	add_child(root)

	_clouds.append({
		"node": root,
		"material": mat,
		"drizzle": drizzle_node,
		"drizzle_mat": drizzle_mat,
		"pos": pos_xz,
		"alt": alt,
		"base_radius": base_radius,
		"moisture": clampf(initial_moisture, 0.10, 1.0),
		"precipitating": initial_moisture >= 0.68,
		"is_snow": false,
		"speed_mul": _rng.randf_range(0.75, 1.32),
		"flash": 0.0,
		"lightning_cd": _rng.randf_range(2.5, 9.0),
		"opacity": 0.0,
	})


func update_lighting(sun_dir: Vector3, sun_col: Color, sun_energy: float, cloud_lit: Color, cloud_shadow: Color) -> void:
	_sun_dir = sun_dir
	_sun_color = sun_col
	_sun_energy = sun_energy
	_cloud_lit = cloud_lit
	_cloud_shadow = cloud_shadow

	# Heated water evaporates strongest when the sun is up and warm!
	var sun_up := clampf(sun_dir.y * 1.45, 0.0, 1.0)
	_heat_factor = clampf(0.14 + sun_up * 0.86, 0.12, 1.0)
	if _vapor_mat != null:
		_vapor_mat.set_shader_parameter("heat_factor", _heat_factor)
		var vcol := cloud_lit.lerp(Color(0.90, 0.96, 1.0), 0.55)
		_vapor_mat.set_shader_parameter("vapor_color", vcol)


func sync_to_terrain(water_level: float, height_scale: float) -> void:
	_snow_line_y = water_level + height_scale * 0.44


func _process(delta: float) -> void:
	if _terrain == null:
		return
	_time_acc += delta
	_spawn_timer += delta

	# Heated water continually spawns new young cumulus clouds over warm lakes/ocean!
	if _spawn_timer > 4.2 and _clouds.size() < max_clouds:
		_spawn_timer = 0.0
		var spawn_prob := 0.32 + _heat_factor * 0.58
		if _rng.randf() < spawn_prob or _clouds.size() < min_clouds:
			var half := _terrain.terrain_size * 0.48
			for _t in range(10):
				var wx := _rng.randf_range(-half, half)
				var wz := _rng.randf_range(-half, half)
				if _terrain.get_height_at(wx, wz) < _terrain.water_level:
					_spawn_cloud(Vector2(wx, wz), _rng.randf_range(0.28, 0.50))
					break

	var wind_n := wind_direction.normalized()
	var wrap_bound := _terrain.terrain_size * 0.68
	var remove_indices: Array[int] = []

	for i in range(_clouds.size()):
		var c: Dictionary = _clouds[i]
		var pos: Vector2 = c["pos"]
		pos += wind_n * wind_speed * float(c["speed_mul"]) * delta

		# Gently wrap drifting clouds back across the upwind horizon
		if pos.x > wrap_bound:
			pos.x = -wrap_bound
		elif pos.x < -wrap_bound:
			pos.x = wrap_bound
		if pos.y > wrap_bound:
			pos.y = -wrap_bound
		elif pos.y < -wrap_bound:
			pos.y = wrap_bound
		c["pos"] = pos

		var ground_y := _terrain.get_height_at(pos.x, pos.y)
		var over_water := ground_y < _terrain.water_level
		var is_cold := ground_y >= _snow_line_y - 10.0
		c["is_snow"] = is_cold

		var moisture: float = c["moisture"]
		var precipitating: bool = c["precipitating"]

		# --- HYDROLOGICAL CYCLE ---
		if over_water:
			# Heated water rises into the cloud, accumulating moisture and making it swell!
			moisture += _heat_factor * 0.042 * delta
		elif not precipitating:
			# Slight ambient condensation from valley humidity
			moisture += 0.006 * delta

		if not precipitating and moisture >= 0.68:
			precipitating = true
		elif precipitating and moisture <= 0.14:
			precipitating = false

		if precipitating:
			# Raining / snowing drains the cloud -> it visibly shrinks in size!
			var drain_rate := 0.046 if not is_cold else 0.032
			moisture -= drain_rate * delta

		moisture = clampf(moisture, 0.0, 1.0)
		c["moisture"] = moisture
		c["precipitating"] = precipitating

		# Compute physical visual scale from live moisture (swells big when full, shrinks tiny when spent!)
		var radius_now := float(c["base_radius"]) * lerpf(0.32, 1.38, moisture)
		var thickness_now := lerpf(0.38, 1.42, moisture)
		var node: Node3D = c["node"]
		var bob := sin(_time_acc * 0.45 + float(i) * 1.9) * 1.6
		node.position = Vector3(pos.x, float(c["alt"]) + bob, pos.y)
		node.scale = Vector3(radius_now, radius_now * 0.52 * thickness_now, radius_now)

		# Smooth fade-in on birth and fade-out when completely emptied
		var target_op := smoothstep(0.06, 0.28, moisture) * 0.94
		var op: float = lerpf(float(c["opacity"]), target_op, clampf(delta * 2.5, 0.0, 1.0))
		c["opacity"] = op

		# Occasional dramatic lightning flash inside heavy mature storm clouds!
		var flash: float = maxf(float(c["flash"]) - delta * 6.5, 0.0)
		if precipitating and moisture > 0.78 and not is_cold:
			var cd: float = float(c["lightning_cd"]) - delta
			if cd <= 0.0:
				flash = 1.0
				cd = _rng.randf_range(3.5, 9.5)
			c["lightning_cd"] = cd
		c["flash"] = flash

		var mat: ShaderMaterial = c["material"]
		mat.set_shader_parameter("lit_color", _cloud_lit)
		mat.set_shader_parameter("shadow_color", _cloud_shadow)
		mat.set_shader_parameter("sun_direction", _sun_dir)
		mat.set_shader_parameter("sun_color", _sun_color)
		mat.set_shader_parameter("sun_energy", _sun_energy)
		mat.set_shader_parameter("storm_darkness", clampf((moisture - 0.48) * 1.85, 0.0, 1.0))
		mat.set_shader_parameter("lightning_flash", flash)
		mat.set_shader_parameter("cloud_opacity", op)

		# Update delicate falling drizzle / snow streaks beneath the cloud belly!
		var drizzle_node: MultiMeshInstance3D = c["drizzle"]
		var drizzle_mat: ShaderMaterial = c["drizzle_mat"]
		if precipitating and moisture > 0.14:
			drizzle_node.visible = true
			var drop_dist := maxf(node.position.y - maxf(ground_y, _terrain.water_level), 14.0)
			var parent_y_s := maxf(node.scale.y, 1.0)
			var local_h := drop_dist / parent_y_s
			drizzle_node.position = Vector3(0.0, -0.05, 0.0)
			drizzle_node.scale = Vector3(0.88, local_h, 0.88)
			var strength := clampf((moisture - 0.12) / 0.78, 0.0, 1.0)
			drizzle_mat.set_shader_parameter("intensity", 0.35 + strength * 0.65)
			drizzle_mat.set_shader_parameter("is_snow", 1.0 if is_cold else 0.0)
			var d_tint := Color(0.92, 0.96, 1.0) if is_cold else _cloud_lit.lerp(Color(0.76, 0.86, 0.98), 0.55)
			drizzle_mat.set_shader_parameter("drizzle_color", d_tint * clampf(0.42 + _sun_energy * 0.38, 0.38, 1.15))
		else:
			drizzle_node.visible = false

		# Empty spent clouds dissipate cleanly once below minimum threshold
		if not over_water and not precipitating and moisture < 0.09 and _clouds.size() - remove_indices.size() > min_clouds:
			remove_indices.append(i)

	# Clean up dissipated clouds from back to front
	for idx in range(remove_indices.size() - 1, -1, -1):
		var ri := remove_indices[idx]
		var old_node: Node = _clouds[ri]["node"]
		if is_instance_valid(old_node):
			old_node.queue_free()
		_clouds.remove_at(ri)


func sample_precipitation_at(world_pos: Vector3) -> Dictionary:
	# STRICT RULE: ZERO rain and ZERO snow unless directly underneath a precipitating cloud!
	var pos_xz := Vector2(world_pos.x, world_pos.z)
	var rain_amt := 0.0
	var snow_amt := 0.0
	var storm_amt := 0.0
	var under_any_cloud := false
	var active_rain_clouds := 0

	for c: Dictionary in _clouds:
		var precipitating: bool = c["precipitating"]
		var moisture: float = c["moisture"]
		var radius_now := float(c["base_radius"]) * lerpf(0.32, 1.38, moisture)
		var dist := pos_xz.distance_to(c["pos"])
		if dist < radius_now * 1.15:
			under_any_cloud = true
		if not precipitating:
			continue
		active_rain_clouds += 1
		if dist < radius_now * 1.08:
			var edge_falloff := 1.0 - smoothstep(radius_now * 0.42, radius_now * 1.08, dist)
			var strength := clampf((moisture - 0.10) / 0.75, 0.0, 1.0) * edge_falloff
			if c["is_snow"] or world_pos.y >= _snow_line_y - 6.0:
				snow_amt = maxf(snow_amt, strength)
			else:
				rain_amt = maxf(rain_amt, strength)
			storm_amt = maxf(storm_amt, clampf((moisture - 0.55) * 2.1, 0.0, 1.0) * edge_falloff)

	var label := "Clear Skies"
	if snow_amt > 0.55:
		label = "Snowstorm"
	elif snow_amt > 0.05:
		label = "Snow Shower"
	elif rain_amt > 0.60:
		label = "Heavy Storm"
	elif rain_amt > 0.05:
		label = "Light Rain"
	elif under_any_cloud:
		label = "Cloudy Overhead"
	elif _heat_factor > 0.65:
		label = "Warm & Evaporating"

	return {
		"rain": rain_amt,
		"snow": snow_amt,
		"storm": storm_amt,
		"label": label,
		"cloud_count": _clouds.size(),
		"active_precip": active_rain_clouds,
	}
