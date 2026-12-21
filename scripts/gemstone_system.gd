class_name GemstoneSystem
extends Node3D

@export var outcrop_count: int = 440

var _crystal_mm: MultiMeshInstance3D
var _ore_mm: MultiMeshInstance3D
var _crystal_mesh: ArrayMesh
var _ore_mesh: ArrayMesh
var _gem_material: ShaderMaterial
var _crystal_items: Array[Dictionary] = []
var _ore_items: Array[Dictionary] = []


func _ready() -> void:
	_setup_resources()


func _setup_resources() -> void:
	if _crystal_mesh == null:
		_crystal_mesh = _create_crystal_cluster_mesh()
	if _ore_mesh == null:
		_ore_mesh = _create_ore_vein_mesh()
	if _gem_material == null:
		var sh := load("res://shaders/gemstone.gdshader") as Shader
		_gem_material = ShaderMaterial.new()
		_gem_material.shader = sh

	if _crystal_mm == null:
		_crystal_mm = MultiMeshInstance3D.new()
		_crystal_mm.name = "GemstoneCrystals"
		_crystal_mm.material_override = _gem_material
		_crystal_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_crystal_mm)

	if _ore_mm == null:
		_ore_mm = MultiMeshInstance3D.new()
		_ore_mm.name = "MetallicOreVeins"
		_ore_mm.material_override = _gem_material
		_ore_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ore_mm)


func _create_crystal_cluster_mesh() -> ArrayMesh:
	# Cluster of 6 angled hexagonal pointed crystal spires bursting from rock
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var spires := [
		{"origin": Vector3(0.0, -0.1, 0.0), "dir": Vector3(0.05, 1.0, -0.04).normalized(), "len": 1.15, "r": 0.24},
		{"origin": Vector3(0.26, -0.1, 0.14), "dir": Vector3(0.42, 0.88, 0.22).normalized(), "len": 0.86, "r": 0.19},
		{"origin": Vector3(-0.24, -0.1, 0.18), "dir": Vector3(-0.46, 0.84, 0.28).normalized(), "len": 0.78, "r": 0.17},
		{"origin": Vector3(-0.14, -0.1, -0.26), "dir": Vector3(-0.24, 0.86, -0.45).normalized(), "len": 0.92, "r": 0.20},
		{"origin": Vector3(0.18, -0.1, -0.22), "dir": Vector3(0.36, 0.84, -0.40).normalized(), "len": 0.66, "r": 0.15},
		{"origin": Vector3(0.06, -0.1, 0.30), "dir": Vector3(0.14, 0.78, 0.60).normalized(), "len": 0.58, "r": 0.14},
	]
	for sp in spires:
		_add_hex_crystal(st, sp["origin"], sp["dir"], float(sp["len"]), float(sp["r"]))

	st.generate_normals()
	return st.commit()


func _add_hex_crystal(st: SurfaceTool, origin: Vector3, dir: Vector3, length: float, radius: float) -> void:
	var up := dir.normalized()
	var ref := Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.85 else Vector3.FORWARD
	var t := up.cross(ref).normalized()
	var b := up.cross(t).normalized()
	var shoulder := origin + up * (length * 0.70)
	var tip := origin + up * length
	var sides := 6

	for s in range(sides):
		var a0 := float(s) / float(sides) * TAU
		var a1 := float(s + 1) / float(sides) * TAU
		var d0 := t * cos(a0) + b * sin(a0)
		var d1 := t * cos(a1) + b * sin(a1)
		var p0 := origin + d0 * radius
		var p1 := origin + d1 * radius
		var q0 := shoulder + d0 * (radius * 0.86)
		var q1 := shoulder + d1 * (radius * 0.86)

		# Hex prism shaft
		st.add_vertex(p0); st.add_vertex(q0); st.add_vertex(p1)
		st.add_vertex(p1); st.add_vertex(q0); st.add_vertex(q1)
		# Crisp faceted pyramid tip
		st.add_vertex(q0); st.add_vertex(tip); st.add_vertex(q1)


func _create_ore_vein_mesh() -> ArrayMesh:
	# Chunky angular metallic ore nuggets protruding cleanly out of mountain rock
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var chunks := [
		{"offset": Vector3(0.0, 0.20, 0.0), "r": 0.42},
		{"offset": Vector3(0.36, 0.14, 0.18), "r": 0.28},
		{"offset": Vector3(-0.34, 0.16, -0.14), "r": 0.30},
		{"offset": Vector3(0.10, 0.12, -0.32), "r": 0.24},
	]
	for ch in chunks:
		var sphere := SphereMesh.new()
		sphere.radius = float(ch["r"])
		sphere.height = float(ch["r"]) * 1.48
		sphere.radial_segments = 6
		sphere.rings = 3
		var tmp := SurfaceTool.new()
		tmp.create_from(sphere, 0)
		var arr := tmp.commit_to_arrays()
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idxs: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var off: Vector3 = ch["offset"]
		for k in range(0, idxs.size(), 3):
			for j in range(3):
				var v := verts[idxs[k + j]]
				var fac := 1.0 + sin(v.x * 8.0 + v.z * 6.0) * 0.22
				st.add_vertex(off + v * fac)

	st.generate_normals()
	return st.commit()


func populate(terrain: TerrainGenerator) -> void:
	_setup_resources()

	var rng := RandomNumberGenerator.new()
	rng.seed = terrain.noise_seed * 9461 + 271

	var half_w := terrain.get_half_width() * 0.90
	var half_l := terrain.get_half_length() * 0.92
	var water_y := terrain.water_level

	var crystal_palette: Array[Color] = [
		Color(0.92, 0.11, 0.27), # Ruby
		Color(0.09, 0.80, 0.41), # Emerald
		Color(0.62, 0.26, 0.94), # Amethyst
	]
	var metal_palette: Array[Color] = [
		Color(1.0, 0.79, 0.18),  # Gold
		Color(0.86, 0.91, 0.96), # Silver
		Color(0.88, 0.46, 0.22), # Copper
	]

	var crystal_kinds: Array[String] = ["ruby", "emerald", "amethyst"]
	var metal_kinds: Array[String] = ["gold", "silver", "copper"]
	var crystal_xforms: Array[Transform3D] = []
	var crystal_customs: Array[Color] = []
	var ore_xforms: Array[Transform3D] = []
	var ore_customs: Array[Color] = []
	_crystal_items.clear()
	_ore_items.clear()

	var attempts := 0
	var max_attempts := outcrop_count * 26

	while (crystal_xforms.size() + ore_xforms.size()) < outcrop_count and attempts < max_attempts:
		attempts += 1
		var wx := rng.randf_range(-half_w, half_w)
		var wz := rng.randf_range(-half_l, half_l)
		var wy := terrain.get_height_at(wx, wz)

		# Spawn strictly on rocky mountain slopes, crags, and high ridges (richer in the glacial arctic north!)
		if wy < water_y + 10.0:
			continue
		var n := terrain.get_normal_at(wx, wz)
		var north_t := terrain.get_north_progress_at(wx, wz)
		var is_rocky := n.y < (0.86 if north_t > 0.55 else 0.84) or wy > water_y + terrain.height_scale * lerpf(0.36, 0.24, north_t)
		if not is_rocky:
			continue

		var s := rng.randf_range(0.75, 1.85)
		var yaw := rng.randf_range(0.0, TAU)
		# Burst outward along the cliff/mountain surface normal!
		var align_q := Quaternion(Vector3.UP, n)
		var basis := (Basis(align_q) * Basis(Vector3.UP, yaw)).scaled(Vector3.ONE * s)
		var xform := Transform3D(basis, Vector3(wx, wy - 0.16 * s, wz))

		if rng.randf() < 0.54:
			var c_idx := rng.randi() % crystal_palette.size()
			var col: Color = crystal_palette[c_idx]
			var kind: String = crystal_kinds[c_idx]
			# Roughly 45% of crystal clusters glow vividly in the dark!
			var is_glow := rng.randf() < 0.45
			var mode_offset := 2.0 if is_glow else 0.0
			crystal_xforms.append(xform)
			crystal_customs.append(Color(col.r, col.g, col.b, mode_offset + rng.randf() * 0.98))
			_crystal_items.append({
				"pos": Vector3(wx, wy + 0.35 * s, wz),
				"kind": kind,
				"color": col,
				"is_metal": false,
				"is_glow": is_glow,
				"scale": s,
				"alive": true,
			})
		else:
			var m_idx := rng.randi() % metal_palette.size()
			var col: Color = metal_palette[m_idx]
			var kind: String = metal_kinds[m_idx]
			ore_xforms.append(xform)
			# Add +1.0 to alpha to signal metallic shader mode
			ore_customs.append(Color(col.r, col.g, col.b, 1.0 + rng.randf() * 0.98))
			_ore_items.append({
				"pos": Vector3(wx, wy + 0.25 * s, wz),
				"kind": kind,
				"color": col,
				"is_metal": true,
				"is_glow": false,
				"scale": s,
				"alive": true,
			})

	_assign_mm(_crystal_mm, _crystal_mesh, crystal_xforms, crystal_customs)
	_assign_mm(_ore_mm, _ore_mesh, ore_xforms, ore_customs)


func _assign_mm(node: MultiMeshInstance3D, mesh_res: Mesh, xforms: Array[Transform3D], customs: Array[Color]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh_res
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_custom_data(i, customs[i])
	node.multimesh = mm


func update_lighting(sun_dir: Vector3, sun_col: Color, sun_energy: float, night_factor: float = 0.0, horizon_col: Color = Color(0.75, 0.72, 0.85)) -> void:
	if _gem_material != null:
		_gem_material.set_shader_parameter("sun_direction", sun_dir)
		_gem_material.set_shader_parameter("sun_color", sun_col)
		_gem_material.set_shader_parameter("sun_energy", sun_energy)
		_gem_material.set_shader_parameter("night_factor", night_factor)
		_gem_material.set_shader_parameter("sky_horizon_color", horizon_col)


func hit_in_sphere(center: Vector3, radius: float) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var hide_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(0.0, -9999.0, 0.0))

	if _crystal_mm != null and _crystal_mm.multimesh != null:
		for i in range(_crystal_items.size()):
			var item: Dictionary = _crystal_items[i]
			if not item["alive"]:
				continue
			var r_eff := radius + float(item["scale"]) * 0.75
			if (item["pos"] as Vector3).distance_to(center) <= r_eff:
				item["alive"] = false
				_crystal_mm.multimesh.set_instance_transform(i, hide_xf)
				hits.append(item)

	if _ore_mm != null and _ore_mm.multimesh != null:
		for i in range(_ore_items.size()):
			var item: Dictionary = _ore_items[i]
			if not item["alive"]:
				continue
			var r_eff := radius + float(item["scale"]) * 0.65
			if (item["pos"] as Vector3).distance_to(center) <= r_eff:
				item["alive"] = false
				_ore_mm.multimesh.set_instance_transform(i, hide_xf)
				hits.append(item)

	return hits
