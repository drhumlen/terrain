class_name FloraSystem
extends Node3D

@export var flower_count: int = 1650
@export var bush_count: int = 520
@export var pebble_count: int = 920
@export var moss_count: int = 680
@export var dead_tree_count: int = 145

var _flowers_mm: MultiMeshInstance3D
var _bushes_mm: MultiMeshInstance3D
var _pebbles_mm: MultiMeshInstance3D
var _moss_mm: MultiMeshInstance3D
var _dead_trees_mm: MultiMeshInstance3D

var _flower_mesh: ArrayMesh
var _bush_mesh: ArrayMesh
var _pebble_mesh: ArrayMesh
var _moss_mesh: ArrayMesh
var _dead_tree_mesh: ArrayMesh


func _ready() -> void:
	_setup_resources()


func _setup_resources() -> void:
	if _flower_mesh == null:
		_flower_mesh = _create_flower_clump_mesh()
	if _bush_mesh == null:
		_bush_mesh = _create_bush_mesh()
	if _pebble_mesh == null:
		_pebble_mesh = _create_pebble_mesh()
	if _moss_mesh == null:
		_moss_mesh = _create_moss_patch_mesh()
	if _dead_tree_mesh == null:
		_dead_tree_mesh = _create_dead_tree_mesh()

	if _flowers_mm == null:
		_flowers_mm = MultiMeshInstance3D.new()
		_flowers_mm.name = "Wildflowers"
		var fmat := StandardMaterial3D.new()
		fmat.vertex_color_use_as_albedo = true
		fmat.roughness = 0.65
		fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_flowers_mm.material_override = fmat
		_flowers_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_flowers_mm)

	if _bushes_mm == null:
		_bushes_mm = MultiMeshInstance3D.new()
		_bushes_mm.name = "Bushes"
		var bmat := StandardMaterial3D.new()
		bmat.vertex_color_use_as_albedo = true
		bmat.roughness = 0.84
		_bushes_mm.material_override = bmat
		add_child(_bushes_mm)

	if _pebbles_mm == null:
		_pebbles_mm = MultiMeshInstance3D.new()
		_pebbles_mm.name = "SmallRocks"
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.42, 0.40, 0.37)
		pmat.roughness = 0.86
		_pebbles_mm.material_override = pmat
		_pebbles_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_pebbles_mm)

	if _moss_mm == null:
		_moss_mm = MultiMeshInstance3D.new()
		_moss_mm.name = "MossPatches"
		var mmat := StandardMaterial3D.new()
		mmat.vertex_color_use_as_albedo = true
		mmat.roughness = 0.94
		_moss_mm.material_override = mmat
		_moss_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_moss_mm)

	if _dead_trees_mm == null:
		_dead_trees_mm = MultiMeshInstance3D.new()
		_dead_trees_mm.name = "OldDeadTrees"
		var dmat := StandardMaterial3D.new()
		dmat.albedo_color = Color(0.34, 0.31, 0.28) # Weathered silver-brown dead wood
		dmat.roughness = 0.95
		_dead_trees_mm.material_override = dmat
		add_child(_dead_trees_mm)


func _create_flower_clump_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 3 charming small blossoms per clump with tiny petal star discs
	var blooms := [
		{"pos": Vector3(0.0, 0.56, 0.0), "r": 0.22},
		{"pos": Vector3(0.24, 0.42, 0.14), "r": 0.17},
		{"pos": Vector3(-0.20, 0.46, -0.15), "r": 0.19},
	]
	for b in blooms:
		var top: Vector3 = b["pos"]
		var r: float = b["r"]
		var base := Vector3(top.x * 0.35, 0.0, top.z * 0.35)

		# Thin stem prism
		for s in range(3):
			var a0 := float(s) / 3.0 * TAU
			var a1 := float(s + 1) / 3.0 * TAU
			var o0 := Vector3(cos(a0) * 0.025, 0.0, sin(a0) * 0.025)
			var o1 := Vector3(cos(a1) * 0.025, 0.0, sin(a1) * 0.025)
			st.add_vertex(base + o0); st.add_vertex(top + o0 * 0.6); st.add_vertex(base + o1)
			st.add_vertex(base + o1); st.add_vertex(top + o0 * 0.6); st.add_vertex(top + o1 * 0.6)

		# Crisp 5-petal bloom crown
		var petals := 5
		for p in range(petals):
			var a := float(p) / float(petals) * TAU
			var pa := a - 0.34
			var pb := a + 0.34
			var tip := top + Vector3(cos(a) * r, 0.05, sin(a) * r)
			var pl := top + Vector3(cos(pa) * r * 0.45, 0.0, sin(pa) * r * 0.45)
			var pr := top + Vector3(cos(pb) * r * 0.45, 0.0, sin(pb) * r * 0.45)
			st.add_vertex(top); st.add_vertex(pl); st.add_vertex(tip)
			st.add_vertex(top); st.add_vertex(tip); st.add_vertex(pr)

	st.generate_normals()
	return st.commit()


func _create_bush_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 4 overlapping organic leafy lobes forming a lush rounded shrub
	var lobes := [
		{"offset": Vector3(0.0, 0.55, 0.0), "r": 0.78, "sy": 0.76},
		{"offset": Vector3(0.55, 0.40, 0.28), "r": 0.58, "sy": 0.72},
		{"offset": Vector3(-0.52, 0.42, 0.18), "r": 0.62, "sy": 0.70},
		{"offset": Vector3(0.08, 0.38, -0.52), "r": 0.56, "sy": 0.68},
	]
	for lb in lobes:
		var sphere := SphereMesh.new()
		sphere.radius = float(lb["r"])
		sphere.height = float(lb["r"]) * 2.0 * float(lb["sy"])
		sphere.radial_segments = 7
		sphere.rings = 4
		var temp_st := SurfaceTool.new()
		temp_st.create_from(sphere, 0)
		var arr := temp_st.commit_to_arrays()
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idxs: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var off: Vector3 = lb["offset"]
		for k in range(0, idxs.size(), 3):
			st.add_vertex(verts[idxs[k]] + off)
			st.add_vertex(verts[idxs[k + 1]] + off)
			st.add_vertex(verts[idxs[k + 2]] + off)

	st.generate_normals()
	return st.commit()


func _create_pebble_mesh() -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 0.42
	sphere.height = 0.52
	sphere.radial_segments = 6
	sphere.rings = 3
	var st := SurfaceTool.new()
	st.create_from(sphere, 0)
	var arr := st.commit_to_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in range(verts.size()):
		var v := verts[i]
		var warp := 1.0 + sin(v.x * 5.2 + v.z * 3.8) * 0.18
		verts[i] = Vector3(v.x * warp * 1.18, v.y * 0.72, v.z * warp * 0.94)
	arr[Mesh.ARRAY_VERTEX] = verts
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var st2 := SurfaceTool.new()
	st2.create_from(m, 0)
	st2.generate_normals()
	return st2.commit()


func _create_moss_patch_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Low pillowy moss mound cushions hugging the ground
	var cushions := [
		{"offset": Vector3(0.0, 0.04, 0.0), "r": 0.85, "h": 0.24},
		{"offset": Vector3(0.62, 0.03, 0.34), "r": 0.58, "h": 0.18},
		{"offset": Vector3(-0.56, 0.03, -0.26), "r": 0.64, "h": 0.20},
	]
	for c in cushions:
		var sphere := SphereMesh.new()
		sphere.radius = float(c["r"])
		sphere.height = float(c["h"]) * 2.0
		sphere.radial_segments = 8
		sphere.rings = 3
		var tmp := SurfaceTool.new()
		tmp.create_from(sphere, 0)
		var arr := tmp.commit_to_arrays()
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idxs: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var off: Vector3 = c["offset"]
		for k in range(0, idxs.size(), 3):
			var v0 := verts[idxs[k]] + off
			var v1 := verts[idxs[k + 1]] + off
			var v2 := verts[idxs[k + 2]] + off
			if v0.y >= -0.05 and v1.y >= -0.05 and v2.y >= -0.05:
				st.add_vertex(v0); st.add_vertex(v1); st.add_vertex(v2)

	st.generate_normals()
	return st.commit()


func _create_dead_tree_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Gnarled weathered trunk + crooked bare limbs for moody silhouettes
	_add_branch(st, Vector3(0.0, 0.0, 0.0), Vector3(0.08, 1.0, -0.05).normalized(), 3.2, 0.34, 0.22, 6)
	var mid := Vector3(0.25, 3.05, -0.15)
	_add_branch(st, mid, Vector3(-0.14, 0.96, 0.12).normalized(), 2.8, 0.22, 0.11, 5)
	var crown := mid + Vector3(-0.14, 0.96, 0.12).normalized() * 2.6

	# Stark reaching bare branches
	_add_branch(st, mid + Vector3(0.0, -0.4, 0.0), Vector3(0.76, 0.58, 0.28).normalized(), 2.2, 0.12, 0.035, 5)
	_add_branch(st, mid + Vector3(0.0, 0.2, 0.0), Vector3(-0.78, 0.52, -0.34).normalized(), 2.4, 0.11, 0.032, 5)
	_add_branch(st, mid + Vector3(0.0, 1.1, 0.0), Vector3(0.32, 0.62, -0.71).normalized(), 1.9, 0.095, 0.028, 5)
	_add_branch(st, crown, Vector3(0.42, 0.78, 0.46).normalized(), 1.6, 0.085, 0.022, 4)
	_add_branch(st, crown, Vector3(-0.48, 0.72, 0.32).normalized(), 1.5, 0.075, 0.020, 4)
	# Sub-twigs
	_add_branch(st, mid + Vector3(1.15, 0.45, 0.42), Vector3(0.55, 0.78, -0.25).normalized(), 1.1, 0.055, 0.018, 4)
	_add_branch(st, mid + Vector3(-1.25, 0.95, -0.52), Vector3(-0.45, 0.85, 0.25).normalized(), 1.15, 0.05, 0.016, 4)

	st.generate_normals()
	return st.commit()


func _add_branch(st: SurfaceTool, origin: Vector3, dir: Vector3, length: float, r0: float, r1: float, sides: int) -> void:
	var up := dir.normalized()
	var ref := Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.85 else Vector3.FORWARD
	var tangent := up.cross(ref).normalized()
	var bitangent := up.cross(tangent).normalized()
	var top := origin + up * length

	for s in range(sides):
		var a0 := float(s) / float(sides) * TAU
		var a1 := float(s + 1) / float(sides) * TAU
		var d0 := tangent * cos(a0) + bitangent * sin(a0)
		var d1 := tangent * cos(a1) + bitangent * sin(a1)
		var p0 := origin + d0 * r0
		var p1 := origin + d1 * r0
		var p2 := top + d0 * r1
		var p3 := top + d1 * r1
		st.add_vertex(p0); st.add_vertex(p2); st.add_vertex(p1)
		st.add_vertex(p1); st.add_vertex(p2); st.add_vertex(p3)


func populate(terrain: TerrainGenerator) -> void:
	_setup_resources()

	var rng := RandomNumberGenerator.new()
	rng.seed = terrain.noise_seed * 9137 + 409

	var half_size := terrain.terrain_size * 0.45
	var water_y := terrain.water_level

	# 1. Wildflowers in lush meadow clearings
	var flower_palette: Array[Color] = [
		Color(0.98, 0.82, 0.24), # Buttercup gold
		Color(0.72, 0.48, 0.94), # Alpine lavender
		Color(0.36, 0.62, 0.98), # Cornflower blue
		Color(0.96, 0.42, 0.38), # Poppy coral
		Color(0.96, 0.94, 0.86), # Daisy cream
	]
	_populate_colored(_flowers_mm, _flower_mesh, terrain, rng, half_size, water_y + 1.2, water_y + terrain.height_scale * 0.36, 0.84, flower_count, 0.72, 1.38, flower_palette, -0.04)

	# 2. Leafy bushes & shrubs around foothills and forest edges
	var bush_palette: Array[Color] = [
		Color(0.16, 0.33, 0.14),
		Color(0.22, 0.38, 0.16),
		Color(0.26, 0.34, 0.15),
		Color(0.14, 0.28, 0.13),
	]
	_populate_colored(_bushes_mm, _bush_mesh, terrain, rng, half_size, water_y + 1.4, water_y + terrain.height_scale * 0.40, 0.78, bush_count, 0.75, 1.65, bush_palette, -0.14)

	# 3. Velvety moss patches near damp shores & shaded slopes
	var moss_palette: Array[Color] = [
		Color(0.22, 0.46, 0.18),
		Color(0.28, 0.52, 0.19),
		Color(0.18, 0.40, 0.16),
		Color(0.34, 0.48, 0.18),
	]
	_populate_colored(_moss_mm, _moss_mesh, terrain, rng, half_size, water_y + 0.15, water_y + terrain.height_scale * 0.34, 0.72, moss_count, 0.85, 2.25, moss_palette, -0.02)

	# 4. Small scree rocks & river pebbles
	var pebble_xforms: Array[Transform3D] = []
	var attempts := 0
	while pebble_xforms.size() < pebble_count and attempts < pebble_count * 12:
		attempts += 1
		var wx := rng.randf_range(-half_size, half_size)
		var wz := rng.randf_range(-half_size, half_size)
		var wy := terrain.get_height_at(wx, wz)
		if wy < water_y - 1.8 or wy > water_y + terrain.height_scale * 0.62:
			continue
		var s := rng.randf_range(0.55, 1.85)
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, TAU), rng.randf_range(-0.3, 0.3))).scaled(Vector3(s, s * rng.randf_range(0.65, 1.15), s))
		pebble_xforms.append(Transform3D(b, Vector3(wx, wy - 0.08 * s, wz)))

	var pmm := MultiMesh.new()
	pmm.transform_format = MultiMesh.TRANSFORM_3D
	pmm.mesh = _pebble_mesh
	pmm.instance_count = pebble_xforms.size()
	for i in range(pebble_xforms.size()):
		pmm.set_instance_transform(i, pebble_xforms[i])
	_pebbles_mm.multimesh = pmm

	# 5. Old dried-out weathered dead trees on windswept bluffs & rocky slopes
	var dead_xforms: Array[Transform3D] = []
	attempts = 0
	while dead_xforms.size() < dead_tree_count and attempts < dead_tree_count * 26:
		attempts += 1
		var wx := rng.randf_range(-half_size, half_size)
		var wz := rng.randf_range(-half_size, half_size)
		var wy := terrain.get_height_at(wx, wz)
		if wy < water_y + 2.4 or wy > water_y + terrain.height_scale * 0.54:
			continue
		var n := terrain.get_normal_at(wx, wz)
		if n.y < 0.72:
			continue
		var s := rng.randf_range(0.85, 1.85)
		var yaw := rng.randf_range(0.0, TAU)
		var lean := Vector3(rng.randf_range(-0.08, 0.08), yaw, rng.randf_range(-0.08, 0.08))
		var b := Basis.from_euler(lean).scaled(Vector3(s, s * rng.randf_range(0.92, 1.28), s))
		dead_xforms.append(Transform3D(b, Vector3(wx, wy - 0.22 * s, wz)))

	var dmm := MultiMesh.new()
	dmm.transform_format = MultiMesh.TRANSFORM_3D
	dmm.mesh = _dead_tree_mesh
	dmm.instance_count = dead_xforms.size()
	for i in range(dead_xforms.size()):
		dmm.set_instance_transform(i, dead_xforms[i])
	_dead_trees_mm.multimesh = dmm


func _populate_colored(
	node: MultiMeshInstance3D,
	mesh_res: Mesh,
	terrain: TerrainGenerator,
	rng: RandomNumberGenerator,
	half_size: float,
	min_y: float,
	max_y: float,
	min_ny: float,
	target: int,
	min_scale: float,
	max_scale: float,
	palette: Array[Color],
	y_offset: float
) -> void:
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var attempts := 0
	var max_attempts := target * 14

	while xforms.size() < target and attempts < max_attempts:
		attempts += 1
		var wx := rng.randf_range(-half_size, half_size)
		var wz := rng.randf_range(-half_size, half_size)
		var wy := terrain.get_height_at(wx, wz)
		if wy < min_y or wy > max_y:
			continue
		var n := terrain.get_normal_at(wx, wz)
		if n.y < min_ny:
			continue

		var s := rng.randf_range(min_scale, max_scale)
		var yaw := rng.randf_range(0.0, TAU)
		var up_dir := Vector3.UP.lerp(n, 0.55).normalized()
		var align_q := Quaternion(Vector3.UP, up_dir)
		var b := (Basis(align_q) * Basis(Vector3.UP, yaw)).scaled(Vector3(s, s * rng.randf_range(0.85, 1.25), s))
		xforms.append(Transform3D(b, Vector3(wx, wy + y_offset, wz)))
		colors.append(palette[rng.randi() % palette.size()])

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh_res
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	node.multimesh = mm
