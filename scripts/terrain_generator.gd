class_name TerrainGenerator
extends MeshInstance3D

signal terrain_generated

@export var terrain_size: float = 2400.0
@export var terrain_width: float = 460.0
@export var terrain_length: float = 2400.0
@export var resolution_x: int = 116
@export var resolution_z: int = 300
@export var resolution: int = 260
@export var height_scale: float = 152.0
@export var water_level: float = 4.0
@export var noise_seed: int = 42
@export var ruggedness: float = 1.0
@export var snow_bias: float = 0.0
@export var water_features_scale: float = 1.0
@export var tree_density_scale: float = 1.0
@export var christmas_spirit_scale: float = 1.0

var _heights: PackedFloat32Array = PackedFloat32Array()
var _normals: PackedVector3Array = PackedVector3Array()
var _grid_x: int = 0
var _grid_z: int = 0
var _step_x: float = 1.0
var _step_z: float = 1.0
var _half_w: float = 230.0
var _half_l: float = 1200.0
var _north_pole_pos: Vector3 = Vector3(0.0, 20.0, -960.0)

# Seamless forward spring extension (Leg 2: z from -_half_l down to -_half_l - _fwd_length)
# Built up front during world setup so both halves of the journey are consistent from frame 1.
var _fwd_mesh_inst: MeshInstance3D = null
var _fwd_heights: PackedFloat32Array = PackedFloat32Array()
var _fwd_normals: PackedVector3Array = PackedVector3Array()
var _fwd_length: float = 2400.0
var _fwd_res_z: int = 300
var _fwd_grid_z: int = 0
var _fwd_step_z: float = 8.0
var _has_fwd: bool = false

var _noise_base: FastNoiseLite = FastNoiseLite.new()
var _noise_ridge: FastNoiseLite = FastNoiseLite.new()
var _noise_detail: FastNoiseLite = FastNoiseLite.new()
var _noise_warp: FastNoiseLite = FastNoiseLite.new()
var _noise_biome: FastNoiseLite = FastNoiseLite.new()
var _ponds: Array[Dictionary] = []
var _lake_islands: Array[Dictionary] = []
var river_paths: Array[PackedVector3Array] = []
var extra_height_provider: Node = null

var terrain_material: ShaderMaterial


func _ready() -> void:
	_setup_material()


func _setup_material() -> void:
	if terrain_material == null:
		var shader := load("res://shaders/terrain.gdshader") as Shader
		terrain_material = ShaderMaterial.new()
		terrain_material.shader = shader
	terrain_material.set_shader_parameter("water_level", water_level)
	material_override = terrain_material


func get_half_width() -> float:
	return _half_w


func get_half_length() -> float:
	return _half_l


func get_min_z() -> float:
	return (-_half_l - _fwd_length) if _has_fwd else -_half_l


func get_max_z() -> float:
	return _half_l


func has_forward_leg() -> bool:
	return _has_fwd


func clear_forward_leg() -> void:
	_has_fwd = false
	_fwd_heights.clear()
	_fwd_normals.clear()
	if _fwd_mesh_inst != null and is_instance_valid(_fwd_mesh_inst):
		_fwd_mesh_inst.queue_free()
	_fwd_mesh_inst = null


func get_north_progress(wz: float) -> float:
	# Triangle-wave latitude across both legs:
	# Leg 1 (+_half_l -> -_half_l): 0.0 (warm south) -> 1.0 (Arctic North Pole)
	# Leg 2 (-_half_l -> -_half_l - _fwd_length): 1.0 (North Pole) -> 0.0 (forward valley finish!)
	var leg_len := maxf(terrain_length, 1.0)
	if wz >= -_half_l:
		return clampf((_half_l - wz) / leg_len, 0.0, 1.0)
	return clampf(1.0 - ((-_half_l - wz) / maxf(_fwd_length, 1.0)), 0.0, 1.0)


func get_snow_line_at(wz: float) -> float:
	# Snowline stays high through lush green & compact autumn, then plunges fast into vast snowy Christmas hills!
	var nt := get_north_progress(wz)
	return water_level + lerpf(height_scale * 0.56, -3.0, smoothstep(0.32, 0.62, nt)) - snow_bias * height_scale


func get_north_pole_position() -> Vector3:
	return _north_pole_pos


func apply_world_config(cfg: Dictionary) -> void:
	if cfg.has("world_width"):
		terrain_width = clampf(float(cfg["world_width"]), 120.0, 2400.0)
	if cfg.has("world_length"):
		terrain_length = clampf(float(cfg["world_length"]), 300.0, 8000.0)
	if cfg.has("height_scale"):
		height_scale = clampf(float(cfg["height_scale"]), 20.0, 420.0)
	if cfg.has("water_level"):
		water_level = clampf(float(cfg["water_level"]), -15.0, 60.0)
	if cfg.has("ruggedness"):
		ruggedness = clampf(float(cfg["ruggedness"]), 0.1, 3.0)
	if cfg.has("snow_bias"):
		snow_bias = clampf(float(cfg["snow_bias"]), -0.50, 0.80)
	if cfg.has("water_features"):
		water_features_scale = clampf(float(cfg["water_features"]), 0.0, 3.5)
	if cfg.has("tree_density"):
		tree_density_scale = clampf(float(cfg["tree_density"]), 0.0, 3.0)
	if cfg.has("christmas_spirit"):
		christmas_spirit_scale = clampf(float(cfg["christmas_spirit"]), 0.0, 3.0)

	# Keep crisp vertex density across tiny pocket worlds and huge 16 km expeditions alike
	resolution_x = clampi(int(round(terrain_width / 4.0)), 48, 220)
	resolution_z = clampi(int(round(terrain_length / 8.0)), 64, 680)


func get_world_config() -> Dictionary:
	return {
		"seed": noise_seed,
		"world_width": terrain_width,
		"world_length": terrain_length,
		"height_scale": height_scale,
		"water_level": water_level,
		"ruggedness": ruggedness,
		"snow_bias": snow_bias,
		"water_features": water_features_scale,
		"tree_density": tree_density_scale,
		"christmas_spirit": christmas_spirit_scale,
	}


func generate(p_seed: int = -999999, p_height_scale: float = -1.0, p_water_level: float = -999999.0) -> void:
	if p_seed != -999999:
		noise_seed = p_seed
	if p_height_scale > 0.0:
		height_scale = p_height_scale
	if p_water_level > -99999.0:
		water_level = p_water_level

	_setup_material()
	_configure_noise()
	clear_forward_leg()

	terrain_size = terrain_length
	_grid_x = resolution_x + 1
	_grid_z = resolution_z + 1
	_step_x = terrain_width / float(resolution_x)
	_step_z = terrain_length / float(resolution_z)
	_half_w = terrain_width * 0.5
	_half_l = terrain_length * 0.5
	_generate_ponds()
	_generate_lake_islands()

	var vert_count := _grid_x * _grid_z
	_heights.resize(vert_count)
	_normals.resize(vert_count)

	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	vertices.resize(vert_count)
	uvs.resize(vert_count)
	colors.resize(vert_count)

	for z in range(_grid_z):
		var wz := -_half_l + float(z) * _step_z
		for x in range(_grid_x):
			var wx := -_half_w + float(x) * _step_x
			var idx := z * _grid_x + x
			var h := _sample_procedural_height(wx, wz)
			_heights[idx] = h
			vertices[idx] = Vector3(wx, h, wz)
			uvs[idx] = Vector2(float(x) / float(resolution_x), float(z) / float(resolution_z))

			# Store moisture noise in vertex color R for meadow/moss variation
			var moisture := clampf(_noise_detail.get_noise_2d(wx * 0.8 + 137.0, wz * 0.8 - 91.0) * 0.5 + 0.5, 0.0, 1.0)
			colors[idx] = Color(moisture, 0.0, 0.0, 1.0)

	# Trace & carve alpine & glacial rivers flowing down the flanking ridges into the corridor basins
	_generate_and_carve_rivers()
	for idx in range(vert_count):
		vertices[idx].y = _heights[idx]

	# Compute smooth normals using central differences
	for z in range(_grid_z):
		var z_prev := maxi(z - 1, 0)
		var z_next := mini(z + 1, _grid_z - 1)
		for x in range(_grid_x):
			var x_prev := maxi(x - 1, 0)
			var x_next := mini(x + 1, _grid_x - 1)

			var h_l := _heights[z * _grid_x + x_prev]
			var h_r := _heights[z * _grid_x + x_next]
			var h_d := _heights[z_prev * _grid_x + x]
			var h_u := _heights[z_next * _grid_x + x]

			var dx := float(x_next - x_prev) * _step_x
			var dz := float(z_next - z_prev) * _step_z
			var n := Vector3(-(h_r - h_l) / maxf(dx, 0.001), 1.0, -(h_u - h_d) / maxf(dz, 0.001)).normalized()
			_normals[z * _grid_x + x] = n

	# Build triangle indices
	var indices := PackedInt32Array()
	indices.resize(resolution_x * resolution_z * 6)
	var i := 0
	for z in range(resolution_z):
		for x in range(resolution_x):
			var tl := z * _grid_x + x
			var tr := tl + 1
			var bl := tl + _grid_x
			var br := bl + 1

			indices[i] = tl
			indices[i + 1] = tr
			indices[i + 2] = bl
			indices[i + 3] = tr
			indices[i + 4] = br
			indices[i + 5] = bl
			i += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var arr_mesh := ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = arr_mesh

	var np_z := -_half_l * 0.80
	var np_y := _sample_height_fast(0.0, np_z)
	_north_pole_pos = Vector3(0.0, np_y, np_z)

	terrain_material.set_shader_parameter("water_level", water_level)
	terrain_material.set_shader_parameter("height_scale", height_scale)
	terrain_material.set_shader_parameter("terrain_length", terrain_length)
	terrain_material.set_shader_parameter("snow_bias", snow_bias)
	emit_signal("terrain_generated")


func set_water_level(level: float) -> void:
	water_level = level
	if terrain_material != null:
		terrain_material.set_shader_parameter("water_level", water_level)


func _configure_noise() -> void:
	_noise_base.seed = noise_seed
	_noise_base.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_base.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise_base.fractal_octaves = 5
	_noise_base.fractal_lacunarity = 2.05
	_noise_base.fractal_gain = 0.48
	_noise_base.frequency = 0.0028

	_noise_ridge.seed = noise_seed + 101
	_noise_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_noise_ridge.fractal_octaves = 4
	_noise_ridge.fractal_lacunarity = 2.15
	_noise_ridge.fractal_gain = 0.52
	_noise_ridge.frequency = 0.0032

	_noise_detail.seed = noise_seed + 307
	_noise_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_detail.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise_detail.fractal_octaves = 3
	_noise_detail.frequency = 0.018

	_noise_warp.seed = noise_seed + 509
	_noise_warp.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_warp.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise_warp.fractal_octaves = 2
	_noise_warp.frequency = 0.0036

	# Broad biome mask noise that weaves alpine peaks, meadows, and valleys throughout the map
	_noise_biome.seed = noise_seed + 823
	_noise_biome.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_biome.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise_biome.fractal_octaves = 3
	_noise_biome.frequency = 0.0024


func _generate_ponds() -> void:
	_ponds.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = noise_seed * 4871 + 239

	# Scale pond count cleanly with world length AND the user's Ponds & Rivers setting (0 = dry!)
	if water_features_scale <= 0.01:
		return
	var len_scale := clampf(terrain_length / 2400.0, 0.25, 3.2)
	var count := clampi(int(round(20.0 * len_scale * water_features_scale)), 1, 80)
	for i in range(count):
		var z_t := lerpf(0.08, 0.86, float(i) / float(count)) + rng.randf_range(-0.03, 0.03)
		var cz := lerpf(_half_l * 0.86, -_half_l * 0.82, clampf(z_t, 0.04, 0.92))
		var cx := rng.randf_range(-_half_w * 0.56, _half_w * 0.56)
		var rx := rng.randf_range(20.0, 42.0)
		var rz := rx * rng.randf_range(0.68, 1.42)
		var rot := rng.randf_range(0.0, TAU)
		_ponds.append({
			"center": Vector2(cx, cz),
			"rx": rx,
			"rz": rz,
			"cos_r": cos(rot),
			"sin_r": sin(rot),
			"depth": rng.randf_range(4.2, 8.8),
		})


func _generate_lake_islands() -> void:
	_lake_islands.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = noise_seed * 3319 + 881

	# Scenic starter lake islands near the southern end of the corridor
	var lake_z := _half_l * 0.62
	_lake_islands.append({
		"center": Vector2(rng.randf_range(-16.0, 16.0), lake_z + rng.randf_range(-16.0, 16.0)),
		"rx": rng.randf_range(24.0, 34.0),
		"rz": rng.randf_range(20.0, 30.0),
		"cos_r": cos(rng.randf_range(0.0, TAU)),
		"sin_r": sin(rng.randf_range(0.0, TAU)),
		"height": rng.randf_range(12.0, 20.0),
	})

	for i in range(2):
		var a := (float(i) / 2.0) * TAU + rng.randf_range(-0.4, 0.4)
		var dist := rng.randf_range(46.0, 68.0)
		var rx := rng.randf_range(12.0, 20.0)
		var rot := rng.randf_range(0.0, TAU)
		_lake_islands.append({
			"center": Vector2(cos(a) * dist, lake_z + sin(a) * dist),
			"rx": rx,
			"rz": rx * rng.randf_range(0.72, 1.32),
			"cos_r": cos(rot),
			"sin_r": sin(rot),
			"height": rng.randf_range(8.5, 15.0),
		})


func _sample_procedural_height(wx: float, wz: float) -> float:
	# North progression: 0.0 at warm lush south (+Z) -> 1.0 at glacial arctic North Pole (-Z)!
	var north_t := get_north_progress(wz)

	# Domain warp for sweeping organic valleys, passes, and ridgelines
	var warp_x := _noise_warp.get_noise_2d(wx, wz) * 82.0
	var warp_z := _noise_warp.get_noise_2d(wx + 540.0, wz - 420.0) * 95.0
	var qx := wx + warp_x
	var qz := wz + warp_z

	var base_n := _noise_base.get_noise_2d(qx, qz) * 0.5 + 0.5
	var ridge_n := _noise_ridge.get_noise_2d(qx * 1.18, qz * 1.18) * 0.5 + 0.5
	var glacier_ridge := _noise_ridge.get_noise_2d(qx * 2.1 - 190.0, qz * 1.85 + 310.0) * 0.5 + 0.5
	var detail_n := _noise_detail.get_noise_2d(wx, wz)

	# Biome field: rolling meadows in the south gradually turn sharper, taller, ridgier & glaciery moving north!
	var biome_raw := _noise_biome.get_noise_2d(qx * 0.92 + 120.0, qz * 0.92 - 80.0) * 0.5 + 0.5
	var mountain_zone := clampf(smoothstep(0.42, 0.76, biome_raw) + north_t * 0.58, 0.0, 1.0)
	var arctic_push := smoothstep(0.28, 0.92, north_t)

	# Flanking coastal edges along East/West + natural ocean taper at south & north ends
	var rx_norm := absf(wx) / maxf(_half_w, 1.0)
	var rz_norm := maxf(wz, 0.0) / maxf(_half_l, 1.0)
	var warp_edge := _noise_base.get_noise_2d(wx * 0.52, wz * 0.52) * 0.12
	var coast_x := 1.0 - smoothstep(0.70, 1.02, rx_norm + warp_edge)
	# Keep the northern summit edge open so the forward delivery leg stitches seamlessly past the North Pole!
	var coast_z := 1.0 - smoothstep(0.84, 1.02, rz_norm + warp_edge * 0.5)
	var coast_taper := coast_x * coast_z

	# Scenic starter lake near the south (+Z * 0.62)
	var starter_lake_d := Vector2(wx / 108.0, (wz - _half_l * 0.62) / 118.0).length()
	var lake_mask := smoothstep(0.24, 0.95, starter_lake_d + warp_edge * 0.8)

	# Winding central expedition corridor pass so you always have exciting traversable valleys & ridges heading north!
	var pass_center_x := sin(wz * 0.0042 + float(noise_seed) * 0.7) * (_half_w * 0.24)
	var pass_dist := absf(wx - pass_center_x) / (_half_w * 0.42)
	var valley_carve := (1.0 - smoothstep(0.0, 1.0, pass_dist)) * lerpf(0.24, 0.12, arctic_push)

	# Elevation ramps steadily higher, sharper, and more arctic-glaciery moving north!
	var rolling := pow(base_n, 1.15) * lerpf(0.22, 0.36, arctic_push)
	var peaks := pow(ridge_n, lerpf(1.65, 1.15, arctic_push)) * lerpf(0.22, 0.76, mountain_zone) * ruggedness
	var arctic_spires := pow(glacier_ridge, 1.35) * arctic_push * (0.20 + 0.18 * smoothstep(0.3, 1.0, pass_dist)) * ruggedness
	var north_climb := smoothstep(0.08, 0.92, north_t) * 0.38
	var corridor_flanks := smoothstep(0.38, 0.82, rx_norm) * lerpf(0.14, 0.28, arctic_push)

	var elevation := (rolling * 0.72 + peaks * 0.78 + arctic_spires + north_climb + corridor_flanks - valley_carve) * lake_mask * coast_taper
	elevation += detail_n * (0.025 + 0.025 * arctic_push)
	elevation = lerpf(-0.11, elevation, coast_taper)

	var raw_h := (elevation - 0.10) * height_scale

	# Carve a dramatic broad Arctic North Pole plateau summit right at (0, -_half_l * 0.80)
	var np_d := Vector2(wx / 72.0, (wz + _half_l * 0.80) / 72.0).length()
	if np_d < 1.8:
		var t_np := 1.0 - smoothstep(0.0, 1.8, np_d)
		var plateau_h := water_level + height_scale * 0.56
		var flat_top := 1.0 - smoothstep(0.0, 0.42, np_d)
		raw_h = lerpf(raw_h, plateau_h + detail_n * 2.2, t_np * 0.72 + flat_top * 0.28)

	# Carve charming organic smaller ponds with smooth rounded shorelines dipped below water_level
	for p: Dictionary in _ponds:
		var c: Vector2 = p["center"]
		var dx := wx - c.x
		var dz := wz - c.y
		var rx: float = p["rx"]
		var rz: float = p["rz"]
		var max_r := maxf(rx, rz) * 1.9
		if absf(dx) > max_r or absf(dz) > max_r:
			continue

		var cos_r: float = p["cos_r"]
		var sin_r: float = p["sin_r"]
		var lx := (dx * cos_r - dz * sin_r) / rx
		var lz := (dx * sin_r + dz * cos_r) / rz
		# Add subtle organic contour wobble so ponds are natural kidney/oval shapes
		var wobble := _noise_detail.get_noise_2d(wx * 0.9 + c.y * 0.3, wz * 0.9 - c.x * 0.3) * 0.24
		var d := sqrt(lx * lx + lz * lz) + wobble

		if d < 1.65:
			# Smooth depression toward pond bed below water_level, gently blending into surrounding bank
			var pond_bed := water_level - float(p["depth"])
			var t_inner := 1.0 - smoothstep(0.0, 0.95, d)
			var t_bank := 1.0 - smoothstep(0.75, 1.65, d)
			var target_h := lerpf(raw_h, water_level + 1.8, t_bank * 0.65)
			raw_h = lerpf(target_h, pond_bed, t_inner * t_inner)

	# Raise scenic walkable islands right inside the middle of the central lake
	for isl: Dictionary in _lake_islands:
		var c: Vector2 = isl["center"]
		var dx := wx - c.x
		var dz := wz - c.y
		var rx: float = isl["rx"]
		var rz: float = isl["rz"]
		var max_r := maxf(rx, rz) * 1.85
		if absf(dx) > max_r or absf(dz) > max_r:
			continue

		var cos_r: float = isl["cos_r"]
		var sin_r: float = isl["sin_r"]
		var lx := (dx * cos_r - dz * sin_r) / rx
		var lz := (dx * sin_r + dz * cos_r) / rz
		var wobble := _noise_detail.get_noise_2d(wx * 1.15 - c.x * 0.4, wz * 1.15 + c.y * 0.4) * 0.28
		var d := sqrt(lx * lx + lz * lz) + wobble

		if d < 1.55:
			var t_rise := 1.0 - smoothstep(0.0, 1.55, d)
			var peak_shape := pow(t_rise, 1.35)
			var ridge_bump := (_noise_detail.get_noise_2d(wx * 1.6, wz * 1.6) * 0.5 + 0.5) * 3.8 * t_rise
			var isl_h := water_level - 3.5 + peak_shape * (float(isl["height"]) + 3.5) + ridge_bump
			raw_h = maxf(raw_h, isl_h)

	# Soft underwater floor clamp so refractions reveal attractive sandbanks
	if raw_h < -16.0:
		raw_h = -16.0 + (raw_h + 16.0) * 0.25

	return raw_h


func _generate_and_carve_rivers() -> void:
	river_paths.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = noise_seed * 7331 + 521

	if water_features_scale <= 0.01:
		return
	var len_scale := clampf(terrain_length / 2400.0, 0.25, 3.2)
	var target_rivers := clampi(int(round(5.0 * len_scale * water_features_scale)), 1, 20)
	for r_idx in range(target_rivers):
		# Springs on the flanking east/west ridges flowing down into the central valley corridor
		var side := -1.0 if (r_idx % 2 == 0) else 1.0
		var z_pos := lerpf(_half_l * 0.65, -_half_l * 0.55, float(r_idx) / float(maxi(target_rivers - 1, 1))) + rng.randf_range(-110.0, 110.0)
		var pos := Vector2(side * rng.randf_range(_half_w * 0.54, _half_w * 0.78), z_pos)
		var cur_h := _sample_height_fast(pos.x, pos.y)
		if cur_h < water_level + 16.0:
			continue

		var path_pts: Array[Vector2] = []
		var vel := Vector2.ZERO
		var max_steps := 110
		var step_len := 4.5

		for _s in range(max_steps):
			path_pts.append(pos)
			cur_h = _sample_height_fast(pos.x, pos.y)
			if cur_h <= water_level + 0.4:
				break

			var eps := 4.0
			var hx := _sample_height_fast(pos.x + eps, pos.y) - _sample_height_fast(pos.x - eps, pos.y)
			var hz := _sample_height_fast(pos.x, pos.y + eps) - _sample_height_fast(pos.x, pos.y - eps)
			var grad := Vector2(-hx, -hz)
			var to_center := Vector2(-side, 0.0)
			var meander := Vector2(0.0, sin(float(_s) * 0.24 + float(r_idx) * 1.9) * 0.35)

			var steer := grad.normalized() * 0.64 + to_center * 0.50 + meander
			if grad.length_squared() < 0.001:
				steer = to_center + meander
			vel = vel.lerp(steer.normalized(), 0.45).normalized()
			pos += vel * step_len
			if absf(pos.x) > _half_w * 0.94 or absf(pos.y) > _half_l * 0.94:
				break

		if path_pts.size() < 12:
			continue

		# Smooth 2D path slightly and carve a natural mossy stream channel into _heights
		var smoothed_3d := PackedVector3Array()
		for i in range(path_pts.size()):
			var p: Vector2 = path_pts[i]
			var t := float(i) / float(maxi(path_pts.size() - 1, 1))
			var channel_r := lerpf(4.8, 9.8, t) # Narrow mountain brook -> wider lake mouth
			var carve_depth := lerpf(1.4, 2.8, t)
			_carve_river_point(p, channel_r, carve_depth)

		# Build monotonically descending 3D ribbon path resting cleanly inside the carved channel
		var running_y := _sample_height_fast(path_pts[0].x, path_pts[0].y) + 0.55
		for i in range(path_pts.size()):
			var p: Vector2 = path_pts[i]
			var bed_y := _sample_height_fast(p.x, p.y) + 0.65
			running_y = minf(running_y, bed_y)
			var final_y := maxf(running_y, water_level + 0.06)
			smoothed_3d.append(Vector3(p.x, final_y, p.y))

		river_paths.append(smoothed_3d)


func _sample_height_fast(wx: float, wz: float) -> float:
	if _heights.is_empty():
		return 0.0
	var fx := clampf((wx + _half_w) / _step_x, 0.0, float(_grid_x - 1) - 0.0001)
	var fz := clampf((wz + _half_l) / _step_z, 0.0, float(_grid_z - 1) - 0.0001)
	var x0 := int(floor(fx))
	var z0 := int(floor(fz))
	var tx := fx - float(x0)
	var tz := fz - float(z0)
	var h00 := _heights[z0 * _grid_x + x0]
	var h10 := _heights[z0 * _grid_x + x0 + 1]
	var h01 := _heights[(z0 + 1) * _grid_x + x0]
	var h11 := _heights[(z0 + 1) * _grid_x + x0 + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


func _carve_river_point(center: Vector2, radius: float, depth: float) -> void:
	var min_x := maxi(int(floor((center.x - radius + _half_w) / _step_x)), 0)
	var max_x := mini(int(ceil((center.x + radius + _half_w) / _step_x)), _grid_x - 1)
	var min_z := maxi(int(floor((center.y - radius + _half_l) / _step_z)), 0)
	var max_z := mini(int(ceil((center.y + radius + _half_l) / _step_z)), _grid_z - 1)

	for gz in range(min_z, max_z + 1):
		var wz := -_half_l + float(gz) * _step_z
		for gx in range(min_x, max_x + 1):
			var wx := -_half_w + float(gx) * _step_x
			var d := Vector2(wx - center.x, wz - center.y).length()
			if d < radius:
				var falloff := 1.0 - smoothstep(0.0, radius, d)
				var carve := falloff * falloff * depth
				var idx := gz * _grid_x + gx
				_heights[idx] -= carve * 0.42


func generate_forward_leg() -> void:
	if _has_fwd or _heights.is_empty():
		return

	_fwd_length = terrain_length
	_fwd_res_z = resolution_z
	_fwd_grid_z = _fwd_res_z + 1
	_fwd_step_z = _fwd_length / float(_fwd_res_z)
	var z_north_start := -_half_l - _fwd_length

	var vert_count := _grid_x * _fwd_grid_z
	_fwd_heights.resize(vert_count)
	_fwd_normals.resize(vert_count)

	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	vertices.resize(vert_count)
	uvs.resize(vert_count)
	colors.resize(vert_count)

	# Build a fresh forward corridor (Leg 2) descending from the Arctic ridge into sunlit harbor valleys!
	for gz in range(_fwd_grid_z):
		var wz := z_north_start + float(gz) * _fwd_step_z
		var dist_from_seam := -_half_l - wz # 0.0 at seam (-_half_l), _fwd_length at far finish (-3600)
		var north_t := clampf(1.0 - dist_from_seam / maxf(_fwd_length, 1.0), 0.0, 1.0)
		var arctic_push := smoothstep(0.28, 0.92, north_t)
		var seam_blend := 1.0 - smoothstep(0.0, 180.0, dist_from_seam)
		var end_taper := 1.0 - smoothstep(_fwd_length * 0.86, _fwd_length * 1.02, dist_from_seam)

		for gx in range(_grid_x):
			var wx := -_half_w + float(gx) * _step_x
			var idx := gz * _grid_x + gx

			var warp_x := _noise_warp.get_noise_2d(wx + 711.0, wz - 331.0) * 82.0
			var warp_z := _noise_warp.get_noise_2d(wx - 219.0, wz + 517.0) * 95.0
			var qx := wx + warp_x
			var qz := wz + warp_z

			var base_n := _noise_base.get_noise_2d(qx, qz) * 0.5 + 0.5
			var ridge_n := _noise_ridge.get_noise_2d(qx * 1.18, qz * 1.18) * 0.5 + 0.5
			var glacier_ridge := _noise_ridge.get_noise_2d(qx * 2.1 - 190.0, qz * 1.85 + 310.0) * 0.5 + 0.5
			var detail_n := _noise_detail.get_noise_2d(wx, wz)
			var biome_raw := _noise_biome.get_noise_2d(qx * 0.92 + 120.0, qz * 0.92 - 80.0) * 0.5 + 0.5
			var mountain_zone := clampf(smoothstep(0.42, 0.76, biome_raw) + north_t * 0.55, 0.0, 1.0)

			var rx_norm := absf(wx) / maxf(_half_w, 1.0)
			var warp_edge := _noise_base.get_noise_2d(wx * 0.52, wz * 0.52) * 0.12
			var coast_x := 1.0 - smoothstep(0.70, 1.02, rx_norm + warp_edge)
			var coast_taper := coast_x * end_taper

			var pass_center_x := sin(wz * 0.0046 + float(noise_seed) * 1.13) * (_half_w * 0.24)
			var pass_dist := absf(wx - pass_center_x) / (_half_w * 0.44)
			var valley_carve := (1.0 - smoothstep(0.0, 1.0, pass_dist)) * lerpf(0.24, 0.12, arctic_push)

			var rolling := pow(base_n, 1.15) * lerpf(0.22, 0.36, arctic_push)
			var peaks := pow(ridge_n, lerpf(1.65, 1.15, arctic_push)) * lerpf(0.20, 0.72, mountain_zone) * ruggedness
			var arctic_spires := pow(glacier_ridge, 1.35) * arctic_push * (0.18 + 0.16 * smoothstep(0.3, 1.0, pass_dist)) * ruggedness
			var north_climb := smoothstep(0.08, 0.92, north_t) * 0.38
			var corridor_flanks := smoothstep(0.38, 0.82, rx_norm) * lerpf(0.14, 0.28, arctic_push)

			var elevation := (rolling * 0.72 + peaks * 0.76 + arctic_spires + north_climb + corridor_flanks - valley_carve) * coast_taper
			elevation += detail_n * (0.025 + 0.022 * arctic_push)
			elevation = lerpf(-0.10, elevation, coast_taper)
			var raw_h := (elevation - 0.10) * height_scale
			if raw_h < -16.0:
				raw_h = -16.0 + (raw_h + 16.0) * 0.25

			# Stitch exact height onto Leg 1's northern row (z = 0) with a smooth 180m transition!
			var seam_h := _heights[gx]
			var h := lerpf(raw_h, seam_h, seam_blend)
			if gz == _fwd_grid_z - 1:
				h = seam_h

			_fwd_heights[idx] = h
			vertices[idx] = Vector3(wx, h, wz)
			uvs[idx] = Vector2(float(gx) / float(resolution_x), float(gz) / float(_fwd_res_z))
			var moisture := clampf(_noise_detail.get_noise_2d(wx * 0.8 + 137.0, wz * 0.8 - 91.0) * 0.5 + 0.5, 0.0, 1.0)
			colors[idx] = Color(moisture, 0.0, 0.0, 1.0)

	for gz in range(_fwd_grid_z):
		var z_prev := maxi(gz - 1, 0)
		var z_next := mini(gz + 1, _fwd_grid_z - 1)
		for gx in range(_grid_x):
			if gz == _fwd_grid_z - 1:
				_fwd_normals[gz * _grid_x + gx] = _normals[gx]
				continue
			var x_prev := maxi(gx - 1, 0)
			var x_next := mini(gx + 1, _grid_x - 1)
			var h_l := _fwd_heights[gz * _grid_x + x_prev]
			var h_r := _fwd_heights[gz * _grid_x + x_next]
			var h_d := _fwd_heights[z_prev * _grid_x + gx]
			var h_u := _fwd_heights[z_next * _grid_x + gx]
			var dx := float(x_next - x_prev) * _step_x
			var dz := float(z_next - z_prev) * _fwd_step_z
			_fwd_normals[gz * _grid_x + gx] = Vector3(-(h_r - h_l) / maxf(dx, 0.001), 1.0, -(h_u - h_d) / maxf(dz, 0.001)).normalized()

	var indices := PackedInt32Array()
	indices.resize(resolution_x * _fwd_res_z * 6)
	var ii := 0
	for gz in range(_fwd_res_z):
		for gx in range(resolution_x):
			var tl := gz * _grid_x + gx
			var tr := tl + 1
			var bl := tl + _grid_x
			var br := bl + 1
			indices[ii] = tl
			indices[ii + 1] = tr
			indices[ii + 2] = bl
			indices[ii + 3] = tr
			indices[ii + 4] = br
			indices[ii + 5] = bl
			ii += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = _fwd_normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var arr_mesh := ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	_fwd_mesh_inst = MeshInstance3D.new()
	_fwd_mesh_inst.name = "ForwardLegTerrain"
	_fwd_mesh_inst.mesh = arr_mesh
	_fwd_mesh_inst.material_override = terrain_material
	add_child(_fwd_mesh_inst)
	_has_fwd = true
	print("Generated forward delivery corridor (%dm ahead of North Pole)!" % int(_fwd_length))


func _sample_grid_bilinear(heights: PackedFloat32Array, grid_z: int, z_min: float, step_z: float, wx: float, wz: float) -> float:
	var fx := clampf((wx + _half_w) / _step_x, 0.0, float(_grid_x - 1) - 0.0001)
	var fz := clampf((wz - z_min) / step_z, 0.0, float(grid_z - 1) - 0.0001)
	var x0 := int(floor(fx))
	var z0 := int(floor(fz))
	var tx := fx - float(x0)
	var tz := fz - float(z0)
	var h00 := heights[z0 * _grid_x + x0]
	var h10 := heights[z0 * _grid_x + x0 + 1]
	var h01 := heights[(z0 + 1) * _grid_x + x0]
	var h11 := heights[(z0 + 1) * _grid_x + x0 + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


func get_height_at(wx: float, wz: float) -> float:
	if _heights.is_empty():
		return 0.0
	var base_h := 0.0
	if _has_fwd and wz < -_half_l:
		base_h = _sample_grid_bilinear(_fwd_heights, _fwd_grid_z, -_half_l - _fwd_length, _fwd_step_z, wx, wz)
	else:
		base_h = _sample_grid_bilinear(_heights, _grid_z, -_half_l, _step_z, wx, wz)
	if extra_height_provider != null:
		var extra_h: float = extra_height_provider.get_height_at(wx, wz)
		if extra_h > base_h:
			return extra_h
	return base_h


func get_normal_at(wx: float, wz: float) -> Vector3:
	if _normals.is_empty():
		return Vector3.UP
	var norms := _normals
	var gz_cnt := _grid_z
	var z_min := -_half_l
	var sz := _step_z
	if _has_fwd and wz < -_half_l:
		norms = _fwd_normals
		gz_cnt = _fwd_grid_z
		z_min = -_half_l - _fwd_length
		sz = _fwd_step_z

	var fx := clampf((wx + _half_w) / _step_x, 0.0, float(_grid_x - 1) - 0.0001)
	var fz := clampf((wz - z_min) / sz, 0.0, float(gz_cnt - 1) - 0.0001)
	var x0 := int(floor(fx))
	var z0 := int(floor(fz))
	var tx := fx - float(x0)
	var tz := fz - float(z0)
	var n00 := norms[z0 * _grid_x + x0]
	var n10 := norms[z0 * _grid_x + x0 + 1]
	var n01 := norms[(z0 + 1) * _grid_x + x0]
	var n11 := norms[(z0 + 1) * _grid_x + x0 + 1]
	return n00.lerp(n10, tx).lerp(n01.lerp(n11, tx), tz).normalized()


func get_moisture_at(wx: float, wz: float) -> float:
	return clampf(_noise_detail.get_noise_2d(wx * 0.8 + 137.0, wz * 0.8 - 91.0) * 0.5 + 0.5, 0.0, 1.0)
