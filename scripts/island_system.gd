class_name IslandSystem
extends Node3D

@export var ocean_island_count: int = 14

var _pine_mesh: ArrayMesh
var _pine_mat: StandardMaterial3D


func _ready() -> void:
	_setup_resources()


func _setup_resources() -> void:
	if _pine_mat == null:
		_pine_mat = StandardMaterial3D.new()
		_pine_mat.albedo_color = Color(0.11, 0.23, 0.13)
		_pine_mat.roughness = 0.88
	if _pine_mesh == null:
		_pine_mesh = _create_simple_pine_mesh()


func _create_simple_pine_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tiers := [
		{"y": 0.8, "h": 4.2, "r": 2.0},
		{"y": 2.8, "h": 3.8, "r": 1.5},
		{"y": 4.6, "h": 3.2, "r": 1.0},
	]
	for t in tiers:
		var by: float = t["y"]
		var ty: float = by + float(t["h"])
		var r: float = t["r"]
		var tip := Vector3(0.0, ty, 0.0)
		for s in range(6):
			var a0 := float(s) / 6.0 * TAU
			var a1 := float(s + 1) / 6.0 * TAU
			st.add_vertex(Vector3(cos(a0) * r, by, sin(a0) * r))
			st.add_vertex(tip)
			st.add_vertex(Vector3(cos(a1) * r, by, sin(a1) * r))
	st.generate_normals()
	return st.commit()


func _clear() -> void:
	for child in get_children():
		child.queue_free()


func populate(terrain: TerrainGenerator) -> void:
	_setup_resources()
	_clear()

	var rng := RandomNumberGenerator.new()
	rng.seed = terrain.noise_seed * 8231 + 317

	var noise := FastNoiseLite.new()
	noise.seed = terrain.noise_seed + 613
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	noise.frequency = 0.025

	var half_w := terrain.get_half_width()
	var half_l := terrain.get_half_length()
	var water_y := terrain.water_level
	var tree_xforms: Array[Transform3D] = []

	# Scatter dramatic coastal islands & glacial sea stacks around all four ocean shores
	for i in range(ocean_island_count):
		var a := (float(i) / float(maxi(ocean_island_count, 1))) * TAU + rng.randf_range(-0.18, 0.18)
		var ring_r := maxf(half_w, half_l) + rng.randf_range(75.0, 280.0)
		var cx := cos(a) * ring_r
		var cz := sin(a) * ring_r

		var radius := rng.randf_range(34.0, 92.0)
		var peak_h := rng.randf_range(16.0, 68.0)

		var isl_mesh := _build_ocean_island_mesh(radius, peak_h, water_y, cx, cz, noise, rng)
		var mi := MeshInstance3D.new()
		mi.name = "OceanIsland_%d" % i
		mi.mesh = isl_mesh
		mi.position = Vector3(cx, 0.0, cz)
		mi.material_override = terrain.terrain_material
		add_child(mi)

		# Scatter a handful of distant pine silhouettes on the lower grassy slopes
		var num_trees := rng.randi_range(8, 22)
		for t in range(num_trees):
			var ta := rng.randf_range(0.0, TAU)
			var tr := rng.randf_range(radius * 0.15, radius * 0.62)
			var lx := cos(ta) * tr
			var lz := sin(ta) * tr
			var ly := _sample_island_h(lx, lz, cx, cz, radius, peak_h, water_y, noise)
			if ly < water_y + 2.2 or ly > water_y + peak_h * 0.62:
				continue
			var s := rng.randf_range(0.9, 1.9)
			var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.9, 1.3), s))
			tree_xforms.append(Transform3D(b, Vector3(cx + lx, ly - 0.3, cz + lz)))

	if not tree_xforms.is_empty():
		var tmm := MultiMeshInstance3D.new()
		tmm.name = "OceanIslandPines"
		tmm.material_override = _pine_mat
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _pine_mesh
		mm.instance_count = tree_xforms.size()
		for i in range(tree_xforms.size()):
			mm.set_instance_transform(i, tree_xforms[i])
		tmm.multimesh = mm
		add_child(tmm)


func _sample_island_h(lx: float, lz: float, cx: float, cz: float, radius: float, peak_h: float, water_y: float, noise: FastNoiseLite) -> float:
	var n := noise.get_noise_2d(cx + lx, cz + lz)
	var warp := n * 0.28
	var d := Vector2(lx, lz).length() / radius + warp
	var t_rise := 1.0 - smoothstep(0.0, 1.0, d)
	var shape := pow(maxf(t_rise, 0.0), 1.45)
	var ridge := (absf(noise.get_noise_2d((cx + lx) * 1.9, (cz + lz) * 1.9)) * 0.35 + 0.65)
	return water_y - 10.0 + shape * (peak_h + 10.0) * ridge


func _build_ocean_island_mesh(radius: float, peak_h: float, water_y: float, cx: float, cz: float, noise: FastNoiseLite, rng: RandomNumberGenerator) -> ArrayMesh:
	var res := 24
	var span := radius * 2.4
	var step := span / float(res)
	var half := span * 0.5
	var grid := res + 1

	var squash_x := rng.randf_range(0.75, 1.25)
	var squash_z := rng.randf_range(0.75, 1.25)
	var yaw := rng.randf_range(0.0, TAU)
	var cos_y := cos(yaw)
	var sin_y := sin(yaw)

	var heights := PackedFloat32Array()
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	heights.resize(grid * grid)
	verts.resize(grid * grid)
	colors.resize(grid * grid)

	for z in range(grid):
		var gz := -half + float(z) * step
		for x in range(grid):
			var gx := -half + float(x) * step
			var idx := z * grid + x
			var lx := (gx * cos_y - gz * sin_y) * squash_x
			var lz := (gx * sin_y + gz * cos_y) * squash_z
			var h := _sample_island_h(lx, lz, cx, cz, radius, peak_h, water_y, noise)
			heights[idx] = h
			verts[idx] = Vector3(gx, h, gz)
			var m := clampf(noise.get_noise_2d((cx + gx) * 0.8, (cz + gz) * 0.8) * 0.5 + 0.5, 0.0, 1.0)
			colors[idx] = Color(m, 0.0, 0.0, 1.0)

	var norms := PackedVector3Array()
	norms.resize(grid * grid)
	for z in range(grid):
		var zp := maxi(z - 1, 0)
		var zn := mini(z + 1, grid - 1)
		for x in range(grid):
			var xp := maxi(x - 1, 0)
			var xn := mini(x + 1, grid - 1)
			var hl := heights[z * grid + xp]
			var hr := heights[z * grid + xn]
			var hd := heights[zp * grid + x]
			var hu := heights[zn * grid + x]
			var dx := float(xn - xp) * step
			var dz := float(zn - zp) * step
			norms[z * grid + x] = Vector3(-(hr - hl) / maxf(dx, 0.001), 1.0, -(hu - hd) / maxf(dz, 0.001)).normalized()

	var indices := PackedInt32Array()
	indices.resize(res * res * 6)
	var i := 0
	for z in range(res):
		for x in range(res):
			var tl := z * grid + x
			var tr := tl + 1
			var bl := tl + grid
			var br := bl + 1
			indices[i] = tl; indices[i + 1] = tr; indices[i + 2] = bl
			indices[i + 3] = tr; indices[i + 4] = br; indices[i + 5] = bl
			i += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
