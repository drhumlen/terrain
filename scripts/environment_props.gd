class_name EnvironmentProps
extends Node3D

var _rock_mm: MultiMeshInstance3D
var _trunk_mm: MultiMeshInstance3D
var _foliage_mm: MultiMeshInstance3D

var _rock_mesh: ArrayMesh
var _trunk_mesh: CylinderMesh
var _foliage_mesh: ArrayMesh


func _ready() -> void:
	_setup_meshes()


func _setup_meshes() -> void:
	if _rock_mesh == null:
		_rock_mesh = _create_boulder_mesh()
	if _trunk_mesh == null:
		_trunk_mesh = CylinderMesh.new()
		_trunk_mesh.top_radius = 0.14
		_trunk_mesh.bottom_radius = 0.28
		_trunk_mesh.height = 3.2
		_trunk_mesh.radial_segments = 7
		var trunk_mat := StandardMaterial3D.new()
		trunk_mat.albedo_color = Color(0.26, 0.18, 0.13)
		trunk_mat.roughness = 0.94
		_trunk_mesh.material = trunk_mat
	if _foliage_mesh == null:
		_foliage_mesh = _create_pine_foliage_mesh()

	if _rock_mm == null:
		_rock_mm = MultiMeshInstance3D.new()
		_rock_mm.name = "Boulders"
		var rock_mat := StandardMaterial3D.new()
		rock_mat.albedo_color = Color(0.36, 0.35, 0.33)
		rock_mat.roughness = 0.88
		_rock_mm.material_override = rock_mat
		add_child(_rock_mm)

	if _trunk_mm == null:
		_trunk_mm = MultiMeshInstance3D.new()
		_trunk_mm.name = "TreeTrunks"
		add_child(_trunk_mm)

	if _foliage_mm == null:
		_foliage_mm = MultiMeshInstance3D.new()
		_foliage_mm.name = "TreeFoliage"
		var foliage_mat := StandardMaterial3D.new()
		foliage_mat.albedo_color = Color(0.14, 0.27, 0.14)
		foliage_mat.roughness = 0.82
		_foliage_mm.material_override = foliage_mat
		add_child(_foliage_mm)


func _create_boulder_mesh() -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 0.85
	sphere.height = 1.25
	sphere.radial_segments = 8
	sphere.rings = 5

	var st := SurfaceTool.new()
	st.create_from(sphere, 0)
	var arr := st.commit_to_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]

	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in range(verts.size()):
		var v := verts[i]
		var jitter := 1.0 + sin(v.x * 3.1) * cos(v.z * 2.7) * 0.22 + sin(v.y * 4.2) * 0.14
		verts[i] = Vector3(v.x * jitter * 1.15, v.y * jitter * 0.82, v.z * jitter)
	arr[Mesh.ARRAY_VERTEX] = verts

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

	var st2 := SurfaceTool.new()
	st2.create_from(mesh, 0)
	st2.generate_normals()
	return st2.commit()


func _create_pine_foliage_mesh() -> ArrayMesh:
	# Three stacked tapered conifer tiers for a crisp silhouette
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var tiers := [
		{"y": 1.6, "h": 3.4, "r": 1.75},
		{"y": 3.2, "h": 2.9, "r": 1.38},
		{"y": 4.7, "h": 2.4, "r": 0.96},
	]
	var sides := 7
	for t in tiers:
		var base_y: float = t["y"]
		var tip_y: float = base_y + float(t["h"])
		var r: float = t["r"]
		var tip := Vector3(0.0, tip_y, 0.0)
		var center_base := Vector3(0.0, base_y, 0.0)
		for s in range(sides):
			var a0 := float(s) / float(sides) * TAU
			var a1 := float(s + 1) / float(sides) * TAU
			var p0 := Vector3(cos(a0) * r, base_y, sin(a0) * r)
			var p1 := Vector3(cos(a1) * r, base_y, sin(a1) * r)

			# Outer side triangle
			st.add_vertex(p0)
			st.add_vertex(tip)
			st.add_vertex(p1)

			# Bottom cap so trees look solid from below too
			st.add_vertex(center_base)
			st.add_vertex(p0)
			st.add_vertex(p1)

	st.generate_normals()
	return st.commit()


func populate(terrain: TerrainGenerator) -> void:
	_setup_meshes()

	var rng := RandomNumberGenerator.new()
	rng.seed = terrain.noise_seed * 2029 + 511

	var half_size := terrain.terrain_size * 0.45
	var water_y := terrain.water_level

	# Boulders along shorelines, underwater shallows (great for refractions!), and rocky slopes
	var rock_transforms: Array[Transform3D] = []
	var attempts := 0
	while rock_transforms.size() < 650 and attempts < 9500:
		attempts += 1
		var wx := rng.randf_range(-half_size, half_size)
		var wz := rng.randf_range(-half_size, half_size)
		var wy := terrain.get_height_at(wx, wz)

		if wy < water_y - 3.6 or wy > water_y + terrain.height_scale * 0.56:
			continue

		var normal := terrain.get_normal_at(wx, wz)
		var near_shore := absf(wy - water_y) < 1.8
		if not near_shore and normal.y < 0.72 and rng.randf() > 0.35:
			continue
		if not near_shore and normal.y >= 0.72 and rng.randf() > 0.18:
			continue

		var sx := rng.randf_range(0.55, 2.2)
		var sy := rng.randf_range(0.45, 1.45)
		var sz := rng.randf_range(0.55, 2.0)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.0, TAU), rng.randf_range(-0.2, 0.2)))
		basis = basis.scaled(Vector3(sx, sy, sz))
		rock_transforms.append(Transform3D(basis, Vector3(wx, wy - sy * 0.22, wz)))

	var rock_mm := MultiMesh.new()
	rock_mm.transform_format = MultiMesh.TRANSFORM_3D
	rock_mm.mesh = _rock_mesh
	rock_mm.instance_count = rock_transforms.size()
	for i in range(rock_transforms.size()):
		rock_mm.set_instance_transform(i, rock_transforms[i])
	_rock_mm.multimesh = rock_mm

	# Stylized alpine pines clustered on mid-elevation foothills
	var trunk_transforms: Array[Transform3D] = []
	var foliage_transforms: Array[Transform3D] = []
	attempts = 0
	var max_tree_y := water_y + terrain.height_scale * 0.44
	var min_tree_y := water_y + 2.2

	while trunk_transforms.size() < 620 and attempts < 14000:
		attempts += 1
		var wx := rng.randf_range(-half_size, half_size)
		var wz := rng.randf_range(-half_size, half_size)
		var wy := terrain.get_height_at(wx, wz)

		if wy < min_tree_y or wy > max_tree_y:
			continue

		var normal := terrain.get_normal_at(wx, wz)
		if normal.y < 0.82:
			continue

		# Keep trees away from the immediate foreground center camera sightline
		if Vector2(wx, wz).length() < 16.0:
			continue

		var s := rng.randf_range(0.75, 1.55)
		var yaw := rng.randf_range(0.0, TAU)
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(s, s * rng.randf_range(0.92, 1.25), s))
		trunk_transforms.append(Transform3D(basis, Vector3(wx, wy + 1.15 * s, wz)))
		foliage_transforms.append(Transform3D(basis, Vector3(wx, wy - 0.15 * s, wz)))

	var trunk_mm := MultiMesh.new()
	trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
	trunk_mm.mesh = _trunk_mesh
	trunk_mm.instance_count = trunk_transforms.size()
	for i in range(trunk_transforms.size()):
		trunk_mm.set_instance_transform(i, trunk_transforms[i])
	_trunk_mm.multimesh = trunk_mm

	var foliage_mm := MultiMesh.new()
	foliage_mm.transform_format = MultiMesh.TRANSFORM_3D
	foliage_mm.mesh = _foliage_mesh
	foliage_mm.instance_count = foliage_transforms.size()
	for i in range(foliage_transforms.size()):
		foliage_mm.set_instance_transform(i, foliage_transforms[i])
	_foliage_mm.multimesh = foliage_mm
