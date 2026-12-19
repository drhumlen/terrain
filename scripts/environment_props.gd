class_name EnvironmentProps
extends Node3D

var _rock_mm: MultiMeshInstance3D
var _trunk_mm: MultiMeshInstance3D
var _foliage_mm: MultiMeshInstance3D
var _snow_cap_mm: MultiMeshInstance3D
var _lights_mm: MultiMeshInstance3D
var _ornaments_mm: MultiMeshInstance3D
var _stars_mm: MultiMeshInstance3D
var _hero_lights: Array[OmniLight3D] = []

var _rock_mesh: ArrayMesh
var _trunk_mesh: CylinderMesh
var _foliage_mesh: ArrayMesh
var _snow_cap_mesh: ArrayMesh
var _bulb_mesh: SphereMesh
var _star_mesh: ArrayMesh

var _lights_material: ShaderMaterial
var _star_material: StandardMaterial3D
var _current_glow_factor: float = 0.65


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
	if _snow_cap_mesh == null:
		_snow_cap_mesh = _create_snow_cap_mesh()
	if _bulb_mesh == null:
		_bulb_mesh = SphereMesh.new()
		_bulb_mesh.radius = 0.105
		_bulb_mesh.height = 0.21
		_bulb_mesh.radial_segments = 6
		_bulb_mesh.rings = 4
	if _star_mesh == null:
		_star_mesh = _create_star_topper_mesh()

	if _lights_material == null:
		var shader := load("res://shaders/christmas_lights.gdshader") as Shader
		_lights_material = ShaderMaterial.new()
		_lights_material.shader = shader
		_lights_material.set_shader_parameter("glow_factor", _current_glow_factor)

	if _star_material == null:
		_star_material = StandardMaterial3D.new()
		_star_material.albedo_color = Color(1.0, 0.88, 0.42)
		_star_material.emission_enabled = true
		_star_material.emission = Color(1.0, 0.78, 0.26)
		_star_material.emission_energy_multiplier = 2.6
		_star_material.metallic = 0.65
		_star_material.roughness = 0.25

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
		foliage_mat.albedo_color = Color(0.11, 0.24, 0.12)
		foliage_mat.roughness = 0.84
		_foliage_mm.material_override = foliage_mat
		add_child(_foliage_mm)

	if _snow_cap_mm == null:
		_snow_cap_mm = MultiMeshInstance3D.new()
		_snow_cap_mm.name = "TreeSnowCaps"
		var snow_mat := StandardMaterial3D.new()
		snow_mat.albedo_color = Color(0.93, 0.96, 1.0)
		snow_mat.roughness = 0.50
		snow_mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		snow_mat.metallic = 0.08
		_snow_cap_mm.material_override = snow_mat
		add_child(_snow_cap_mm)

	if _lights_mm == null:
		_lights_mm = MultiMeshInstance3D.new()
		_lights_mm.name = "ChristmasLights"
		_lights_mm.material_override = _lights_material
		_lights_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_lights_mm)

	if _ornaments_mm == null:
		_ornaments_mm = MultiMeshInstance3D.new()
		_ornaments_mm.name = "ChristmasOrnaments"
		var orn_mat := StandardMaterial3D.new()
		orn_mat.vertex_color_use_as_albedo = true
		orn_mat.metallic = 0.85
		orn_mat.roughness = 0.16
		_ornaments_mm.material_override = orn_mat
		_ornaments_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ornaments_mm)

	if _stars_mm == null:
		_stars_mm = MultiMeshInstance3D.new()
		_stars_mm.name = "ChristmasStars"
		_stars_mm.material_override = _star_material
		_stars_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_stars_mm)


func set_festive_glow(factor: float) -> void:
	_current_glow_factor = clampf(factor, 0.0, 1.2)
	if _lights_material != null:
		_lights_material.set_shader_parameter("glow_factor", _current_glow_factor)
	if _star_material != null:
		_star_material.emission_energy_multiplier = 0.8 + _current_glow_factor * 3.8
	for l in _hero_lights:
		if is_instance_valid(l):
			l.light_energy = 0.25 + _current_glow_factor * 1.9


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

			st.add_vertex(p0)
			st.add_vertex(tip)
			st.add_vertex(p1)

			st.add_vertex(center_base)
			st.add_vertex(p0)
			st.add_vertex(p1)

	st.generate_normals()
	return st.commit()


func _create_snow_cap_mesh() -> ArrayMesh:
	# Soft snow mantle draped slightly above the upper portions of all 3 pine tiers
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var tiers := [
		{"y": 2.95, "h": 2.15, "r": 1.18},
		{"y": 4.35, "h": 1.85, "r": 0.92},
		{"y": 5.55, "h": 1.64, "r": 0.66},
	]
	var sides := 7
	for t in tiers:
		var base_y: float = t["y"]
		var tip_y: float = base_y + float(t["h"])
		var r: float = t["r"]
		var tip := Vector3(0.0, tip_y, 0.0)
		for s in range(sides):
			var a0 := float(s) / float(sides) * TAU
			var a1 := float(s + 1) / float(sides) * TAU
			var droop0 := sin(float(s) * 2.1) * 0.14
			var droop1 := sin(float(s + 1) * 2.1) * 0.14
			var p0 := Vector3(cos(a0) * r, base_y + droop0, sin(a0) * r)
			var p1 := Vector3(cos(a1) * r, base_y + droop1, sin(a1) * r)

			st.add_vertex(p0)
			st.add_vertex(tip)
			st.add_vertex(p1)

	st.generate_normals()
	return st.commit()


func _create_star_topper_mesh() -> ArrayMesh:
	# Crisp 3D double-pyramid glowing star topper
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var points := 5
	var outer_r := 0.44
	var inner_r := 0.19
	var depth := 0.11

	for i in range(points * 2):
		var a0 := float(i) / float(points * 2) * TAU - PI * 0.5
		var a1 := float(i + 1) / float(points * 2) * TAU - PI * 0.5
		var r0 := outer_r if (i % 2 == 0) else inner_r
		var r1 := outer_r if ((i + 1) % 2 == 0) else inner_r

		var v0 := Vector3(cos(a0) * r0, sin(a0) * r0, 0.0)
		var v1 := Vector3(cos(a1) * r1, sin(a1) * r1, 0.0)
		var front := Vector3(0.0, 0.0, depth)
		var back := Vector3(0.0, 0.0, -depth)

		st.add_vertex(front); st.add_vertex(v0); st.add_vertex(v1)
		st.add_vertex(back); st.add_vertex(v1); st.add_vertex(v0)

	st.generate_normals()
	return st.commit()


func _clear_hero_lights() -> void:
	for l in _hero_lights:
		if is_instance_valid(l):
			l.queue_free()
	_hero_lights.clear()


func populate(terrain: TerrainGenerator) -> void:
	_setup_meshes()
	_clear_hero_lights()

	var rng := RandomNumberGenerator.new()
	rng.seed = terrain.noise_seed * 2029 + 511

	var half_size := terrain.terrain_size * 0.45
	var water_y := terrain.water_level

	# Boulders along shorelines, underwater shallows, and rocky slopes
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

	# Festive Christmas palette (warm gold, ruby red, emerald, sapphire, icy white, amber)
	var light_palette: Array[Color] = [
		Color(1.0, 0.78, 0.28),
		Color(1.0, 0.24, 0.22),
		Color(0.18, 0.96, 0.48),
		Color(0.28, 0.62, 1.0),
		Color(1.0, 0.94, 0.80),
	]
	var ornament_palette: Array[Color] = [
		Color(0.86, 0.12, 0.16),
		Color(0.96, 0.78, 0.22),
		Color(0.88, 0.92, 0.98),
		Color(0.18, 0.44, 0.92),
	]

	var trunk_transforms: Array[Transform3D] = []
	var foliage_transforms: Array[Transform3D] = []
	var snow_cap_transforms: Array[Transform3D] = []
	var star_transforms: Array[Transform3D] = []
	var light_transforms: Array[Transform3D] = []
	var light_customs: Array[Color] = []
	var orn_transforms: Array[Transform3D] = []
	var orn_colors: Array[Color] = []

	attempts = 0
	var max_tree_y := water_y + terrain.height_scale * 0.48
	var min_tree_y := water_y + 2.0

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

		var s := rng.randf_range(0.78, 1.62)
		var yaw := rng.randf_range(0.0, TAU)
		var sy := s * rng.randf_range(0.92, 1.24)
		var tree_basis := Basis(Vector3.UP, yaw).scaled(Vector3(s, sy, s))
		var tree_origin := Vector3(wx, wy - 0.15 * sy, wz)

		trunk_transforms.append(Transform3D(tree_basis, Vector3(wx, wy + 1.15 * sy, wz)))
		foliage_transforms.append(Transform3D(tree_basis, tree_origin))

		# Most pines wear snowy mantles (nearly all at mid-to-high elevations!)
		var alt_t := clampf((wy - min_tree_y) / maxf(max_tree_y - min_tree_y, 1.0), 0.0, 1.0)
		var is_snowy := rng.randf() < lerpf(0.55, 0.96, alt_t)
		if is_snowy:
			snow_cap_transforms.append(Transform3D(tree_basis, tree_origin))

		# Make ~48% of all pines festive twinkling Christmas trees!
		var is_christmas := rng.randf() < 0.48
		if is_christmas:
			# Golden star topper at the peak
			var star_pos := tree_origin + Vector3(0.0, 7.22 * sy, 0.0)
			var star_basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * (s * 0.95))
			star_transforms.append(Transform3D(star_basis, star_pos))

			# Spiraling twinkling fairy lights around the tree silhouette
			var num_bulbs := 16
			for b in range(num_bulbs):
				var t := float(b) / float(num_bulbs - 1)
				var local_y := lerpf(1.78, 6.55, t)
				var cone_r := lerpf(1.78, 0.34, t) + 0.08
				var spiral_a := t * TAU * 3.1 + yaw
				var bulb_pos := tree_origin + Vector3(cos(spiral_a) * cone_r * s, local_y * sy, sin(spiral_a) * cone_r * s)
				var bulb_scale := rng.randf_range(0.85, 1.35) * s
				light_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * bulb_scale), bulb_pos))

				var col: Color = light_palette[(b + trunk_transforms.size()) % light_palette.size()]
				light_customs.append(Color(col.r, col.g, col.b, rng.randf()))

			# Glossy metallic ornaments nestled on the branches
			var num_orn := 6
			for o in range(num_orn):
				var ot := lerpf(0.12, 0.72, float(o) / float(num_orn))
				var oy := lerpf(1.85, 6.1, ot)
				var or_r := lerpf(1.68, 0.56, ot) + 0.04
				var oa := rng.randf_range(0.0, TAU)
				var o_pos := tree_origin + Vector3(cos(oa) * or_r * s, oy * sy, sin(oa) * or_r * s)
				var o_scale := rng.randf_range(1.15, 1.65) * s
				orn_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * o_scale), o_pos))
				orn_colors.append(ornament_palette[(o + trunk_transforms.size()) % ornament_palette.size()])

			# Add a handful of warm subtle holiday OmniLights on festive trees near the central lake
			if _hero_lights.size() < 12 and Vector2(wx, wz).length() < 200.0:
				var hl := OmniLight3D.new()
				hl.light_color = Color(1.0, 0.78, 0.40)
				hl.omni_range = 18.0
				hl.omni_attenuation = 1.6
				hl.light_energy = 0.25 + _current_glow_factor * 1.9
				hl.shadow_enabled = false
				hl.position = tree_origin + Vector3(0.0, 4.2 * sy, 0.0)
				add_child(hl)
				_hero_lights.append(hl)

	_assign_mm(_trunk_mm, _trunk_mesh, trunk_transforms)
	_assign_mm(_foliage_mm, _foliage_mesh, foliage_transforms)
	_assign_mm(_snow_cap_mm, _snow_cap_mesh, snow_cap_transforms)
	_assign_mm(_stars_mm, _star_mesh, star_transforms)

	# Lights MultiMesh with custom RGB + twinkle phase
	var lmm := MultiMesh.new()
	lmm.transform_format = MultiMesh.TRANSFORM_3D
	lmm.use_custom_data = true
	lmm.mesh = _bulb_mesh
	lmm.instance_count = light_transforms.size()
	for i in range(light_transforms.size()):
		lmm.set_instance_transform(i, light_transforms[i])
		lmm.set_instance_custom_data(i, light_customs[i])
	_lights_mm.multimesh = lmm

	# Ornaments MultiMesh with metallic vertex colors
	var omm := MultiMesh.new()
	omm.transform_format = MultiMesh.TRANSFORM_3D
	omm.use_colors = true
	omm.mesh = _bulb_mesh
	omm.instance_count = orn_transforms.size()
	for i in range(orn_transforms.size()):
		omm.set_instance_transform(i, orn_transforms[i])
		omm.set_instance_color(i, orn_colors[i])
	_ornaments_mm.multimesh = omm


func _assign_mm(node: MultiMeshInstance3D, mesh_res: Mesh, xforms: Array[Transform3D]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh_res
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	node.multimesh = mm
