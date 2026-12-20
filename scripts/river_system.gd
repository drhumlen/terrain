class_name RiverSystem
extends Node3D

var _material: ShaderMaterial


func _ready() -> void:
	_setup_material()


func _setup_material() -> void:
	if _material == null:
		var shader := load("res://shaders/river.gdshader") as Shader
		_material = ShaderMaterial.new()
		_material.shader = shader


func _clear() -> void:
	for child in get_children():
		child.queue_free()


func populate(terrain: TerrainGenerator) -> void:
	_setup_material()
	_clear()

	var paths: Array[PackedVector3Array] = terrain.river_paths
	for i in range(paths.size()):
		var pts: PackedVector3Array = paths[i]
		if pts.size() < 4:
			continue

		var mesh := _build_river_ribbon(pts)
		var mi := MeshInstance3D.new()
		mi.name = "River_%d" % i
		mi.mesh = mesh
		mi.material_override = _material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _build_river_ribbon(pts: PackedVector3Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var count := pts.size()
	var dist_acc := 0.0
	var prev_left := Vector3.ZERO
	var prev_right := Vector3.ZERO
	var prev_v := 0.0
	var prev_slope := 0.0

	for i in range(count):
		var p: Vector3 = pts[i]
		var t := float(i) / float(maxi(count - 1, 1))
		var half_w := lerpf(2.8, 7.6, pow(t, 0.85))

		var fwd: Vector3
		if i == 0:
			fwd = (pts[1] - p)
		elif i == count - 1:
			fwd = (p - pts[i - 1])
		else:
			fwd = (pts[i + 1] - pts[i - 1])

		var horiz_fwd := Vector3(fwd.x, 0.0, fwd.z)
		if horiz_fwd.length_squared() < 0.0001:
			horiz_fwd = Vector3.FORWARD
		horiz_fwd = horiz_fwd.normalized()

		var right := Vector3(-horiz_fwd.z, 0.0, horiz_fwd.x)
		var left_pt := p - right * half_w
		var right_pt := p + right * half_w

		var slope := 0.0
		if i > 0:
			var seg_vec := p - pts[i - 1]
			var seg_len := maxf(seg_vec.length(), 0.01)
			dist_acc += seg_len
			slope = clampf(absf(seg_vec.y) / seg_len * 3.2, 0.0, 1.0)

		if i > 0:
			var c_prev := Color(prev_slope, 0.0, 0.0, 1.0)
			var c_curr := Color(slope, 0.0, 0.0, 1.0)

			st.set_normal(Vector3.UP); st.set_color(c_prev); st.set_uv(Vector2(0.0, prev_v)); st.add_vertex(prev_left)
			st.set_normal(Vector3.UP); st.set_color(c_prev); st.set_uv(Vector2(1.0, prev_v)); st.add_vertex(prev_right)
			st.set_normal(Vector3.UP); st.set_color(c_curr); st.set_uv(Vector2(0.0, dist_acc)); st.add_vertex(left_pt)

			st.set_normal(Vector3.UP); st.set_color(c_prev); st.set_uv(Vector2(1.0, prev_v)); st.add_vertex(prev_right)
			st.set_normal(Vector3.UP); st.set_color(c_curr); st.set_uv(Vector2(1.0, dist_acc)); st.add_vertex(right_pt)
			st.set_normal(Vector3.UP); st.set_color(c_curr); st.set_uv(Vector2(0.0, dist_acc)); st.add_vertex(left_pt)

		prev_left = left_pt
		prev_right = right_pt
		prev_v = dist_acc
		prev_slope = slope

	return st.commit()


func update_lighting(sun_dir: Vector3, sun_col: Color, sun_energy: float) -> void:
	if _material != null:
		_material.set_shader_parameter("sun_direction", sun_dir)
		_material.set_shader_parameter("sun_color", sun_col)
		_material.set_shader_parameter("sun_energy", sun_energy)
