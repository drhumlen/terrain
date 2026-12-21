class_name CoralSystem
extends Node3D

@export var coral_count: int = 540

var _staghorn_mm: MultiMeshInstance3D
var _cluster_mm: MultiMeshInstance3D
var _staghorn_mesh: ArrayMesh
var _cluster_mesh: ArrayMesh
var _coral_material: ShaderMaterial
var _reef_lights: Array[OmniLight3D] = []
var _current_glow: float = 0.75


func _ready() -> void:
	_setup_resources()


func _setup_resources() -> void:
	if _staghorn_mesh == null:
		_staghorn_mesh = _create_staghorn_mesh()
	if _cluster_mesh == null:
		_cluster_mesh = _create_tube_cluster_mesh()
	if _coral_material == null:
		var shader := load("res://shaders/glowing_coral.gdshader") as Shader
		_coral_material = ShaderMaterial.new()
		_coral_material.shader = shader
		_coral_material.set_shader_parameter("glow_factor", _current_glow)

	if _staghorn_mm == null:
		_staghorn_mm = MultiMeshInstance3D.new()
		_staghorn_mm.name = "StaghornCorals"
		_staghorn_mm.material_override = _coral_material
		_staghorn_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_staghorn_mm)

	if _cluster_mm == null:
		_cluster_mm = MultiMeshInstance3D.new()
		_cluster_mm.name = "TubeCorals"
		_cluster_mm.material_override = _coral_material
		_cluster_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_cluster_mm)


func _create_staghorn_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Add a central stem plus 5 angled branching antlers
	var branches := [
		{"origin": Vector3(0.0, 0.0, 0.0), "dir": Vector3(0.0, 1.0, 0.0), "len": 0.95, "r0": 0.11, "r1": 0.055},
		{"origin": Vector3(0.0, 0.35, 0.0), "dir": Vector3(0.55, 0.82, 0.15).normalized(), "len": 0.72, "r0": 0.075, "r1": 0.032},
		{"origin": Vector3(0.0, 0.42, 0.0), "dir": Vector3(-0.52, 0.78, 0.32).normalized(), "len": 0.68, "r0": 0.072, "r1": 0.030},
		{"origin": Vector3(0.0, 0.38, 0.0), "dir": Vector3(-0.18, 0.80, -0.58).normalized(), "len": 0.65, "r0": 0.068, "r1": 0.028},
		{"origin": Vector3(0.26, 0.72, 0.07), "dir": Vector3(0.32, 0.92, -0.22).normalized(), "len": 0.45, "r0": 0.048, "r1": 0.022},
		{"origin": Vector3(-0.24, 0.75, 0.15), "dir": Vector3(-0.25, 0.94, 0.24).normalized(), "len": 0.42, "r0": 0.045, "r1": 0.020},
	]
	for b in branches:
		_add_branch_prism(st, b["origin"], b["dir"], float(b["len"]), float(b["r0"]), float(b["r1"]), 5)

	st.generate_normals()
	return st.commit()


func _create_tube_cluster_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var tubes := [
		{"origin": Vector3(0.0, 0.0, 0.0), "dir": Vector3(0.0, 1.0, 0.0), "len": 0.78, "r0": 0.16, "r1": 0.20},
		{"origin": Vector3(0.22, 0.0, 0.08), "dir": Vector3(0.22, 0.96, 0.08).normalized(), "len": 0.56, "r0": 0.12, "r1": 0.15},
		{"origin": Vector3(-0.20, 0.0, 0.14), "dir": Vector3(-0.24, 0.95, 0.18).normalized(), "len": 0.62, "r0": 0.13, "r1": 0.16},
		{"origin": Vector3(-0.08, 0.0, -0.22), "dir": Vector3(-0.10, 0.96, -0.26).normalized(), "len": 0.48, "r0": 0.11, "r1": 0.14},
		{"origin": Vector3(0.14, 0.0, -0.18), "dir": Vector3(0.18, 0.96, -0.20).normalized(), "len": 0.42, "r0": 0.10, "r1": 0.13},
	]
	for t in tubes:
		_add_branch_prism(st, t["origin"], t["dir"], float(t["len"]), float(t["r0"]), float(t["r1"]), 6)

	st.generate_normals()
	return st.commit()


func _add_branch_prism(st: SurfaceTool, origin: Vector3, dir: Vector3, length: float, r0: float, r1: float, sides: int) -> void:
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
		# Cap top cleanly so glowing coral tips read brightly from above water
		st.add_vertex(top); st.add_vertex(p3); st.add_vertex(p2)


func _clear_lights() -> void:
	for l in _reef_lights:
		if is_instance_valid(l):
			l.queue_free()
	_reef_lights.clear()


func populate(terrain: TerrainGenerator) -> void:
	_setup_resources()
	_clear_lights()

	var rng := RandomNumberGenerator.new()
	rng.seed = terrain.noise_seed * 6133 + 773

	var half_w := terrain.get_half_width() * 0.88
	var half_l := terrain.get_half_length() * 0.90
	var water_y := terrain.water_level

	var palette: Array[Color] = [
		Color(0.12, 0.96, 0.88), # Bioluminescent aqua cyan
		Color(1.0, 0.32, 0.62),  # Glowing coral pink
		Color(0.68, 0.28, 1.0),  # Deep violet-magenta
		Color(0.18, 0.98, 0.56), # Seafoam emerald
		Color(1.0, 0.66, 0.22),  # Warm amber reef glow
	]

	var stag_xforms: Array[Transform3D] = []
	var stag_customs: Array[Color] = []
	var clus_xforms: Array[Transform3D] = []
	var clus_customs: Array[Color] = []

	var attempts := 0
	var max_attempts := coral_count * 24

	while (stag_xforms.size() + clus_xforms.size()) < coral_count and attempts < max_attempts:
		attempts += 1
		var wx := rng.randf_range(-half_w, half_w)
		var wz := rng.randf_range(-half_l, half_l)
		var wy := terrain.get_height_at(wx, wz)

		var depth := water_y - wy
		# Place strictly on submerged lake & pond beds visible through refractive water!
		if depth < 0.75 or depth > 11.5:
			continue

		var normal := terrain.get_normal_at(wx, wz)
		if normal.y < 0.70:
			continue

		var s := rng.randf_range(0.72, 1.75)
		var yaw := rng.randf_range(0.0, TAU)
		var up_dir := Vector3.UP.lerp(normal, 0.35).normalized()
		var align_q := Quaternion(Vector3.UP, up_dir)
		var basis := (Basis(align_q) * Basis(Vector3.UP, yaw)).scaled(Vector3(s, s * rng.randf_range(0.85, 1.35), s))
		var xform := Transform3D(basis, Vector3(wx, wy - 0.08, wz))

		var col: Color = palette[rng.randi() % palette.size()]
		var custom := Color(col.r, col.g, col.b, rng.randf())

		if rng.randf() < 0.55:
			stag_xforms.append(xform)
			stag_customs.append(custom)
		else:
			clus_xforms.append(xform)
			clus_customs.append(custom)

		# Add a few soft underwater bioluminescent glow pools in shallow coves
		if _reef_lights.size() < 8 and depth < 5.5 and Vector2(wx, wz).length() < 190.0:
			var rl := OmniLight3D.new()
			rl.light_color = col
			rl.omni_range = 14.0
			rl.omni_attenuation = 1.65
			rl.light_energy = 0.2 + _current_glow * 1.4
			rl.shadow_enabled = false
			rl.position = Vector3(wx, wy + 1.2, wz)
			add_child(rl)
			_reef_lights.append(rl)

	_assign_mm(_staghorn_mm, _staghorn_mesh, stag_xforms, stag_customs)
	_assign_mm(_cluster_mm, _cluster_mesh, clus_xforms, clus_customs)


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


func set_glow_factor(factor: float) -> void:
	_current_glow = clampf(factor, 0.0, 1.3)
	if _coral_material != null:
		_coral_material.set_shader_parameter("glow_factor", _current_glow)
	for l in _reef_lights:
		if is_instance_valid(l):
			l.light_energy = 0.2 + _current_glow * 1.4
