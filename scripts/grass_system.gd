class_name GrassSystem
extends MultiMeshInstance3D

@export var max_instances: int = 18000
@export_range(0.0, 1.0) var density_factor: float = 0.85

var grass_material: ShaderMaterial
var _blade_mesh: ArrayMesh


func _ready() -> void:
	_setup_mesh_and_material()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _setup_mesh_and_material() -> void:
	if _blade_mesh == null:
		_blade_mesh = _create_curved_clump_mesh()
	if grass_material == null:
		var shader := load("res://shaders/grass.gdshader") as Shader
		grass_material = ShaderMaterial.new()
		grass_material.shader = shader
	material_override = grass_material


func _create_curved_clump_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	# 3 fanned, slightly arched 3D blades per clump for volumetric silhouette from every angle
	var blade_configs := [
		{"angle": 0.0, "offset": Vector2(0.0, 0.0), "height": 1.0, "width": 0.09, "bend": 0.24},
		{"angle": 2.094, "offset": Vector2(0.08, 0.05), "height": 0.84, "width": 0.075, "bend": 0.28},
		{"angle": 4.189, "offset": Vector2(-0.07, 0.06), "height": 0.92, "width": 0.08, "bend": 0.26},
	]

	var segments := 4
	var base_vertex := 0

	for cfg in blade_configs:
		var angle: float = cfg["angle"]
		var offset: Vector2 = cfg["offset"]
		var h: float = cfg["height"]
		var w: float = cfg["width"]
		var bend: float = cfg["bend"]

		var basis_rot := Basis(Vector3.UP, angle)

		for s in range(segments + 1):
			var t := float(s) / float(segments)
			var y := t * h
			var z_curve := t * t * bend
			var half_w := w * (1.0 - pow(t, 1.35)) * 0.5
			if s == segments:
				half_w = 0.0

			# Subtle outward normal tilt so sunlight catches the curved blade softly
			var local_n := Vector3(0.0, 0.35 + t * 0.25, 0.92).normalized()
			var world_n := (basis_rot * local_n).normalized()

			var p_left := basis_rot * Vector3(-half_w, y, z_curve) + Vector3(offset.x, 0.0, offset.y)
			var p_right := basis_rot * Vector3(half_w, y, z_curve) + Vector3(offset.x, 0.0, offset.y)

			verts.append(p_left)
			verts.append(p_right)
			norms.append(world_n)
			norms.append(world_n)
			uvs.append(Vector2(0.0, t))
			uvs.append(Vector2(1.0, t))

		for s in range(segments):
			var i0 := base_vertex + s * 2
			var i1 := i0 + 1
			var i2 := i0 + 2
			var i3 := i0 + 3
			indices.append(i0)
			indices.append(i1)
			indices.append(i2)
			indices.append(i1)
			indices.append(i3)
			indices.append(i2)

		base_vertex += (segments + 1) * 2

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


func populate(terrain: TerrainGenerator, seed_offset: int = 0) -> void:
	_setup_mesh_and_material()

	var target_count := int(float(max_instances) * clampf(density_factor, 0.0, 1.0))
	if target_count <= 0:
		multimesh = null
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = terrain.noise_seed * 7919 + 1337 + seed_offset

	var half_size := terrain.terrain_size * 0.46
	var water_y := terrain.water_level
	var max_grass_y := water_y + terrain.height_scale * 0.44

	var transforms: Array[Transform3D] = []
	var customs: Array[Color] = []

	var attempts := 0
	var max_attempts := target_count * 7

	while transforms.size() < target_count and attempts < max_attempts:
		attempts += 1
		var wx := rng.randf_range(-half_size, half_size)
		var wz := rng.randf_range(-half_size, half_size)
		var wy := terrain.get_height_at(wx, wz)

		# Only grow above shoreline sand and below alpine rock/snow
		if wy < water_y + 1.05 or wy > max_grass_y:
			continue

		var normal := terrain.get_normal_at(wx, wz)
		if normal.y < 0.80:
			continue

		# Natural clustering using moisture/noise
		var moisture := terrain.get_moisture_at(wx, wz)
		var patch_prob := 0.35 + moisture * 0.65
		if wy < water_y + 2.2:
			patch_prob *= smoothstep(water_y + 1.05, water_y + 2.2, wy)
		if wy > max_grass_y - 4.0:
			patch_prob *= smoothstep(max_grass_y, max_grass_y - 4.0, wy)

		if rng.randf() > patch_prob:
			continue

		var yaw := rng.randf_range(0.0, TAU)
		var scale_y := rng.randf_range(0.68, 1.48) * (0.78 + moisture * 0.42)
		var scale_xz := rng.randf_range(0.85, 1.38)

		# Tilt grass slightly toward terrain normal for natural growth on slopes
		var up_dir := Vector3.UP.lerp(normal, 0.38).normalized()
		var basis := Basis(up_dir, yaw)
		var align_q := Quaternion(Vector3.UP, up_dir)
		basis = Basis(align_q) * Basis(Vector3.UP, yaw)
		basis = basis.scaled(Vector3(scale_xz, scale_y, scale_xz))

		transforms.append(Transform3D(basis, Vector3(wx, wy - 0.04, wz)))
		# Store: R = color warmth, G = wind phase, B = moisture, A = height norm
		customs.append(Color(rng.randf(), rng.randf(), moisture, clampf(scale_y / 1.5, 0.0, 1.0)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _blade_mesh
	mm.instance_count = transforms.size()

	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_custom_data(i, customs[i])

	multimesh = mm


func set_sun_parameters(sun_dir: Vector3, sun_col: Color, sun_energy: float) -> void:
	if grass_material != null:
		grass_material.set_shader_parameter("sun_direction", sun_dir)
		grass_material.set_shader_parameter("sun_color", sun_col)
		grass_material.set_shader_parameter("sun_energy", sun_energy)
