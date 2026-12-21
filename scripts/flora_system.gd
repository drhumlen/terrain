class_name FloraSystem
extends Node3D

@export var flower_count: int = 1650
@export var bush_count: int = 780
@export var pebble_count: int = 1600
@export var moss_count: int = 1150
@export var dead_tree_count: int = 120

var _flowers_root: Node3D
var _bushes_root: Node3D
var _flower_mat: StandardMaterial3D
var _bush_mat: StandardMaterial3D
var _pebbles_mm: MultiMeshInstance3D
var _moss_mm: MultiMeshInstance3D
var _dead_trees_root: Node3D

var _flower_chunks: Dictionary = {}
var _bush_chunks: Dictionary = {}
var _pebble_items: Array[Dictionary] = []
var _moss_items: Array[Dictionary] = []
var _chunk_world_span: float = 100.0
var _chunk_grid: int = 8

var _pebble_mesh: ArrayMesh
var _moss_mesh: ArrayMesh
var _dead_wood_mat: StandardMaterial3D
var _sakura_leaf_mat: StandardMaterial3D


func _ready() -> void:
	_setup_resources()


func _setup_resources() -> void:
	if _pebble_mesh == null:
		_pebble_mesh = _create_pebble_mesh()
	if _moss_mesh == null:
		_moss_mesh = _create_moss_patch_mesh()
	if _dead_wood_mat == null:
		var bark_tex := TextureGenerator.get_bark_textures()
		_dead_wood_mat = StandardMaterial3D.new()
		_dead_wood_mat.albedo_color = Color(0.40, 0.36, 0.32) # Weathered silver-brown dead wood
		_dead_wood_mat.albedo_texture = bark_tex["albedo"]
		_dead_wood_mat.normal_enabled = true
		_dead_wood_mat.normal_texture = bark_tex["normal"]
		_dead_wood_mat.normal_scale = 1.4
		_dead_wood_mat.uv1_triplanar = true
		_dead_wood_mat.uv1_scale = Vector3(0.55, 0.55, 0.55)
		_dead_wood_mat.roughness = 0.95
	if _sakura_leaf_mat == null:
		var fol_tex := TextureGenerator.get_foliage_textures()
		_sakura_leaf_mat = StandardMaterial3D.new()
		_sakura_leaf_mat.vertex_color_use_as_albedo = true
		_sakura_leaf_mat.albedo_texture = fol_tex["albedo"]
		_sakura_leaf_mat.normal_enabled = true
		_sakura_leaf_mat.normal_texture = fol_tex["normal"]
		_sakura_leaf_mat.normal_scale = 0.55
		_sakura_leaf_mat.uv1_triplanar = true
		_sakura_leaf_mat.roughness = 0.62
		_sakura_leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	if _flowers_root == null:
		_flowers_root = Node3D.new()
		_flowers_root.name = "UniqueWildflowers"
		_flower_mat = StandardMaterial3D.new()
		_flower_mat.vertex_color_use_as_albedo = true
		_flower_mat.roughness = 0.62
		_flower_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		add_child(_flowers_root)

	if _bushes_root == null:
		var fol_tex := TextureGenerator.get_foliage_textures()
		_bushes_root = Node3D.new()
		_bushes_root.name = "UniqueBushes"
		_bush_mat = StandardMaterial3D.new()
		_bush_mat.vertex_color_use_as_albedo = true
		_bush_mat.albedo_texture = fol_tex["albedo"]
		_bush_mat.normal_enabled = true
		_bush_mat.normal_texture = fol_tex["normal"]
		_bush_mat.normal_scale = 0.95
		_bush_mat.uv1_triplanar = true
		_bush_mat.uv1_scale = Vector3(0.9, 0.9, 0.9)
		_bush_mat.roughness = 0.84
		add_child(_bushes_root)

	if _pebbles_mm == null:
		var rock_tex := TextureGenerator.get_rock_textures()
		_pebbles_mm = MultiMeshInstance3D.new()
		_pebbles_mm.name = "SmallRocks"
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.50, 0.48, 0.45)
		pmat.albedo_texture = rock_tex["albedo"]
		pmat.normal_enabled = true
		pmat.normal_texture = rock_tex["normal"]
		pmat.normal_scale = 1.25
		pmat.uv1_triplanar = true
		pmat.roughness = 0.86
		_pebbles_mm.material_override = pmat
		_pebbles_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_pebbles_mm)

	if _moss_mm == null:
		var fol_tex := TextureGenerator.get_foliage_textures()
		_moss_mm = MultiMeshInstance3D.new()
		_moss_mm.name = "MossPatches"
		var mmat := StandardMaterial3D.new()
		mmat.vertex_color_use_as_albedo = true
		mmat.albedo_texture = fol_tex["albedo"]
		mmat.normal_enabled = true
		mmat.normal_texture = fol_tex["normal"]
		mmat.normal_scale = 1.15
		mmat.uv1_triplanar = true
		mmat.uv1_scale = Vector3(1.2, 1.2, 1.2)
		mmat.roughness = 0.94
		_moss_mm.material_override = mmat
		_moss_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_moss_mm)

	if _dead_trees_root == null:
		_dead_trees_root = Node3D.new()
		_dead_trees_root.name = "OldDeadTrees"
		add_child(_dead_trees_root)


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


func _build_unique_dead_tree(rng: RandomNumberGenerator, sakura_palette: Array[Color]) -> Node3D:
	var tree_root := Node3D.new()

	var wood_st := SurfaceTool.new()
	wood_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var leaf_st := SurfaceTool.new()
	leaf_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Huge natural variety: short gnarled snags to towering ancient dead trees!
	var size_roll := rng.randf()
	var trunk_h: float
	var base_r: float
	if size_roll < 0.28:
		# Short weathered stump-tree
		trunk_h = rng.randf_range(3.2, 5.8)
		base_r = rng.randf_range(0.24, 0.40)
	elif size_roll < 0.76:
		# Medium twisted tree
		trunk_h = rng.randf_range(6.2, 11.2)
		base_r = rng.randf_range(0.38, 0.62)
	else:
		# Huge towering ancient snag!
		trunk_h = rng.randf_range(12.0, 19.5)
		base_r = rng.randf_range(0.62, 1.05)

	# Pick 1-2 dominant leaf tones per tree for cohesive sakura / autumn harmony
	var has_leaves := rng.randf() < 0.72
	var primary_leaf_col: Color = sakura_palette[rng.randi() % sakura_palette.size()]
	var secondary_leaf_col: Color = sakura_palette[rng.randi() % sakura_palette.size()]

	# Build slightly curved multi-segment trunk
	var segs := rng.randi_range(3, 4)
	var cur_pos := Vector3.ZERO
	var cur_dir := Vector3(rng.randf_range(-0.14, 0.14), 1.0, rng.randf_range(-0.14, 0.14)).normalized()
	var cur_r := base_r
	var seg_len := trunk_h / float(segs)

	for s in range(segs):
		var next_r := cur_r * rng.randf_range(0.68, 0.80)
		var next_pos := cur_pos + cur_dir * seg_len
		_add_branch(wood_st, cur_pos, cur_dir, seg_len, cur_r, next_r, 6 if s == 0 else 5)

		# Fork primary boughs off middle and upper trunk joints
		if s >= 1:
			var bough_count := rng.randi_range(2, 4)
			for b in range(bough_count):
				var az := (float(b) / float(bough_count)) * TAU + rng.randf_range(-0.45, 0.45)
				var pitch := rng.randf_range(0.38, 0.82)
				var b_dir := Vector3(cos(az) * sin(pitch), cos(pitch), sin(az) * sin(pitch)).normalized()
				var b_len := trunk_h * rng.randf_range(0.24, 0.46) * (1.0 - float(s) * 0.10)
				var b_r0 := next_r * rng.randf_range(0.46, 0.68)
				var b_r1 := b_r0 * rng.randf_range(0.28, 0.45)
				_add_branch(wood_st, next_pos, b_dir, b_len, b_r0, b_r1, 5)
				var b_tip := next_pos + b_dir * b_len

				# Sub-twigs branching outward
				var twig_count := rng.randi_range(1, 3)
				for tw in range(twig_count):
					var t_frac := rng.randf_range(0.45, 0.98)
					var t_origin := next_pos.lerp(b_tip, t_frac)
					var t_az := az + rng.randf_range(-1.1, 1.1)
					var t_pitch := rng.randf_range(0.22, 0.88)
					var t_dir := Vector3(cos(t_az) * sin(t_pitch), cos(t_pitch), sin(t_az) * sin(t_pitch)).normalized()
					var t_len := b_len * rng.randf_range(0.38, 0.68)
					var t_r0 := lerpf(b_r0, b_r1, t_frac) * 0.72
					_add_branch(wood_st, t_origin, t_dir, t_len, t_r0, maxf(t_r0 * 0.28, 0.02), 4)
					var t_tip := t_origin + t_dir * t_len

					if has_leaves and rng.randf() < 0.78:
						var col := primary_leaf_col if rng.randf() < 0.65 else secondary_leaf_col
						_add_sakura_leaf_cluster(leaf_st, t_tip, rng, col, rng.randf_range(0.45, 1.15) * clampf(trunk_h / 9.0, 0.7, 1.6))

				if has_leaves and rng.randf() < 0.65:
					var col := primary_leaf_col if rng.randf() < 0.6 else secondary_leaf_col
					_add_sakura_leaf_cluster(leaf_st, b_tip, rng, col, rng.randf_range(0.55, 1.25) * clampf(trunk_h / 9.0, 0.7, 1.6))

		cur_pos = next_pos
		cur_r = next_r
		cur_dir = (cur_dir + Vector3(rng.randf_range(-0.24, 0.24), 0.10, rng.randf_range(-0.24, 0.24))).normalized()

	# A delicate crown tuft at the very top of the tree
	if has_leaves and rng.randf() < 0.75:
		_add_sakura_leaf_cluster(leaf_st, cur_pos, rng, primary_leaf_col, rng.randf_range(0.75, 1.45) * clampf(trunk_h / 9.0, 0.75, 1.7))

	wood_st.generate_normals()
	var wood_mi := MeshInstance3D.new()
	wood_mi.mesh = wood_st.commit()
	wood_mi.material_override = _dead_wood_mat
	tree_root.add_child(wood_mi)

	if has_leaves:
		leaf_st.generate_normals()
		var leaf_mesh := leaf_st.commit()
		if leaf_mesh.get_surface_count() > 0:
			var leaf_mi := MeshInstance3D.new()
			leaf_mi.mesh = leaf_mesh
			leaf_mi.material_override = _sakura_leaf_mat
			leaf_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tree_root.add_child(leaf_mi)

	return tree_root


func _add_sakura_leaf_cluster(st: SurfaceTool, center: Vector3, rng: RandomNumberGenerator, base_col: Color, radius: float) -> void:
	# Scatter a delicate airy spray of crisp diamond-shaped autumn / sakura petals & leaves
	var leaf_count := rng.randi_range(5, 10)
	for i in range(leaf_count):
		var offset := Vector3(
			rng.randf_range(-radius, radius),
			rng.randf_range(-radius * 0.45, radius * 0.65),
			rng.randf_range(-radius, radius)
		)
		var pos := center + offset
		var leaf_len := rng.randf_range(0.24, 0.52)
		var leaf_w := leaf_len * rng.randf_range(0.45, 0.72)

		var b := Basis.from_euler(Vector3(rng.randf_range(-1.1, 1.1), rng.randf_range(0.0, TAU), rng.randf_range(-0.9, 0.9)))
		var p_base := pos + b * Vector3(0.0, 0.0, -leaf_len * 0.5)
		var p_tip := pos + b * Vector3(0.0, 0.0, leaf_len * 0.5)
		var p_left := pos + b * Vector3(-leaf_w * 0.5, 0.04, 0.0)
		var p_right := pos + b * Vector3(leaf_w * 0.5, 0.04, 0.0)

		var shade := rng.randf_range(0.86, 1.16)
		var c := Color(clampf(base_col.r * shade, 0.0, 1.0), clampf(base_col.g * shade, 0.0, 1.0), clampf(base_col.b * shade, 0.0, 1.0))

		st.set_color(c); st.add_vertex(p_base)
		st.set_color(c); st.add_vertex(p_left)
		st.set_color(c); st.add_vertex(p_tip)

		st.set_color(c); st.add_vertex(p_base)
		st.set_color(c); st.add_vertex(p_tip)
		st.set_color(c); st.add_vertex(p_right)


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

	var half_w := terrain.get_half_width() * 0.90
	var half_l := terrain.get_half_length() * 0.92
	var water_y := terrain.water_level
	_chunk_world_span = terrain.terrain_width / float(4)

	# Clear previous destructible flora chunks & tracking lists
	for child in _flowers_root.get_children():
		child.queue_free()
	for child in _bushes_root.get_children():
		child.queue_free()
	_flower_chunks.clear()
	_bush_chunks.clear()
	_pebble_items.clear()
	_moss_items.clear()

	# 1. Lush wildflower DRIFTS (sweeping matching-palette meadow carpets across the map!)
	var placed_flowers := 0
	var attempts := 0
	var drift_palette: Array[Color] = [
		Color(0.99, 0.96, 0.88),
		Color(0.98, 0.80, 0.22),
		Color(0.96, 0.34, 0.42),
		Color(0.64, 0.42, 0.96),
		Color(0.36, 0.60, 0.98),
		Color(0.98, 0.56, 0.24),
		Color(0.96, 0.58, 0.76),
	]
	while placed_flowers < flower_count and attempts < flower_count * 8:
		attempts += 1
		var cx := rng.randf_range(-half_w, half_w)
		# Wildflowers carpet the lush warm southern & mid valleys before yielding to arctic snow
		var cz := rng.randf_range(-half_l * 0.28, half_l * 0.95)
		var cy := terrain.get_height_at(cx, cz)
		if cy < water_y + 1.05 or cy > minf(water_y + terrain.height_scale * 0.42, terrain.get_snow_line_at(cz) - 2.0):
			continue
		if terrain.get_normal_at(cx, cz).y < 0.80:
			continue

		# Pick a cohesive botanical style & hue for this sweeping wildflower drift!
		var drift_style := rng.randi() % 7
		var drift_col: Color = drift_palette[rng.randi() % drift_palette.size()]
		var cluster_n := rng.randi_range(4, 8)
		for _c in range(cluster_n):
			if placed_flowers >= flower_count:
				break
			var a := rng.randf_range(0.0, TAU)
			var r := rng.randf_range(0.4, 9.5)
			var wx := clampf(cx + cos(a) * r, -half_w, half_w)
			var wz := clampf(cz + sin(a) * r, -half_l, half_l)
			var wy := terrain.get_height_at(wx, wz)
			if wy < water_y + 1.0 or wy > minf(water_y + terrain.height_scale * 0.42, terrain.get_snow_line_at(wz) - 1.5):
				continue
			var n := terrain.get_normal_at(wx, wz)
			if n.y < 0.78:
				continue
			# Mostly match the drift's style with occasional playful companion blooms
			var use_style := drift_style if rng.randf() < 0.74 else -1
			var use_col := drift_col if rng.randf() < 0.62 else Color(-1, 0, 0)
			var flower_mesh := FloraGenerator.generate_flower_data(rng, use_style, use_col)
			var up_dir := Vector3.UP.lerp(n, 0.5).normalized()
			var b := Basis(Quaternion(Vector3.UP, up_dir)) * Basis(Vector3.UP, rng.randf_range(0.0, TAU))
			var sample_col := drift_col if use_col.r < 0.0 else use_col
			_append_to_chunk(_flower_chunks, wx, wz, flower_mesh, Transform3D(b, Vector3(wx, wy - 0.03, wz)), Vector3(wx, wy + 0.35, wz), sample_col, 0.75)
			placed_flowers += 1
	_finalize_chunks(_flower_chunks, _flowers_root, _flower_mat, false)

	# 2. Unique procedurally generated bushes & berry shrubs (low creeping to large wild thickets!)
	var placed_bushes := 0
	attempts = 0
	while placed_bushes < bush_count and attempts < bush_count * 16:
		attempts += 1
		var wx := rng.randf_range(-half_w, half_w)
		var wz := rng.randf_range(-half_l * 0.45, half_l * 0.95)
		var wy := terrain.get_height_at(wx, wz)
		if wy < water_y + 1.3 or wy > minf(water_y + terrain.height_scale * 0.42, terrain.get_snow_line_at(wz) - 1.0):
			continue
		var n := terrain.get_normal_at(wx, wz)
		if n.y < 0.78:
			continue
		var bush_mesh := FloraGenerator.generate_bush_data(rng)
		var up_dir := Vector3.UP.lerp(n, 0.45).normalized()
		var b := Basis(Quaternion(Vector3.UP, up_dir)) * Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		_append_to_chunk(_bush_chunks, wx, wz, bush_mesh, Transform3D(b, Vector3(wx, wy - 0.14, wz)), Vector3(wx, wy + 0.65, wz), Color(0.24, 0.50, 0.20), 1.15)
		placed_bushes += 1
	_finalize_chunks(_bush_chunks, _bushes_root, _bush_mat, true)

	# 3. Velvety moss patches near damp shores & shaded slopes
	var moss_palette: Array[Color] = [
		Color(0.22, 0.46, 0.18),
		Color(0.28, 0.52, 0.19),
		Color(0.18, 0.40, 0.16),
		Color(0.34, 0.48, 0.18),
	]
	_populate_colored(_moss_mm, _moss_mesh, terrain, rng, half_w, half_l, water_y + 0.15, water_y + terrain.height_scale * 0.34, 0.72, moss_count, 0.85, 2.25, moss_palette, -0.02, _moss_items)

	# 4. Small scree rocks & river pebbles
	var pebble_xforms: Array[Transform3D] = []
	attempts = 0
	while pebble_xforms.size() < pebble_count and attempts < pebble_count * 12:
		attempts += 1
		var wx := rng.randf_range(-half_w, half_w)
		var wz := rng.randf_range(-half_l, half_l)
		var wy := terrain.get_height_at(wx, wz)
		if wy < water_y - 1.8 or wy > water_y + terrain.height_scale * 0.62:
			continue
		var s := rng.randf_range(0.55, 1.85)
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, TAU), rng.randf_range(-0.3, 0.3))).scaled(Vector3(s, s * rng.randf_range(0.65, 1.15), s))
		pebble_xforms.append(Transform3D(b, Vector3(wx, wy - 0.08 * s, wz)))
		_pebble_items.append({"pos": Vector3(wx, wy + 0.18 * s, wz), "scale": s, "color": Color(0.52, 0.50, 0.46), "alive": true})

	var pmm := MultiMesh.new()
	pmm.transform_format = MultiMesh.TRANSFORM_3D
	pmm.mesh = _pebble_mesh
	pmm.instance_count = pebble_xforms.size()
	for i in range(pebble_xforms.size()):
		pmm.set_instance_transform(i, pebble_xforms[i])
	_pebbles_mm.multimesh = pmm

	# 5. Unique procedurally generated old dead trees from the unified TreeGenerator!
	for child in _dead_trees_root.get_children():
		child.queue_free()

	var wood_batch := SurfaceTool.new()
	wood_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf_batch := SurfaceTool.new()
	leaf_batch.begin(Mesh.PRIMITIVE_TRIANGLES)

	var placed_dead := 0
	attempts = 0
	var dead_target := dead_tree_count + 45
	while placed_dead < dead_target and attempts < dead_target * 28:
		attempts += 1
		var wx := rng.randf_range(-half_w, half_w)
		# Concentrate extra bare/weathered dead trees in the late-autumn -> early-winter transition zone!
		var wz := lerpf(half_l * 0.16, -half_l * 0.56, rng.randf())
		if placed_dead < 18:
			wz = rng.randf_range(half_l * 0.35, half_l * 0.92)
		var wy := terrain.get_height_at(wx, wz)
		if wy < water_y + 2.4 or wy > water_y + terrain.height_scale * 0.58:
			continue
		var n := terrain.get_normal_at(wx, wz)
		if n.y < 0.72:
			continue

		var nt := terrain.get_north_progress(wz)
		var tree_data := TreeGenerator.generate_tree_data(rng, TreeGenerator.TreeType.SAKURA_DEAD, {
			"season_t": nt,
			"force_bare": nt > 0.48 and rng.randf() < 0.85,
		})
		var lean := Vector3(rng.randf_range(-0.07, 0.07), rng.randf_range(0.0, TAU), rng.randf_range(-0.07, 0.07))
		var xform := Transform3D(Basis.from_euler(lean), Vector3(wx, wy - 0.25, wz))
		TreeGenerator.append_mesh_to_st(wood_batch, tree_data["wood_mesh"], xform)
		TreeGenerator.append_mesh_to_st(leaf_batch, tree_data["foliage_mesh"], xform)
		placed_dead += 1

	var wood_mi := MeshInstance3D.new()
	wood_mi.mesh = wood_batch.commit()
	wood_mi.material_override = _dead_wood_mat
	_dead_trees_root.add_child(wood_mi)

	var leaf_mesh := leaf_batch.commit()
	if leaf_mesh.get_surface_count() > 0:
		var leaf_mi := MeshInstance3D.new()
		leaf_mi.mesh = leaf_mesh
		leaf_mi.material_override = _sakura_leaf_mat
		leaf_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dead_trees_root.add_child(leaf_mi)


func _populate_colored(
	node: MultiMeshInstance3D,
	mesh_res: Mesh,
	terrain: TerrainGenerator,
	rng: RandomNumberGenerator,
	half_w: float,
	half_l: float,
	min_y: float,
	max_y: float,
	min_ny: float,
	target: int,
	min_scale: float,
	max_scale: float,
	palette: Array[Color],
	y_offset: float,
	out_items: Array[Dictionary] = []
) -> void:
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var attempts := 0
	var max_attempts := target * 14

	while xforms.size() < target and attempts < max_attempts:
		attempts += 1
		var wx := rng.randf_range(-half_w, half_w)
		var wz := rng.randf_range(-half_l * 0.40, half_l * 0.95)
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
		var col: Color = palette[rng.randi() % palette.size()]
		xforms.append(Transform3D(b, Vector3(wx, wy + y_offset, wz)))
		colors.append(col)
		out_items.append({"pos": Vector3(wx, wy + 0.12, wz), "scale": s, "color": col, "alive": true})

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh_res
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	node.multimesh = mm


func _chunk_key(wx: float, wz: float) -> Vector2i:
	return Vector2i(int(floor(wx / _chunk_world_span)), int(floor(wz / _chunk_world_span)))


func _append_to_chunk(
	chunks: Dictionary,
	wx: float,
	wz: float,
	src_mesh: ArrayMesh,
	xform: Transform3D,
	hit_pos: Vector3,
	debris_col: Color,
	hit_scale: float
) -> void:
	if src_mesh == null or src_mesh.get_surface_count() == 0:
		return
	var arr := src_mesh.surface_get_arrays(0)
	var src_verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var src_norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var has_colors := arr[Mesh.ARRAY_COLOR] != null
	var src_colors: PackedColorArray = arr[Mesh.ARRAY_COLOR] if has_colors else PackedColorArray()
	if src_verts.is_empty():
		return

	var key := _chunk_key(wx, wz)
	if not chunks.has(key):
		chunks[key] = {
			"verts": PackedVector3Array(),
			"norms": PackedVector3Array(),
			"colors": PackedColorArray(),
			"items": [],
			"mi": null,
			"dirty": false,
		}
	var chunk: Dictionary = chunks[key]
	var verts: PackedVector3Array = chunk["verts"]
	var norms: PackedVector3Array = chunk["norms"]
	var colors: PackedColorArray = chunk["colors"]
	var v_start := verts.size()
	var basis := xform.basis

	for i in range(src_verts.size()):
		verts.append(xform * src_verts[i])
		if i < src_norms.size():
			norms.append((basis * src_norms[i]).normalized())
		else:
			norms.append(Vector3.UP)
		if has_colors:
			colors.append(src_colors[i])
		else:
			colors.append(debris_col)

	chunk["verts"] = verts
	chunk["norms"] = norms
	chunk["colors"] = colors
	(chunk["items"] as Array).append({
		"pos": hit_pos,
		"color": debris_col,
		"scale": hit_scale,
		"v_start": v_start,
		"v_count": src_verts.size(),
		"alive": true,
	})


func _finalize_chunks(chunks: Dictionary, parent: Node3D, mat: Material, cast_shadow: bool) -> void:
	for key in chunks.keys():
		var chunk: Dictionary = chunks[key]
		var verts: PackedVector3Array = chunk["verts"]
		if verts.is_empty():
			continue
		var mi := MeshInstance3D.new()
		mi.material_override = mat
		if not cast_shadow:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.mesh = _build_chunk_mesh(chunk)
		parent.add_child(mi)
		chunk["mi"] = mi


func _build_chunk_mesh(chunk: Dictionary) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = chunk["verts"]
	arr[Mesh.ARRAY_NORMAL] = chunk["norms"]
	arr[Mesh.ARRAY_COLOR] = chunk["colors"]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


func _hit_chunk_group(chunks: Dictionary, center: Vector3, radius: float, kind: String, hits: Array[Dictionary]) -> void:
	var min_c := _chunk_key(center.x - radius - 2.0, center.z - radius - 2.0)
	var max_c := _chunk_key(center.x + radius + 2.0, center.z + radius + 2.0)
	var collapsed := Vector3(0.0, -9999.0, 0.0)

	for cx in range(min_c.x, max_c.x + 1):
		for cz in range(min_c.y, max_c.y + 1):
			var key := Vector2i(cx, cz)
			if not chunks.has(key):
				continue
			var chunk: Dictionary = chunks[key]
			var items: Array = chunk["items"]
			var verts: PackedVector3Array = chunk["verts"]
			var changed := false
			for item: Dictionary in items:
				if not item["alive"]:
					continue
				var r_eff := radius + float(item["scale"]) * 0.55
				if (item["pos"] as Vector3).distance_to(center) <= r_eff:
					item["alive"] = false
					var v_start: int = item["v_start"]
					var v_end: int = v_start + int(item["v_count"])
					for vi in range(v_start, v_end):
						verts[vi] = collapsed
					changed = true
					hits.append({"pos": item["pos"], "kind": kind, "color": item["color"], "scale": item["scale"]})
			if changed:
				chunk["verts"] = verts
				var mi: MeshInstance3D = chunk["mi"]
				if is_instance_valid(mi):
					mi.mesh = _build_chunk_mesh(chunk)


func hit_in_sphere(center: Vector3, radius: float) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var hide_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0.0, -9999.0, 0.0))

	_hit_chunk_group(_flower_chunks, center, radius, "flower", hits)
	_hit_chunk_group(_bush_chunks, center, radius, "bush", hits)

	if _pebbles_mm != null and _pebbles_mm.multimesh != null:
		for i in range(_pebble_items.size()):
			var item: Dictionary = _pebble_items[i]
			if not item["alive"]:
				continue
			if (item["pos"] as Vector3).distance_to(center) <= radius + float(item["scale"]) * 0.48:
				item["alive"] = false
				_pebbles_mm.multimesh.set_instance_transform(i, hide_xf)
				hits.append({"pos": item["pos"], "kind": "pebble", "color": item["color"], "scale": item["scale"]})

	if _moss_mm != null and _moss_mm.multimesh != null:
		for i in range(_moss_items.size()):
			var item: Dictionary = _moss_items[i]
			if not item["alive"]:
				continue
			if (item["pos"] as Vector3).distance_to(center) <= radius + float(item["scale"]) * 0.55:
				item["alive"] = false
				_moss_mm.multimesh.set_instance_transform(i, hide_xf)
				hits.append({"pos": item["pos"], "kind": "moss", "color": item["color"], "scale": item["scale"]})

	return hits
