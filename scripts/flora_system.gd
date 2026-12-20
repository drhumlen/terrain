class_name FloraSystem
extends Node3D

@export var flower_count: int = 1450
@export var bush_count: int = 620
@export var pebble_count: int = 1250
@export var moss_count: int = 1150
@export var dead_tree_count: int = 95

var _flowers_mi: MeshInstance3D
var _bushes_mi: MeshInstance3D
var _pebbles_mm: MultiMeshInstance3D
var _moss_mm: MultiMeshInstance3D
var _dead_trees_root: Node3D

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

	if _flowers_mi == null:
		_flowers_mi = MeshInstance3D.new()
		_flowers_mi.name = "UniqueWildflowers"
		var fmat := StandardMaterial3D.new()
		fmat.vertex_color_use_as_albedo = true
		fmat.roughness = 0.62
		fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_flowers_mi.material_override = fmat
		_flowers_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_flowers_mi)

	if _bushes_mi == null:
		var fol_tex := TextureGenerator.get_foliage_textures()
		_bushes_mi = MeshInstance3D.new()
		_bushes_mi.name = "UniqueBushes"
		var bmat := StandardMaterial3D.new()
		bmat.vertex_color_use_as_albedo = true
		bmat.albedo_texture = fol_tex["albedo"]
		bmat.normal_enabled = true
		bmat.normal_texture = fol_tex["normal"]
		bmat.normal_scale = 0.95
		bmat.uv1_triplanar = true
		bmat.uv1_scale = Vector3(0.9, 0.9, 0.9)
		bmat.roughness = 0.84
		_bushes_mi.material_override = bmat
		add_child(_bushes_mi)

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

	var half_size := terrain.terrain_size * 0.45
	var water_y := terrain.water_level

	# 1. Lush wildflower DRIFTS (sweeping matching-palette meadow carpets across the map!)
	var flower_batch := SurfaceTool.new()
	flower_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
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
		var cx := rng.randf_range(-half_size, half_size)
		var cz := rng.randf_range(-half_size, half_size)
		var cy := terrain.get_height_at(cx, cz)
		if cy < water_y + 1.05 or cy > water_y + terrain.height_scale * 0.42:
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
			var wx := clampf(cx + cos(a) * r, -half_size, half_size)
			var wz := clampf(cz + sin(a) * r, -half_size, half_size)
			var wy := terrain.get_height_at(wx, wz)
			if wy < water_y + 1.0 or wy > water_y + terrain.height_scale * 0.42:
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
			FloraGenerator.append_mesh_to_st(flower_batch, flower_mesh, Transform3D(b, Vector3(wx, wy - 0.03, wz)))
			placed_flowers += 1
	_flowers_mi.mesh = flower_batch.commit()

	# 2. Unique procedurally generated bushes & berry shrubs (low creeping to large wild thickets!)
	var bush_batch := SurfaceTool.new()
	bush_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var placed_bushes := 0
	attempts = 0
	while placed_bushes < bush_count and attempts < bush_count * 16:
		attempts += 1
		var wx := rng.randf_range(-half_size, half_size)
		var wz := rng.randf_range(-half_size, half_size)
		var wy := terrain.get_height_at(wx, wz)
		if wy < water_y + 1.3 or wy > water_y + terrain.height_scale * 0.42:
			continue
		var n := terrain.get_normal_at(wx, wz)
		if n.y < 0.78:
			continue
		var bush_mesh := FloraGenerator.generate_bush_data(rng)
		var up_dir := Vector3.UP.lerp(n, 0.45).normalized()
		var b := Basis(Quaternion(Vector3.UP, up_dir)) * Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		FloraGenerator.append_mesh_to_st(bush_batch, bush_mesh, Transform3D(b, Vector3(wx, wy - 0.14, wz)))
		placed_bushes += 1
	_bushes_mi.mesh = bush_batch.commit()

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
	attempts = 0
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

	# 5. Unique procedurally generated old dead trees from the unified TreeGenerator!
	for child in _dead_trees_root.get_children():
		child.queue_free()

	var wood_batch := SurfaceTool.new()
	wood_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf_batch := SurfaceTool.new()
	leaf_batch.begin(Mesh.PRIMITIVE_TRIANGLES)

	var placed_dead := 0
	attempts = 0
	while placed_dead < dead_tree_count and attempts < dead_tree_count * 26:
		attempts += 1
		var wx := rng.randf_range(-half_size, half_size)
		var wz := rng.randf_range(-half_size, half_size)
		var wy := terrain.get_height_at(wx, wz)
		if wy < water_y + 2.4 or wy > water_y + terrain.height_scale * 0.54:
			continue
		var n := terrain.get_normal_at(wx, wz)
		if n.y < 0.72:
			continue

		var tree_data := TreeGenerator.generate_tree_data(rng, TreeGenerator.TreeType.SAKURA_DEAD)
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
