class_name WeatherSystem
extends Node3D

@export var max_clouds: int = 16
@export var min_clouds: int = 9
@export var wind_direction: Vector2 = Vector2(0.86, 0.51)
@export var wind_speed: float = 8.2

var _terrain: TerrainGenerator
var _cloud_shader: Shader
var _drizzle_shader: Shader
var _box_mesh: BoxMesh
var _drizzle_quad: QuadMesh
var _vapor_mm: MultiMeshInstance3D
var _vapor_mat: ShaderMaterial

var _clouds: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

var _sun_dir: Vector3 = Vector3(0.4, 0.5, 0.7)
var _sun_color: Color = Color(1.0, 0.85, 0.65)
var _sun_energy: float = 1.6
var _cloud_lit: Color = Color(1.0, 0.94, 0.86)
var _cloud_shadow: Color = Color(0.26, 0.32, 0.46)
var _heat_factor: float = 0.65
var _snow_line_y: float = 46.0
var _time_acc: float = 0.0
var _spawn_timer: float = 0.0


func _ready() -> void:
	_setup_resources()


func _setup_resources() -> void:
	if _cloud_shader == null:
		_cloud_shader = load("res://shaders/volumetric_cloud.gdshader") as Shader

	if _drizzle_shader == null:
		_drizzle_shader = load("res://shaders/drizzle_curtain.gdshader") as Shader

	if _box_mesh == null:
		# Unit cube scaled per-cloud to exact bounding half-extents (cull_front raymarched!)
		_box_mesh = BoxMesh.new()
		_box_mesh.size = Vector3(2.0, 2.0, 2.0)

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
		_vapor_mm.custom_aabb = AABB(Vector3(-2500.0, -200.0, -2500.0), Vector3(5000.0, 700.0, 5000.0))
		add_child(_vapor_mm)


func populate(terrain: TerrainGenerator) -> void:
	_setup_resources()
	_terrain = terrain
	_snow_line_y = terrain.water_level + terrain.height_scale * 0.44
	_rng.seed = terrain.noise_seed * 6421 + 313

	for c: Dictionary in _clouds:
		var node: Node = c["node"]
		if is_instance_valid(node):
			node.queue_free()
	_clouds.clear()

	_populate_evaporation_plumes()

	# Seed dramatic volumetric weather fronts evenly across the square island!
	for i in range(14):
		var half_w := terrain.get_half_width() * 1.15
		var half_l := terrain.get_half_length() * 1.15
		var pos := Vector2(_rng.randf_range(-half_w, half_w), _rng.randf_range(-half_l, half_l))
		var init_moisture := _rng.randf_range(0.35, 0.90)
		if i < 6:
			var a := (float(i) / 6.0) * TAU + _rng.randf_range(-0.3, 0.3)
			var r := _rng.randf_range(0.18, 0.72) * minf(half_w, half_l)
			pos = Vector2(cos(a) * r, sin(a) * r)
			init_moisture = _rng.randf_range(0.68, 0.94)
		_spawn_cloud(pos, init_moisture)


func _populate_evaporation_plumes() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)

	var positions: Array[Vector3] = []
	var customs: Array[Color] = []
	var half_w := _terrain.get_half_width() * 1.1
	var half_l := _terrain.get_half_length() * 0.95
	var water_y := _terrain.water_level

	var attempts := 0
	while positions.size() < 260 and attempts < 2800:
		attempts += 1
		var wx := _rng.randf_range(-half_w, half_w)
		var wz := _rng.randf_range(-half_l, half_l)
		var wy := _terrain.get_height_at(wx, wz)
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
	root.name = "VolumetricCloudFront"

	var mat := ShaderMaterial.new()
	mat.shader = _cloud_shader
	var c_seed := _rng.randf_range(0.0, 100.0)
	mat.set_shader_parameter("noise_seed", c_seed)

	var cloud_mi := MeshInstance3D.new()
	cloud_mi.name = "CloudVolume"
	cloud_mi.mesh = _box_mesh
	cloud_mi.material_override = mat
	cloud_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Wide render priority so clouds layer cleanly over opaque sky/mountains and behind UI
	root.add_child(cloud_mi)

	# Delicate falling drizzle / snowfall streak particles underneath the giant cloud front
	var drizzle_mat := ShaderMaterial.new()
	drizzle_mat.shader = _drizzle_shader

	var drizzle_mm := MultiMesh.new()
	drizzle_mm.transform_format = MultiMesh.TRANSFORM_3D
	drizzle_mm.use_custom_data = true
	drizzle_mm.mesh = _drizzle_quad
	drizzle_mm.instance_count = 72
	for d_i in range(72):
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

	var base_hx := _rng.randf_range(125.0, 210.0)
	var base_hz := base_hx * _rng.randf_range(0.76, 1.24)
	var base_hy := _rng.randf_range(44.0, 68.0)
	var alt := _terrain.water_level + _rng.randf_range(138.0, 205.0)
	root.position = Vector3(pos_xz.x, alt, pos_xz.y)
	add_child(root)

	_clouds.append({
		"node": root,
		"volume": cloud_mi,
		"material": mat,
		"drizzle": drizzle_node,
		"drizzle_mat": drizzle_mat,
		"pos": pos_xz,
		"alt": alt,
		"base_hx": base_hx,
		"base_hy": base_hy,
		"base_hz": base_hz,
		"moisture": clampf(initial_moisture, 0.12, 1.0),
		"precipitating": initial_moisture >= 0.66,
		"is_snow": false,
		"speed_mul": _rng.randf_range(0.72, 1.28),
		"flash": 0.0,
		"lightning_cd": _rng.randf_range(3.0, 10.0),
		"opacity": 0.0,
	})


func update_lighting(sun_dir: Vector3, sun_col: Color, sun_energy: float, cloud_lit: Color, cloud_shadow: Color) -> void:
	_sun_dir = sun_dir
	_sun_color = sun_col
	_sun_energy = sun_energy
	_cloud_lit = cloud_lit
	_cloud_shadow = cloud_shadow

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

	# Heated water continually nucleates new vast cloud fronts over warm lakes/ocean!
	if _spawn_timer > 5.5 and _clouds.size() < max_clouds:
		_spawn_timer = 0.0
		var spawn_prob := 0.35 + _heat_factor * 0.55
		if _rng.randf() < spawn_prob or _clouds.size() < min_clouds:
			var half_w := _terrain.get_half_width() * 1.1
			var half_l := _terrain.get_half_length() * 0.95
			for _t in range(10):
				var wx := _rng.randf_range(-half_w, half_w)
				var wz := _rng.randf_range(-half_l, half_l)
				if _terrain.get_height_at(wx, wz) < _terrain.water_level:
					_spawn_cloud(Vector2(wx, wz), _rng.randf_range(0.28, 0.52))
					break

	var wind_n := wind_direction.normalized()
	var wrap_x := _terrain.get_half_width() * 1.65
	var min_z_wrap := _terrain.get_min_z() - 260.0
	var max_z_wrap := _terrain.get_max_z() + 260.0
	var remove_indices: Array[int] = []

	for i in range(_clouds.size()):
		var c: Dictionary = _clouds[i]
		var pos: Vector2 = c["pos"]
		pos += wind_n * wind_speed * float(c["speed_mul"]) * delta

		if pos.x > wrap_x:
			pos.x = -wrap_x
		elif pos.x < -wrap_x:
			pos.x = wrap_x
		if pos.y > max_z_wrap:
			pos.y = min_z_wrap
		elif pos.y < min_z_wrap:
			pos.y = max_z_wrap
		c["pos"] = pos

		var ground_y := _terrain.get_height_at(pos.x, pos.y)
		var over_water := ground_y < _terrain.water_level
		var is_cold := ground_y >= _snow_line_y - 10.0
		c["is_snow"] = is_cold

		var moisture: float = c["moisture"]
		var precipitating: bool = c["precipitating"]

		# --- HYDROLOGICAL CYCLE ---
		if over_water:
			moisture += _heat_factor * 0.044 * delta
		elif not precipitating:
			moisture += 0.006 * delta

		if not precipitating and moisture >= 0.66:
			precipitating = true
		elif precipitating and moisture <= 0.14:
			precipitating = false

		if precipitating:
			var drain_rate := 0.036 if not is_cold else 0.025
			moisture -= drain_rate * delta

		moisture = clampf(moisture, 0.0, 1.0)
		c["moisture"] = moisture
		c["precipitating"] = precipitating

		# Vast physical cloud dimensions evolve smoothly with moisture!
		var scale_xz := lerpf(0.45, 1.48, moisture)
		var scale_y := lerpf(0.50, 1.38, moisture)
		var hx := float(c["base_hx"]) * scale_xz
		var hy := float(c["base_hy"]) * scale_y
		var hz := float(c["base_hz"]) * scale_xz

		var node: Node3D = c["node"]
		var bob := sin(_time_acc * 0.32 + float(i) * 2.1) * 2.2
		var world_center := Vector3(pos.x, float(c["alt"]) + bob, pos.y)
		node.position = world_center

		var cloud_mi: MeshInstance3D = c["volume"]
		cloud_mi.scale = Vector3(hx, hy, hz)

		var target_op := smoothstep(0.06, 0.28, moisture)
		var op: float = lerpf(float(c["opacity"]), target_op, clampf(delta * 2.0, 0.0, 1.0))
		c["opacity"] = op

		# Occasional dramatic internal lightning flash inside heavy mature storms!
		var flash: float = maxf(float(c["flash"]) - delta * 6.0, 0.0)
		if precipitating and moisture > 0.76 and not is_cold:
			var cd: float = float(c["lightning_cd"]) - delta
			if cd <= 0.0:
				flash = 1.0
				cd = _rng.randf_range(3.5, 9.0)
			c["lightning_cd"] = cd
		c["flash"] = flash

		var mat: ShaderMaterial = c["material"]
		mat.set_shader_parameter("box_half_extents", Vector3(hx, hy, hz))
		mat.set_shader_parameter("cloud_center_world", world_center)
		mat.set_shader_parameter("sun_direction", _sun_dir)
		mat.set_shader_parameter("sun_color", _sun_color)
		mat.set_shader_parameter("sun_energy", _sun_energy)
		mat.set_shader_parameter("lit_color", _cloud_lit)
		mat.set_shader_parameter("shadow_color", _cloud_shadow)
		mat.set_shader_parameter("coverage", lerpf(0.28, 0.74, moisture))
		mat.set_shader_parameter("density", lerpf(0.45, 1.15, moisture))
		mat.set_shader_parameter("storm_darkness", clampf((moisture - 0.45) * 1.85, 0.0, 1.0))
		mat.set_shader_parameter("lightning_flash", flash)
		mat.set_shader_parameter("opacity_mul", op)

		# Delicate falling drizzle / snowfall wisps across the cloud belly
		var drizzle_node: MultiMeshInstance3D = c["drizzle"]
		var drizzle_mat: ShaderMaterial = c["drizzle_mat"]
		if precipitating and moisture > 0.14:
			drizzle_node.visible = true
			var base_cloud_y := world_center.y - hy * 0.52
			var drop_dist := maxf(base_cloud_y - maxf(ground_y, _terrain.water_level), 22.0)
			drizzle_node.position = Vector3(0.0, -hy * 0.52, 0.0)
			drizzle_node.scale = Vector3(hx * 0.72, drop_dist, hz * 0.72)
			var strength := clampf((moisture - 0.12) / 0.78, 0.0, 1.0)
			drizzle_mat.set_shader_parameter("intensity", 0.35 + strength * 0.65)
			drizzle_mat.set_shader_parameter("is_snow", 1.0 if is_cold else 0.0)
			var d_tint := Color(0.92, 0.96, 1.0) if is_cold else _cloud_lit.lerp(Color(0.76, 0.86, 0.98), 0.55)
			drizzle_mat.set_shader_parameter("drizzle_color", d_tint * clampf(0.42 + _sun_energy * 0.38, 0.38, 1.15))
		else:
			drizzle_node.visible = false

		if not over_water and not precipitating and moisture < 0.10 and _clouds.size() - remove_indices.size() > min_clouds:
			remove_indices.append(i)

	for idx in range(remove_indices.size() - 1, -1, -1):
		var ri := remove_indices[idx]
		var old_node: Node = _clouds[ri]["node"]
		if is_instance_valid(old_node):
			old_node.queue_free()
		_clouds.remove_at(ri)


func sample_precipitation_at(world_pos: Vector3) -> Dictionary:
	# STRICT RULE: ZERO rain and ZERO snow unless directly under a precipitating cloud front!
	var pos_xz := Vector2(world_pos.x, world_pos.z)
	var rain_amt := 0.0
	var snow_amt := 0.0
	var storm_amt := 0.0
	var under_any_cloud := false
	var active_rain_clouds := 0

	for c: Dictionary in _clouds:
		var precipitating: bool = c["precipitating"]
		var moisture: float = c["moisture"]
		var scale_xz := lerpf(0.45, 1.48, moisture)
		var eff_r := maxf(float(c["base_hx"]), float(c["base_hz"])) * scale_xz * 0.72
		var dist := pos_xz.distance_to(c["pos"])
		if dist < eff_r * 1.1:
			under_any_cloud = true
		if not precipitating:
			continue
		active_rain_clouds += 1
		if dist < eff_r * 1.05:
			var edge_falloff := 1.0 - smoothstep(eff_r * 0.35, eff_r * 1.05, dist)
			var strength := clampf((moisture - 0.10) / 0.75, 0.0, 1.0) * edge_falloff
			if c["is_snow"] or world_pos.y >= _snow_line_y - 6.0:
				snow_amt = maxf(snow_amt, strength)
			else:
				rain_amt = maxf(rain_amt, strength)
			storm_amt = maxf(storm_amt, clampf((moisture - 0.52) * 2.1, 0.0, 1.0) * edge_falloff)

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
