class_name EnvironmentProps
extends Node3D

var _rock_mm: MultiMeshInstance3D
var _forest_wood_mi: MeshInstance3D
var _forest_foliage_mi: MeshInstance3D
var _forest_snow_mi: MeshInstance3D
var _lights_mm: MultiMeshInstance3D
var _ornaments_mm: MultiMeshInstance3D
var _stars_mm: MultiMeshInstance3D
var _hero_lights: Array[OmniLight3D] = []
var _boulder_items: Array[Dictionary] = []

var _rock_mesh: ArrayMesh
var _bulb_mesh: SphereMesh
var _star_mesh: ArrayMesh

var _lights_material: ShaderMaterial
var _star_material: StandardMaterial3D
var _wood_material: StandardMaterial3D
var _foliage_material: StandardMaterial3D
var _snow_material: ShaderMaterial
var _current_glow_factor: float = 0.65
var _current_snow_glitter: float = 1.0


func _ready() -> void:
	_setup_meshes()


func _setup_meshes() -> void:
	if _rock_mesh == null:
		_rock_mesh = _create_boulder_mesh()
	if _bulb_mesh == null:
		_bulb_mesh = SphereMesh.new()
		_bulb_mesh.radius = 0.115
		_bulb_mesh.height = 0.23
		_bulb_mesh.radial_segments = 6
		_bulb_mesh.rings = 4
	if _star_mesh == null:
		_star_mesh = _create_star_topper_mesh()

	if _wood_material == null:
		var bark_tex := TextureGenerator.get_bark_textures()
		_wood_material = StandardMaterial3D.new()
		_wood_material.vertex_color_use_as_albedo = true
		_wood_material.albedo_texture = bark_tex["albedo"]
		_wood_material.normal_enabled = true
		_wood_material.normal_texture = bark_tex["normal"]
		_wood_material.normal_scale = 1.25
		_wood_material.uv1_triplanar = true
		_wood_material.uv1_scale = Vector3(0.45, 0.45, 0.45)
		_wood_material.roughness = 0.94

	if _foliage_material == null:
		var fol_tex := TextureGenerator.get_foliage_textures()
		_foliage_material = StandardMaterial3D.new()
		_foliage_material.vertex_color_use_as_albedo = true
		_foliage_material.albedo_texture = fol_tex["albedo"]
		_foliage_material.normal_enabled = true
		_foliage_material.normal_texture = fol_tex["normal"]
		_foliage_material.normal_scale = 0.85
		_foliage_material.uv1_triplanar = true
		_foliage_material.uv1_scale = Vector3(0.75, 0.75, 0.75)
		_foliage_material.roughness = 0.82
		_foliage_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	if _snow_material == null:
		var snow_sh := load("res://shaders/tree_snow.gdshader") as Shader
		_snow_material = ShaderMaterial.new()
		_snow_material.shader = snow_sh
		_snow_material.set_shader_parameter("snow_glitter_intensity", _current_snow_glitter)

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
		var rock_tex := TextureGenerator.get_rock_textures()
		_rock_mm = MultiMeshInstance3D.new()
		_rock_mm.name = "Boulders"
		var rock_mat := StandardMaterial3D.new()
		rock_mat.albedo_color = Color(0.48, 0.47, 0.45)
		rock_mat.albedo_texture = rock_tex["albedo"]
		rock_mat.normal_enabled = true
		rock_mat.normal_texture = rock_tex["normal"]
		rock_mat.normal_scale = 1.4
		rock_mat.uv1_triplanar = true
		rock_mat.uv1_scale = Vector3(0.55, 0.55, 0.55)
		rock_mat.roughness = 0.88
		_rock_mm.material_override = rock_mat
		add_child(_rock_mm)

	if _forest_wood_mi == null:
		_forest_wood_mi = MeshInstance3D.new()
		_forest_wood_mi.name = "UniqueForestWood"
		_forest_wood_mi.material_override = _wood_material
		add_child(_forest_wood_mi)

	if _forest_foliage_mi == null:
		_forest_foliage_mi = MeshInstance3D.new()
		_forest_foliage_mi.name = "UniqueForestFoliage"
		_forest_foliage_mi.material_override = _foliage_material
		add_child(_forest_foliage_mi)

	if _forest_snow_mi == null:
		_forest_snow_mi = MeshInstance3D.new()
		_forest_snow_mi.name = "UniqueForestSnow"
		_forest_snow_mi.material_override = _snow_material
		add_child(_forest_snow_mi)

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


func set_snow_glitter_intensity(val: float) -> void:
	_current_snow_glitter = clampf(val, 0.0, 2.0)
	if _snow_material != null:
		_snow_material.set_shader_parameter("snow_glitter_intensity", _current_snow_glitter)


func update_snow_lighting(sun_dir: Vector3, sun_col: Color) -> void:
	if _snow_material != null:
		_snow_material.set_shader_parameter("sun_direction", sun_dir)
		_snow_material.set_shader_parameter("sun_color", sun_col)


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


func _create_star_topper_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var points := 5
	var outer_r := 0.48
	var inner_r := 0.21
	var depth := 0.12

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
	_boulder_items.clear()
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
		var xf := Transform3D(basis, Vector3(wx, wy - sy * 0.22, wz))
		rock_transforms.append(xf)
		_boulder_items.append({
			"pos": Vector3(wx, wy + sy * 0.32, wz),
			"scale": (sx + sy + sz) / 3.0,
			"base_xf": xf,
			"hp": 2,
			"alive": true,
		})

	var rock_mm := MultiMesh.new()
	rock_mm.transform_format = MultiMesh.TRANSFORM_3D
	rock_mm.mesh = _rock_mesh
	rock_mm.instance_count = rock_transforms.size()
	for i in range(rock_transforms.size()):
		rock_mm.set_instance_transform(i, rock_transforms[i])
	_rock_mm.multimesh = rock_mm

	# Festive Christmas palette (warm gold, ruby red, emerald, sapphire, icy white)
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

	# Merge hundreds of completely UNIQUE trees from our generalized TreeGenerator!
	var wood_batch := SurfaceTool.new()
	wood_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var foliage_batch := SurfaceTool.new()
	foliage_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var snow_batch := SurfaceTool.new()
	snow_batch.begin(Mesh.PRIMITIVE_TRIANGLES)

	var star_transforms: Array[Transform3D] = []
	var light_transforms: Array[Transform3D] = []
	var light_customs: Array[Color] = []
	var orn_transforms: Array[Transform3D] = []
	var orn_colors: Array[Color] = []

	var placed_trees := 0
	attempts = 0
	var max_tree_y := water_y + terrain.height_scale * 0.50
	var min_tree_y := water_y + 1.8
	var target_trees := 480

	while placed_trees < target_trees and attempts < 14000:
		attempts += 1
		var wx := rng.randf_range(-half_size, half_size)
		var wz := rng.randf_range(-half_size, half_size)
		var wy := terrain.get_height_at(wx, wz)

		if wy < min_tree_y or wy > max_tree_y:
			continue
		if terrain.get_normal_at(wx, wz).y < 0.80:
			continue

		var alt_t := clampf((wy - min_tree_y) / maxf(max_tree_y - min_tree_y, 1.0), 0.0, 1.0)
		var is_snowy := rng.randf() < lerpf(0.48, 0.95, alt_t)

		# Mix unique alpine pines (~68%) with varied broadleaf oaks, birches & autumn maples (~32%)!
		var is_pine := rng.randf() < (0.62 + alt_t * 0.28)
		var tree_type := TreeGenerator.TreeType.PINE if is_pine else TreeGenerator.TreeType.BROADLEAF
		var is_christmas := is_pine and (rng.randf() < 0.48)

		var tree_data := TreeGenerator.generate_tree_data(rng, tree_type, {
			"has_snow": is_snowy,
			"is_christmas": is_christmas,
		})

		var yaw := rng.randf_range(0.0, TAU)
		var lean := Vector3(rng.randf_range(-0.04, 0.04), yaw, rng.randf_range(-0.04, 0.04))
		var tree_xform := Transform3D(Basis.from_euler(lean), Vector3(wx, wy - 0.24, wz))

		TreeGenerator.append_mesh_to_st(wood_batch, tree_data["wood_mesh"], tree_xform)
		TreeGenerator.append_mesh_to_st(foliage_batch, tree_data["foliage_mesh"], tree_xform)
		if is_snowy:
			TreeGenerator.append_mesh_to_st(snow_batch, tree_data["snow_mesh"], tree_xform)

		if is_christmas:
			var star_world := tree_xform * (tree_data["top_pos"] as Vector3)
			var h_scale := clampf(float(tree_data["height"]) / 11.0, 0.72, 1.65)
			star_transforms.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * h_scale), star_world))

			var l_pts: Array[Vector3] = tree_data["light_points"]
			for b in range(l_pts.size()):
				var bulb_pos := tree_xform * l_pts[b]
				var bulb_s := rng.randf_range(0.88, 1.38)
				light_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * bulb_s), bulb_pos))
				var col: Color = light_palette[(b + placed_trees) % light_palette.size()]
				light_customs.append(Color(col.r, col.g, col.b, rng.randf()))

			var o_pts: Array[Vector3] = tree_data["ornament_points"]
			for o in range(o_pts.size()):
				var o_pos := tree_xform * o_pts[o]
				var o_s := rng.randf_range(1.15, 1.65)
				orn_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * o_s), o_pos))
				orn_colors.append(ornament_palette[(o + placed_trees) % ornament_palette.size()])

			if _hero_lights.size() < 12 and Vector2(wx, wz).length() < 210.0:
				var hl := OmniLight3D.new()
				hl.light_color = Color(1.0, 0.78, 0.40)
				hl.omni_range = 19.0
				hl.omni_attenuation = 1.6
				hl.light_energy = 0.25 + _current_glow_factor * 1.9
				hl.shadow_enabled = false
				hl.position = Vector3(wx, wy + float(tree_data["height"]) * 0.55, wz)
				add_child(hl)
				_hero_lights.append(hl)

		placed_trees += 1

	_forest_wood_mi.mesh = wood_batch.commit()
	_forest_foliage_mi.mesh = foliage_batch.commit()
	_forest_snow_mi.mesh = snow_batch.commit()

	# Stars MultiMesh
	var smm := MultiMesh.new()
	smm.transform_format = MultiMesh.TRANSFORM_3D
	smm.mesh = _star_mesh
	smm.instance_count = star_transforms.size()
	for i in range(star_transforms.size()):
		smm.set_instance_transform(i, star_transforms[i])
	_stars_mm.multimesh = smm

	# Lights MultiMesh
	var lmm := MultiMesh.new()
	lmm.transform_format = MultiMesh.TRANSFORM_3D
	lmm.use_custom_data = true
	lmm.mesh = _bulb_mesh
	lmm.instance_count = light_transforms.size()
	for i in range(light_transforms.size()):
		lmm.set_instance_transform(i, light_transforms[i])
		lmm.set_instance_custom_data(i, light_customs[i])
	_lights_mm.multimesh = lmm

	# Ornaments MultiMesh
	var omm := MultiMesh.new()
	omm.transform_format = MultiMesh.TRANSFORM_3D
	omm.use_colors = true
	omm.mesh = _bulb_mesh
	omm.instance_count = orn_transforms.size()
	for i in range(orn_transforms.size()):
		omm.set_instance_transform(i, orn_transforms[i])
		omm.set_instance_color(i, orn_colors[i])
	_ornaments_mm.multimesh = omm


func hit_boulders_in_sphere(center: Vector3, radius: float) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	if _rock_mm == null or _rock_mm.multimesh == null:
		return hits
	var hide_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0.0, -9999.0, 0.0))
	for i in range(_boulder_items.size()):
		var item: Dictionary = _boulder_items[i]
		if not item["alive"]:
			continue
		var s: float = item["scale"]
		var r_eff := radius + s * 0.85
		if (item["pos"] as Vector3).distance_to(center) <= r_eff:
			var hp := int(item["hp"]) - 1
			item["hp"] = hp
			if hp <= 0:
				item["alive"] = false
				_rock_mm.multimesh.set_instance_transform(i, hide_xf)
				hits.append({"pos": item["pos"], "scale": s, "shattered": true})
			else:
				# Visibly shrink & tilt the cracked boulder after the first strike!
				var base_xf: Transform3D = item["base_xf"]
				var cracked_xf := Transform3D(base_xf.basis.scaled(Vector3(0.84, 0.78, 0.86)), base_xf.origin - Vector3(0.0, 0.08 * s, 0.0))
				_rock_mm.multimesh.set_instance_transform(i, cracked_xf)
				hits.append({"pos": item["pos"], "scale": s, "shattered": false})
	return hits
