class_name TerrainGenerator
extends MeshInstance3D

signal terrain_generated

@export var terrain_size: float = 1150.0
@export var resolution: int = 260
@export var height_scale: float = 96.0
@export var water_level: float = 4.0
@export var noise_seed: int = 42

var _heights: PackedFloat32Array = PackedFloat32Array()
var _normals: PackedVector3Array = PackedVector3Array()
var _grid_count: int = 0
var _step: float = 1.0
var _half_size: float = 90.0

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


func generate(p_seed: int = -999999, p_height_scale: float = -1.0, p_water_level: float = -999999.0) -> void:
	if p_seed != -999999:
		noise_seed = p_seed
	if p_height_scale > 0.0:
		height_scale = p_height_scale
	if p_water_level > -99999.0:
		water_level = p_water_level

	_setup_material()
	_configure_noise()

	_grid_count = resolution + 1
	_step = terrain_size / float(resolution)
	_half_size = terrain_size * 0.5
	_generate_ponds()
	_generate_lake_islands()

	var vert_count := _grid_count * _grid_count
	_heights.resize(vert_count)
	_normals.resize(vert_count)

	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	vertices.resize(vert_count)
	uvs.resize(vert_count)
	colors.resize(vert_count)

	for z in range(_grid_count):
		var wz := -_half_size + float(z) * _step
		for x in range(_grid_count):
			var wx := -_half_size + float(x) * _step
			var idx := z * _grid_count + x
			var h := _sample_procedural_height(wx, wz)
			_heights[idx] = h
			vertices[idx] = Vector3(wx, h, wz)
			uvs[idx] = Vector2(float(x) / float(resolution), float(z) / float(resolution))

			# Store moisture noise in vertex color R for meadow/moss variation
			var moisture := clampf(_noise_detail.get_noise_2d(wx * 0.8 + 137.0, wz * 0.8 - 91.0) * 0.5 + 0.5, 0.0, 1.0)
			colors[idx] = Color(moisture, 0.0, 0.0, 1.0)

	# Trace & carve 5 flowing alpine rivers running down the surrounding hills into the lake
	_generate_and_carve_rivers()
	for idx in range(vert_count):
		vertices[idx].y = _heights[idx]

	# Compute smooth normals using central differences
	for z in range(_grid_count):
		var z_prev := maxi(z - 1, 0)
		var z_next := mini(z + 1, _grid_count - 1)
		for x in range(_grid_count):
			var x_prev := maxi(x - 1, 0)
			var x_next := mini(x + 1, _grid_count - 1)

			var h_l := _heights[z * _grid_count + x_prev]
			var h_r := _heights[z * _grid_count + x_next]
			var h_d := _heights[z_prev * _grid_count + x]
			var h_u := _heights[z_next * _grid_count + x]

			var dx := float(x_next - x_prev) * _step
			var dz := float(z_next - z_prev) * _step
			var n := Vector3(-(h_r - h_l) / maxf(dx, 0.001), 1.0, -(h_u - h_d) / maxf(dz, 0.001)).normalized()
			_normals[z * _grid_count + x] = n

	# Build triangle indices
	var indices := PackedInt32Array()
	indices.resize(resolution * resolution * 6)
	var i := 0
	for z in range(resolution):
		for x in range(resolution):
			var tl := z * _grid_count + x
			var tr := tl + 1
			var bl := tl + _grid_count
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

	terrain_material.set_shader_parameter("water_level", water_level)
	terrain_material.set_shader_parameter("height_scale", height_scale)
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

	# Scatter 22 charming organic smaller ponds across the interleaved meadows & valleys
	var count := 22
	for i in range(count):
		var angle := (float(i) / float(count)) * TAU + rng.randf_range(-0.18, 0.18)
		var dist := rng.randf_range(_half_size * 0.28, _half_size * 0.72)
		var cx := cos(angle) * dist
		var cz := sin(angle) * dist
		var rx := rng.randf_range(20.0, 44.0)
		var rz := rx * rng.randf_range(0.68, 1.38)
		var rot := rng.randf_range(0.0, TAU)
		_ponds.append({
			"center": Vector2(cx, cz),
			"rx": rx,
			"rz": rz,
			"cos_r": cos(rot),
			"sin_r": sin(rot),
			"depth": rng.randf_range(4.2, 8.5),
		})


func _generate_lake_islands() -> void:
	_lake_islands.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = noise_seed * 3319 + 881

	# 1 centerpiece wooded island + 3 charming surrounding islets in the middle of the central lake
	_lake_islands.append({
		"center": Vector2(rng.randf_range(-14.0, 14.0), rng.randf_range(-14.0, 14.0)),
		"rx": rng.randf_range(28.0, 40.0),
		"rz": rng.randf_range(22.0, 34.0),
		"cos_r": cos(rng.randf_range(0.0, TAU)),
		"sin_r": sin(rng.randf_range(0.0, TAU)),
		"height": rng.randf_range(16.0, 26.0),
	})

	for i in range(3):
		var a := (float(i) / 3.0) * TAU + rng.randf_range(-0.35, 0.35)
		var dist := rng.randf_range(52.0, 82.0)
		var rx := rng.randf_range(14.0, 24.0)
		var rot := rng.randf_range(0.0, TAU)
		_lake_islands.append({
			"center": Vector2(cos(a) * dist, sin(a) * dist),
			"rx": rx,
			"rz": rx * rng.randf_range(0.72, 1.32),
			"cos_r": cos(rot),
			"sin_r": sin(rot),
			"height": rng.randf_range(9.5, 18.0),
		})


func _sample_procedural_height(wx: float, wz: float) -> float:
	# Domain warp for sweeping organic valleys, passes, and ridgelines across the 1150m world
	var warp_x := _noise_warp.get_noise_2d(wx, wz) * 95.0
	var warp_z := _noise_warp.get_noise_2d(wx + 540.0, wz - 420.0) * 95.0
	var qx := wx + warp_x
	var qz := wz + warp_z

	var base_n := _noise_base.get_noise_2d(qx, qz) * 0.5 + 0.5
	var ridge_n := _noise_ridge.get_noise_2d(qx * 1.18, qz * 1.18) * 0.5 + 0.5
	var detail_n := _noise_detail.get_noise_2d(wx, wz)

	# Interleaved biome field: mixes alpine mountain massifs, rolling meadows & forested valleys EVERYWHERE!
	var biome_raw := _noise_biome.get_noise_2d(qx * 0.92 + 120.0, qz * 0.92 - 80.0) * 0.5 + 0.5
	var mountain_zone := smoothstep(0.38, 0.72, biome_raw)
	var meadow_zone := 1.0 - smoothstep(0.28, 0.58, biome_raw)

	var r := Vector2(wx, wz).length() / _half_size
	var warped_r := r + _noise_base.get_noise_2d(wx * 0.52, wz * 0.52) * 0.16

	# Central scenic lake basin + natural organic ocean coastline near the very edge (no wall ring!)
	var lake_mask := smoothstep(0.06, 0.23, warped_r)
	var coast_taper := 1.0 - smoothstep(0.76, 1.06, warped_r)

	# Secondary valley lakes woven between interior mountain ranges
	var sub_lakes := _noise_base.get_noise_2d(wx * 0.44 - 340.0, wz * 0.44 + 220.0)
	var sub_basin := smoothstep(-0.20, -0.50, sub_lakes) * smoothstep(0.22, 0.40, r) * (0.14 + 0.12 * meadow_zone)

	# Rolling meadows + dramatic peaks interleaved throughout interior AND outer regions
	var rolling := pow(base_n, 1.12) * lerpf(0.30, 0.44, 1.0 - meadow_zone)
	var peaks := pow(ridge_n, 1.52) * lerpf(0.14, 0.98, mountain_zone)
	var highland_lift := mountain_zone * 0.22
	var elevation := (rolling * 0.78 + peaks * 0.86 + highland_lift) * lake_mask * coast_taper - sub_basin
	elevation += detail_n * 0.028

	# Keep outer edge gently sloping into the sea so islands frame a natural coastline
	elevation = lerpf(-0.10, elevation, coast_taper)

	# Carve a sweeping cove extending from the central lake
	var cove_dist := Vector2(wx - 82.0, wz + 60.0).length() / 120.0
	var cove_carve := (1.0 - smoothstep(0.15, 1.0, cove_dist)) * 0.18
	elevation -= cove_carve

	var raw_h := (elevation - 0.12) * height_scale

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

	var target_rivers := 5
	for r_idx in range(target_rivers):
		# Pick a high scenic spring on the hills around the central lake
		var start_angle := (float(r_idx) / float(target_rivers)) * TAU + rng.randf_range(-0.28, 0.28)
		var start_dist := rng.randf_range(_half_size * 0.56, _half_size * 0.78)
		var pos := Vector2(cos(start_angle) * start_dist, sin(start_angle) * start_dist)
		var cur_h := _sample_height_fast(pos.x, pos.y)
		if cur_h < water_level + 18.0:
			continue

		var path_pts: Array[Vector2] = []
		var vel := Vector2.ZERO
		var max_steps := 125
		var step_len := 4.5

		for _s in range(max_steps):
			path_pts.append(pos)
			cur_h = _sample_height_fast(pos.x, pos.y)
			if cur_h <= water_level + 0.4:
				break

			# Compute downhill gradient + gentle pull toward central lake basin so streams reach water cleanly
			var eps := 4.0
			var hx := _sample_height_fast(pos.x + eps, pos.y) - _sample_height_fast(pos.x - eps, pos.y)
			var hz := _sample_height_fast(pos.x, pos.y + eps) - _sample_height_fast(pos.x, pos.y - eps)
			var grad := Vector2(-hx, -hz)
			var to_center := -pos.normalized()
			var meander := Vector2(-to_center.y, to_center.x) * sin(float(_s) * 0.24 + float(r_idx) * 1.9) * 0.35

			var steer := grad.normalized() * 0.62 + to_center * 0.55 + meander
			if grad.length_squared() < 0.001:
				steer = to_center + meander
			vel = vel.lerp(steer.normalized(), 0.45).normalized()
			pos += vel * step_len
			if absf(pos.x) > _half_size * 0.94 or absf(pos.y) > _half_size * 0.94:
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
	var fx := clampf((wx + _half_size) / _step, 0.0, float(_grid_count - 1) - 0.0001)
	var fz := clampf((wz + _half_size) / _step, 0.0, float(_grid_count - 1) - 0.0001)
	var x0 := int(floor(fx))
	var z0 := int(floor(fz))
	var tx := fx - float(x0)
	var tz := fz - float(z0)
	var h00 := _heights[z0 * _grid_count + x0]
	var h10 := _heights[z0 * _grid_count + x0 + 1]
	var h01 := _heights[(z0 + 1) * _grid_count + x0]
	var h11 := _heights[(z0 + 1) * _grid_count + x0 + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


func _carve_river_point(center: Vector2, radius: float, depth: float) -> void:
	var min_x := maxi(int(floor((center.x - radius + _half_size) / _step)), 0)
	var max_x := mini(int(ceil((center.x + radius + _half_size) / _step)), _grid_count - 1)
	var min_z := maxi(int(floor((center.y - radius + _half_size) / _step)), 0)
	var max_z := mini(int(ceil((center.y + radius + _half_size) / _step)), _grid_count - 1)

	for gz in range(min_z, max_z + 1):
		var wz := -_half_size + float(gz) * _step
		for gx in range(min_x, max_x + 1):
			var wx := -_half_size + float(gx) * _step
			var d := Vector2(wx - center.x, wz - center.y).length()
			if d < radius:
				var falloff := 1.0 - smoothstep(0.0, radius, d)
				var carve := falloff * falloff * depth
				var idx := gz * _grid_count + gx
				_heights[idx] -= carve * 0.42


func get_height_at(wx: float, wz: float) -> float:
	if _heights.is_empty():
		return 0.0
	var fx := (wx + _half_size) / _step
	var fz := (wz + _half_size) / _step
	fx = clampf(fx, 0.0, float(_grid_count - 1) - 0.0001)
	fz = clampf(fz, 0.0, float(_grid_count - 1) - 0.0001)

	var x0 := int(floor(fx))
	var z0 := int(floor(fz))
	var tx := fx - float(x0)
	var tz := fz - float(z0)

	var h00 := _heights[z0 * _grid_count + x0]
	var h10 := _heights[z0 * _grid_count + x0 + 1]
	var h01 := _heights[(z0 + 1) * _grid_count + x0]
	var h11 := _heights[(z0 + 1) * _grid_count + x0 + 1]

	var hx0 := lerpf(h00, h10, tx)
	var hx1 := lerpf(h01, h11, tx)
	var base_h := lerpf(hx0, hx1, tz)
	if extra_height_provider != null:
		var extra_h: float = extra_height_provider.get_height_at(wx, wz)
		if extra_h > base_h:
			return extra_h
	return base_h


func get_normal_at(wx: float, wz: float) -> Vector3:
	if _normals.is_empty():
		return Vector3.UP
	var fx := (wx + _half_size) / _step
	var fz := (wz + _half_size) / _step
	fx = clampf(fx, 0.0, float(_grid_count - 1) - 0.0001)
	fz = clampf(fz, 0.0, float(_grid_count - 1) - 0.0001)

	var x0 := int(floor(fx))
	var z0 := int(floor(fz))
	var tx := fx - float(x0)
	var tz := fz - float(z0)

	var n00 := _normals[z0 * _grid_count + x0]
	var n10 := _normals[z0 * _grid_count + x0 + 1]
	var n01 := _normals[(z0 + 1) * _grid_count + x0]
	var n11 := _normals[(z0 + 1) * _grid_count + x0 + 1]

	var nx0 := n00.lerp(n10, tx)
	var nx1 := n01.lerp(n11, tx)
	return nx0.lerp(nx1, tz).normalized()


func get_moisture_at(wx: float, wz: float) -> float:
	return clampf(_noise_detail.get_noise_2d(wx * 0.8 + 137.0, wz * 0.8 - 91.0) * 0.5 + 0.5, 0.0, 1.0)
