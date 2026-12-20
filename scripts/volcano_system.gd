class_name VolcanoSystem
extends Node3D

@export var volcano_count: int = 3

var _mat_basalt: StandardMaterial3D
var _mat_lava_lake: ShaderMaterial
var _mat_lava_stream: ShaderMaterial
var _mat_smoke: ShaderMaterial
var _mat_ember: ShaderMaterial
var _crater_lights: Array[OmniLight3D] = []
var _volcano_data: Array[Dictionary] = []
var _time_acc: float = 0.0


func _ready() -> void:
	_setup_materials()


func _setup_materials() -> void:
	if _mat_basalt != null:
		return

	var rock_tex := TextureGenerator.get_rock_textures()
	_mat_basalt = StandardMaterial3D.new()
	_mat_basalt.albedo_color = Color(0.14, 0.13, 0.14) # Dark volcanic basalt & ash
	_mat_basalt.albedo_texture = rock_tex["albedo"]
	_mat_basalt.normal_enabled = true
	_mat_basalt.normal_texture = rock_tex["normal"]
	_mat_basalt.normal_scale = 1.65
	_mat_basalt.uv1_triplanar = true
	_mat_basalt.uv1_scale = Vector3(0.08, 0.08, 0.08)
	_mat_basalt.roughness = 0.94

	var lava_shader := load("res://shaders/lava.gdshader") as Shader
	_mat_lava_lake = ShaderMaterial.new()
	_mat_lava_lake.shader = lava_shader
	_mat_lava_lake.set_shader_parameter("is_stream", 0.0)

	_mat_lava_stream = ShaderMaterial.new()
	_mat_lava_stream.shader = lava_shader
	_mat_lava_stream.set_shader_parameter("is_stream", 1.0)

	var ash_shader := load("res://shaders/volcano_ash.gdshader") as Shader
	_mat_smoke = ShaderMaterial.new()
	_mat_smoke.shader = ash_shader
	_mat_smoke.set_shader_parameter("is_ember", 0.0)

	_mat_ember = ShaderMaterial.new()
	_mat_ember.shader = ash_shader
	_mat_ember.set_shader_parameter("is_ember", 1.0)


func _clear() -> void:
	for child in get_children():
		child.queue_free()
	_crater_lights.clear()
	_volcano_data.clear()


func populate(terrain: TerrainGenerator) -> void:
	_setup_materials()
	_clear()

	var rng := RandomNumberGenerator.new()
	rng.seed = terrain.noise_seed * 8861 + 449
	var half := terrain.terrain_size * 0.42
	var water_y := terrain.water_level

	for i in range(volcano_count):
		var angle := (float(i) / float(volcano_count)) * TAU + rng.randf_range(-0.35, 0.35) + 0.55
		var dist := rng.randf_range(half * 0.62, half * 0.96)
		var cx := cos(angle) * dist
		var cz := sin(angle) * dist
		var base_y := maxf(terrain.get_height_at(cx, cz), water_y - 2.0) - 6.0

		var radius := rng.randf_range(52.0, 74.0)
		var height := rng.randf_range(52.0, 78.0)
		var crater_r := radius * rng.randf_range(0.18, 0.24)
		_build_volcano(Vector3(cx, base_y, cz), radius, height, crater_r, rng)


func _build_volcano(base_pos: Vector3, radius: float, height: float, crater_r: float, rng: RandomNumberGenerator) -> void:
	var root := Node3D.new()
	root.position = base_pos
	add_child(root)

	var seed_off := rng.randf_range(0.0, 100.0)
	_volcano_data.append({
		"center": base_pos,
		"radius": radius,
		"height": height,
		"crater_r": crater_r,
		"seed_off": seed_off,
	})

	# 1. Solid outward-facing dark basalt volcanic cone with sunken summit caldera
	var cone_mesh := _create_volcano_cone_mesh(radius, height, crater_r, seed_off)
	var cone_mi := MeshInstance3D.new()
	cone_mi.name = "BasaltCone"
	cone_mi.mesh = cone_mesh
	cone_mi.material_override = _mat_basalt
	root.add_child(cone_mi)

	# 2. Glowing molten lava lake bubbling inside the crater caldera
	var lava_lake_y := height - 6.2
	var lava_disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = crater_r * 1.05
	cm.bottom_radius = crater_r * 0.90
	cm.height = 1.0
	cm.radial_segments = 16
	lava_disc.mesh = cm
	lava_disc.material_override = _mat_lava_lake
	lava_disc.position = Vector3(0.0, lava_lake_y, 0.0)
	root.add_child(lava_disc)

	# 3. Four glowing magma streams hugging the EXACT basalt cone surface & flowing strictly downhill!
	var stream_count := 4
	for s in range(stream_count):
		var a := (float(s) / float(stream_count)) * TAU + rng.randf_range(-0.42, 0.42)
		var stream_mesh := _create_lava_stream_mesh(a, radius, height, crater_r, seed_off, rng)
		var smi := MeshInstance3D.new()
		smi.mesh = stream_mesh
		smi.material_override = _mat_lava_stream
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(smi)

	# 4. Fiery flickering OmniLight3D illuminating the crater & smoke undersides
	var cl := OmniLight3D.new()
	cl.light_color = Color(1.0, 0.42, 0.10)
	cl.omni_range = 85.0
	cl.omni_attenuation = 1.3
	cl.light_energy = 6.2
	cl.shadow_enabled = false
	cl.position = Vector3(0.0, height + 7.5, 0.0)
	root.add_child(cl)
	_crater_lights.append(cl)

	# 5. Rising dark volcanic smoke & ash plume
	var smoke_mm := _make_particle_mm(46, _mat_smoke, rng, Vector3(0.0, height - 4.0, 0.0))
	smoke_mm.name = "AshSmokePlume"
	root.add_child(smoke_mm)

	# 6. Swirling incandescent fiery embers rising from the caldera
	var ember_mm := _make_particle_mm(72, _mat_ember, rng, Vector3(0.0, height - 2.0, 0.0))
	ember_mm.name = "VolcanicEmbers"
	root.add_child(ember_mm)


func get_positions() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for v: Dictionary in _volcano_data:
		pts.append(v["center"] as Vector3)
	return pts


func get_height_at(wx: float, wz: float) -> float:
	var best_h := -99999.0
	for v: Dictionary in _volcano_data:
		var c: Vector3 = v["center"]
		var dx := wx - c.x
		var dz := wz - c.z
		var dist := sqrt(dx * dx + dz * dz)
		var radius: float = v["radius"]
		var max_r := radius * 1.25
		if dist >= max_r:
			continue
		var height: float = v["height"]
		var crater_r: float = v["crater_r"]
		var seed_off: float = v["seed_off"]
		var a := atan2(dz, dx)
		var ridge := (sin(a * 5.0 + seed_off) * 0.12 + sin(a * 9.0 - seed_off * 1.4) * 0.07)
		var eff_base_r := radius * (1.0 + ridge)
		var eff_crater_r := crater_r * (1.0 + ridge * 0.65)
		if dist >= eff_base_r:
			continue

		var local_y: float
		if dist >= eff_crater_r:
			var r_frac := clampf((eff_base_r - dist) / maxf(eff_base_r - eff_crater_r, 0.01), 0.0, 1.0)
			var climb := pow(r_frac, 1.0 / 0.82)
			local_y = pow(climb, 1.15) * height + sin(a * 7.0 + climb * 5.0) * 2.1 * (1.0 - climb * 0.5)
		else:
			# Sunken caldera bowl inside the rim
			var dip := clampf(1.0 - (dist / maxf(eff_crater_r, 0.01)), 0.0, 1.0)
			local_y = lerpf(height, height - 10.5, dip)
		best_h = maxf(best_h, c.y + local_y)
	return best_h


func _sample_outer_cone(a: float, climb: float, radius: float, height: float, crater_r: float, seed_off: float) -> Vector3:
	var ridge := (sin(a * 5.0 + seed_off) * 0.12 + sin(a * 9.0 - seed_off * 1.4) * 0.07)
	var cur_r := lerpf(radius, crater_r, pow(climb, 0.82)) * (1.0 + ridge * (1.0 - climb * 0.35))
	var cur_y := pow(climb, 1.15) * height + sin(a * 7.0 + climb * 5.0) * 2.1 * (1.0 - climb * 0.5)
	return Vector3(cos(a) * cur_r, cur_y, sin(a) * cur_r)


func _create_volcano_cone_mesh(radius: float, height: float, crater_r: float, seed_off: float) -> ArrayMesh:
	var rings := 20
	var segs := 28

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var ring_verts: Array[PackedVector3Array] = []
	for r_i in range(rings + 1):
		var t := float(r_i) / float(rings) # 0 = base, 0.84 = rim, 1.0 = inside caldera floor
		var row := PackedVector3Array()
		row.resize(segs)
		for s in range(segs):
			var a := (float(s) / float(segs)) * TAU
			if t <= 0.84:
				row[s] = _sample_outer_cone(a, t / 0.84, radius, height, crater_r, seed_off)
			else:
				var dip := (t - 0.84) / 0.16
				var cur_r := lerpf(crater_r, crater_r * 0.25, dip)
				var cur_y := lerpf(height, height - 10.5, dip)
				row[s] = Vector3(cos(a) * cur_r, cur_y, sin(a) * cur_r)
		ring_verts.append(row)

	for r_i in range(rings):
		var r0 := ring_verts[r_i]
		var r1 := ring_verts[r_i + 1]
		for s in range(segs):
			var sn := (s + 1) % segs
			var p0 := r0[s]
			var p1 := r0[sn]
			var p2 := r1[s]
			var p3 := r1[sn]
			# Clockwise front-face winding in Godot so OUTER basalt walls render solid!
			st.add_vertex(p0); st.add_vertex(p1); st.add_vertex(p2)
			st.add_vertex(p1); st.add_vertex(p3); st.add_vertex(p2)

	st.generate_normals()
	return st.commit()


func _create_lava_stream_mesh(base_angle: float, radius: float, height: float, crater_r: float, seed_off: float, rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var steps := 24
	var wiggle_seed := rng.randf_range(0.0, TAU)
	var prev_l := Vector3.ZERO
	var prev_c := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var prev_v := 0.0

	for i in range(steps + 1):
		var v_frac := float(i) / float(steps) # 0 = top crater rim, 1 = bottom base (downhill!)
		var climb := lerpf(0.99, 0.12, v_frac)
		var a := base_angle + sin(v_frac * 6.0 + wiggle_seed) * 0.09
		var half_da := lerpf(0.055, 0.105, v_frac)

		# Sample left, center, and right EXACTLY on the basalt cone mesh so stream sits 100% flush!
		var p_c := _sample_outer_cone(a, climb, radius, height, crater_r, seed_off) + Vector3(0.0, 0.34, 0.0)
		var p_l := _sample_outer_cone(a - half_da, climb, radius, height, crater_r, seed_off) + Vector3(0.0, 0.06, 0.0)
		var p_r := _sample_outer_cone(a + half_da, climb, radius, height, crater_r, seed_off) + Vector3(0.0, 0.06, 0.0)

		if i > 0:
			# Left half of domed flush lava channel
			st.set_uv(Vector2(0.0, prev_v)); st.add_vertex(prev_l)
			st.set_uv(Vector2(0.5, prev_v)); st.add_vertex(prev_c)
			st.set_uv(Vector2(0.0, v_frac)); st.add_vertex(p_l)

			st.set_uv(Vector2(0.5, prev_v)); st.add_vertex(prev_c)
			st.set_uv(Vector2(0.5, v_frac)); st.add_vertex(p_c)
			st.set_uv(Vector2(0.0, v_frac)); st.add_vertex(p_l)

			# Right half of domed flush lava channel
			st.set_uv(Vector2(0.5, prev_v)); st.add_vertex(prev_c)
			st.set_uv(Vector2(1.0, prev_v)); st.add_vertex(prev_r)
			st.set_uv(Vector2(0.5, v_frac)); st.add_vertex(p_c)

			st.set_uv(Vector2(1.0, prev_v)); st.add_vertex(prev_r)
			st.set_uv(Vector2(1.0, v_frac)); st.add_vertex(p_r)
			st.set_uv(Vector2(0.5, v_frac)); st.add_vertex(p_c)

		prev_l = p_l
		prev_c = p_c
		prev_r = p_r
		prev_v = v_frac

	st.generate_normals()
	return st.commit()


func _make_particle_mm(count: int, mat: ShaderMaterial, rng: RandomNumberGenerator, local_pos: Vector3) -> MultiMeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = count
	for i in range(count):
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.position = local_pos
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-180.0, -40.0, -180.0), Vector3(360.0, 260.0, 360.0))
	return mmi


func _process(delta: float) -> void:
	_time_acc += delta
	for i in range(_crater_lights.size()):
		var l := _crater_lights[i]
		if is_instance_valid(l):
			l.light_energy = 6.8 + sin(_time_acc * 3.4 + float(i) * 2.1) * 1.4 + sin(_time_acc * 7.1 + float(i)) * 0.6
