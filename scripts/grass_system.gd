class_name GrassSystem
extends Node3D

@export var chunk_size: float = 42.0
@export var view_radius_chunks: int = 2
@export var blades_per_chunk: int = 1900
@export_range(0.0, 1.0) var density_factor: float = 0.85

var grass_material: ShaderMaterial
var _blade_mesh: ArrayMesh
var _terrain_ref: TerrainGenerator
var _follow_target: Node3D
var _chunks: Dictionary = {} # Vector2i -> MultiMeshInstance3D
var _last_chunk_coord: Vector2i = Vector2i(99999, 99999)


func _ready() -> void:
	_setup_mesh_and_material()


func _setup_mesh_and_material() -> void:
	if _blade_mesh == null:
		_blade_mesh = _create_curved_clump_mesh()
	if grass_material == null:
		var shader := load("res://shaders/grass.gdshader") as Shader
		grass_material = ShaderMaterial.new()
		grass_material.shader = shader


func _create_curved_clump_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	# 3 fanned, slightly arched 3D blades per clump for volumetric silhouette from every angle
	var blade_configs := [
		{"angle": 0.0, "offset": Vector2(0.0, 0.0), "height": 1.0, "width": 0.095, "bend": 0.24},
		{"angle": 2.094, "offset": Vector2(0.08, 0.05), "height": 0.84, "width": 0.078, "bend": 0.28},
		{"angle": 4.189, "offset": Vector2(-0.07, 0.06), "height": 0.92, "width": 0.085, "bend": 0.26},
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


func set_follow_target(target: Node3D) -> void:
	_follow_target = target


func clear_chunks() -> void:
	for key in _chunks.keys():
		var node: Node = _chunks[key]
		if is_instance_valid(node):
			node.queue_free()
	_chunks.clear()
	_last_chunk_coord = Vector2i(99999, 99999)


func populate(terrain: TerrainGenerator, _seed_offset: int = 0, center: Vector2 = Vector2.ZERO) -> void:
	_setup_mesh_and_material()
	_terrain_ref = terrain
	if grass_material != null:
		grass_material.set_shader_parameter("terrain_length", terrain.terrain_length)
	clear_chunks()

	var target_count := int(float(blades_per_chunk) * clampf(density_factor, 0.0, 1.0))
	if target_count <= 0:
		return

	# Synchronously build initial immediate 3x3 ring around spawn so grass is lush on frame 1
	var c := _world_to_chunk(center)
	_last_chunk_coord = c
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			_ensure_chunk(Vector2i(c.x + dx, c.y + dz))


func _world_to_chunk(pos_xz: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos_xz.x / chunk_size)), int(floor(pos_xz.y / chunk_size)))


func _process(_delta: float) -> void:
	if _terrain_ref == null or _follow_target == null:
		return
	if grass_material != null:
		grass_material.set_shader_parameter("player_position", _follow_target.global_position)
	var target_count := int(float(blades_per_chunk) * clampf(density_factor, 0.0, 1.0))
	if target_count <= 0:
		return

	var pos := Vector2(_follow_target.global_position.x, _follow_target.global_position.z)
	var cur_chunk := _world_to_chunk(pos)

	# Build at most 1 new missing chunk per frame (zero hitch, zero popping of existing blades!)
	var built_one := false
	for dz in range(-view_radius_chunks, view_radius_chunks + 1):
		for dx in range(-view_radius_chunks, view_radius_chunks + 1):
			var cc := Vector2i(cur_chunk.x + dx, cur_chunk.y + dz)
			if not _chunks.has(cc):
				if not built_one:
					_ensure_chunk(cc)
					built_one = true
			else:
				var node: MultiMeshInstance3D = _chunks[cc]
				node.visible = true

	# Simply hide distant chunks outside view radius + 1 (keeps them cached so returning is instant!)
	if cur_chunk != _last_chunk_coord:
		_last_chunk_coord = cur_chunk
		for key: Vector2i in _chunks.keys():
			var dist := maxi(absi(key.x - cur_chunk.x), absi(key.y - cur_chunk.y))
			var node: MultiMeshInstance3D = _chunks[key]
			node.visible = (dist <= view_radius_chunks + 1)


func _ensure_chunk(cc: Vector2i) -> void:
	if _chunks.has(cc) or _terrain_ref == null:
		return

	var target_count := int(float(blades_per_chunk) * clampf(density_factor, 0.0, 1.0))
	var min_x := float(cc.x) * chunk_size
	var min_z := float(cc.y) * chunk_size
	var max_x := min_x + chunk_size
	var max_z := min_z + chunk_size

	var half_w := _terrain_ref.get_half_width() * 0.90
	var min_z_world := _terrain_ref.get_min_z() + 28.0
	var max_z_world := _terrain_ref.get_max_z() * 0.92
	var water_y := _terrain_ref.water_level
	var max_grass_y := water_y + _terrain_ref.height_scale * 0.42

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "GrassChunk_%d_%d" % [cc.x, cc.y]
	mmi.material_override = grass_material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	_chunks[cc] = mmi

	# Skip chunk cleanly if completely outside landmass
	if max_x < -half_w or min_x > half_w or max_z < min_z_world or min_z > max_z_world:
		return

	# Deterministic seed unique to this world chunk -> blades NEVER shift or reload!
	var rng := RandomNumberGenerator.new()
	rng.seed = _terrain_ref.noise_seed * 7919 + cc.x * 73856093 + cc.y * 19349663 + 1337

	var transforms: Array[Transform3D] = []
	var customs: Array[Color] = []

	var attempts := 0
	var max_attempts := target_count * 5

	while transforms.size() < target_count and attempts < max_attempts:
		attempts += 1
		var wx := rng.randf_range(min_x, max_x)
		var wz := rng.randf_range(min_z, max_z)
		if absf(wx) > half_w or wz < min_z_world or wz > max_z_world:
			continue

		var wy := _terrain_ref.get_height_at(wx, wz)
		var local_snow := _terrain_ref.get_snow_line_at(wz)
		if wy < water_y + 1.05 or wy > minf(max_grass_y, local_snow - 1.5):
			continue

		var normal := _terrain_ref.get_normal_at(wx, wz)
		if normal.y < 0.80:
			continue

		var moisture := _terrain_ref.get_moisture_at(wx, wz)
		var patch_prob := 0.38 + moisture * 0.62
		if wy < water_y + 2.4:
			patch_prob *= smoothstep(water_y + 1.05, water_y + 2.4, wy)
		if wy > max_grass_y - 6.0:
			patch_prob *= smoothstep(max_grass_y, max_grass_y - 6.0, wy)

		if rng.randf() > patch_prob:
			continue

		var yaw := rng.randf_range(0.0, TAU)
		var scale_y := rng.randf_range(0.68, 1.50) * (0.78 + moisture * 0.42)
		var scale_xz := rng.randf_range(0.85, 1.40)

		var up_dir := Vector3.UP.lerp(normal, 0.38).normalized()
		var align_q := Quaternion(Vector3.UP, up_dir)
		var basis := (Basis(align_q) * Basis(Vector3.UP, yaw)).scaled(Vector3(scale_xz, scale_y, scale_xz))

		transforms.append(Transform3D(basis, Vector3(wx, wy - 0.04, wz)))
		customs.append(Color(rng.randf(), rng.randf(), moisture, clampf(scale_y / 1.5, 0.0, 1.0)))

	if transforms.is_empty():
		return

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _blade_mesh
	mm.instance_count = transforms.size()

	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_custom_data(i, customs[i])

	mmi.multimesh = mm


func set_sun_parameters(sun_dir: Vector3, sun_col: Color, sun_energy: float) -> void:
	if grass_material != null:
		grass_material.set_shader_parameter("sun_direction", sun_dir)
		grass_material.set_shader_parameter("sun_color", sun_col)
		grass_material.set_shader_parameter("sun_energy", sun_energy)
