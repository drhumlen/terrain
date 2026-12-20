class_name FloraGenerator
extends RefCounted

enum FlowerStyle {
	DAISY,
	TULIP,
	LAVENDER_SPIKE,
	SUNBURST,
}


static func append_mesh_to_st(st: SurfaceTool, mesh: ArrayMesh, xform: Transform3D) -> void:
	if mesh == null or mesh.get_surface_count() == 0:
		return
	var arr := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var has_colors := arr[Mesh.ARRAY_COLOR] != null
	var colors: PackedColorArray = arr[Mesh.ARRAY_COLOR] if has_colors else PackedColorArray()
	var basis := xform.basis

	for i in range(verts.size()):
		if has_colors:
			st.set_color(colors[i])
		if i < norms.size():
			st.set_normal((basis * norms[i]).normalized())
		st.add_vertex(xform * verts[i])


static func generate_flower_data(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Huge variety of flower styles & heights: tiny creeping blossoms to tall meadow stalks!
	var style := rng.randi() % 4
	var stem_col := Color(0.18, 0.38, 0.14).lerp(Color(0.28, 0.44, 0.18), rng.randf())

	var palettes: Dictionary = {
		FlowerStyle.DAISY: [Color(0.98, 0.96, 0.88), Color(0.98, 0.84, 0.78), Color(0.84, 0.92, 1.0)],
		FlowerStyle.TULIP: [Color(0.96, 0.38, 0.44), Color(0.98, 0.62, 0.24), Color(0.94, 0.46, 0.76), Color(0.98, 0.86, 0.28)],
		FlowerStyle.LAVENDER_SPIKE: [Color(0.66, 0.42, 0.94), Color(0.46, 0.52, 0.96), Color(0.78, 0.48, 0.88)],
		FlowerStyle.SUNBURST: [Color(1.0, 0.82, 0.18), Color(0.98, 0.58, 0.18), Color(0.96, 0.36, 0.34)],
	}
	var pal: Array = palettes[style]
	var petal_col: Color = pal[rng.randi() % pal.size()]
	var center_col := Color(0.96, 0.72, 0.14) if style != FlowerStyle.SUNBURST else Color(0.32, 0.20, 0.10)

	var stems_in_clump := rng.randi_range(2, 5)
	for i in range(stems_in_clump):
		var spread := rng.randf_range(0.06, 0.38)
		var az := rng.randf_range(0.0, TAU)
		var base := Vector3(cos(az) * spread * 0.45, 0.0, sin(az) * spread * 0.45)

		var size_roll := rng.randf()
		var h: float
		if size_roll < 0.30:
			h = rng.randf_range(0.24, 0.44) # Tiny low wildflower
		elif size_roll < 0.80:
			h = rng.randf_range(0.46, 0.78) # Standard meadow bloom
		else:
			h = rng.randf_range(0.82, 1.24) # Tall dramatic stalk!

		var lean_dir := Vector3(cos(az) * rng.randf_range(0.08, 0.26), 1.0, sin(az) * rng.randf_range(0.08, 0.26)).normalized()
		var top := base + lean_dir * h
		var stem_r := clampf(h * 0.032, 0.016, 0.035)
		_add_prism(st, base, top, stem_r, stem_r * 0.65, 3, stem_col)

		# Small basal leaf blades
		if rng.randf() < 0.75:
			var l_ang := az + rng.randf_range(-1.2, 1.2)
			var l_tip := base + Vector3(cos(l_ang) * h * 0.32, h * 0.22, sin(l_ang) * h * 0.32)
			var l_side := Vector3(-sin(l_ang), 0.0, cos(l_ang)) * (h * 0.09)
			var l_mid := base.lerp(l_tip, 0.48) + Vector3(0.0, h * 0.04, 0.0)
			st.set_color(stem_col); st.add_vertex(base)
			st.set_color(stem_col); st.add_vertex(l_mid - l_side)
			st.set_color(stem_col); st.add_vertex(l_tip)
			st.set_color(stem_col); st.add_vertex(base)
			st.set_color(stem_col); st.add_vertex(l_tip)
			st.set_color(stem_col); st.add_vertex(l_mid + l_side)

		# Sculpt distinct blossom crown per botanical style
		match style:
			FlowerStyle.DAISY:
				var r := rng.randf_range(0.14, 0.28) * clampf(h / 0.58, 0.7, 1.4)
				_add_radial_petals(st, top, r, rng.randi_range(5, 8), 0.05, petal_col, center_col)
			FlowerStyle.TULIP:
				var r := rng.randf_range(0.11, 0.20) * clampf(h / 0.58, 0.7, 1.4)
				_add_cup_blossom(st, top, r, r * 1.45, 5, petal_col)
			FlowerStyle.LAVENDER_SPIKE:
				var florets := rng.randi_range(4, 7)
				for f in range(florets):
					var ft := lerpf(0.46, 0.98, float(f) / float(maxi(florets - 1, 1)))
					var f_pos := base.lerp(top, ft)
					var f_r := lerpf(0.075, 0.042, ft) * clampf(h / 0.65, 0.75, 1.35)
					_add_facet_blob(st, f_pos + Vector3(sin(float(f) * 2.3) * 0.03, 0.0, cos(float(f) * 2.3) * 0.03), f_r, f_r * 1.25, petal_col, 5)
			FlowerStyle.SUNBURST:
				var r := rng.randf_range(0.19, 0.34) * clampf(h / 0.65, 0.75, 1.45)
				_add_radial_petals(st, top, r, rng.randi_range(7, 10), 0.02, petal_col, center_col)

	st.generate_normals()
	return st.commit()


static func generate_bush_data(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Huge range: low creeping moss-shrubs (~0.6m) to grand billowing bushes (~3.2m)!
	var size_roll := rng.randf()
	var base_scale: float
	if size_roll < 0.30:
		base_scale = rng.randf_range(0.58, 0.92) # Low compact ground shrub
	elif size_roll < 0.78:
		base_scale = rng.randf_range(0.95, 1.65) # Medium rounded bush
	else:
		base_scale = rng.randf_range(1.70, 2.65) # Large wild thicket!

	var bush_palette: Array[Color] = [
		Color(0.14, 0.32, 0.14), # Deep evergreen juniper
		Color(0.20, 0.38, 0.15), # Lush meadow green
		Color(0.28, 0.42, 0.17), # Bright mossy sage
		Color(0.36, 0.38, 0.16), # Warm olive-gold
		Color(0.56, 0.30, 0.16), # Autumn rust shrub
	]
	var leaf_col: Color = bush_palette[rng.randi() % bush_palette.size()]
	var wood_col := Color(0.28, 0.20, 0.14)
	var has_berries := rng.randf() < 0.38
	var berry_palette: Array[Color] = [
		Color(0.88, 0.14, 0.18), # Holly crimson
		Color(0.28, 0.36, 0.86), # Wild blueberry
		Color(0.96, 0.62, 0.16), # Golden rosehip
	]
	var berry_col: Color = berry_palette[rng.randi() % berry_palette.size()]

	# Subtle gnarled inner wooden branches peeking from base
	var branch_count := rng.randi_range(2, 4)
	for br in range(branch_count):
		var a := rng.randf_range(0.0, TAU)
		var b_top := Vector3(cos(a) * 0.38 * base_scale, 0.55 * base_scale, sin(a) * 0.38 * base_scale)
		_add_prism(st, Vector3.ZERO, b_top, 0.08 * base_scale, 0.03 * base_scale, 4, wood_col)

	# 4 to 8 irregular organic foliage lobes for completely unique bush silhouettes
	var lobe_count := rng.randi_range(4, 8)
	var stretch_x := rng.randf_range(0.80, 1.32)
	var stretch_z := rng.randf_range(0.80, 1.32)
	for lb in range(lobe_count):
		var la := (float(lb) / float(lobe_count)) * TAU + rng.randf_range(-0.4, 0.4)
		var dist := 0.0 if lb == 0 else rng.randf_range(0.32, 0.78) * base_scale
		var lr := rng.randf_range(0.42, 0.84) * base_scale
		var lh := lr * rng.randf_range(0.65, 1.05)
		var pos := Vector3(cos(la) * dist * stretch_x, rng.randf_range(0.28, 0.66) * base_scale, sin(la) * dist * stretch_z)
		var shade := rng.randf_range(0.82, 1.18)
		var c := Color(clampf(leaf_col.r * shade, 0.0, 1.0), clampf(leaf_col.g * shade, 0.0, 1.0), clampf(leaf_col.b * shade, 0.0, 1.0))
		_add_facet_blob(st, pos, lr, lh, c, 6)

		# Optional tiny colorful wild berries dotted on the outer lobes!
		if has_berries and rng.randf() < 0.72:
			var berry_n := rng.randi_range(2, 4)
			for _k in range(berry_n):
				var ba := rng.randf_range(0.0, TAU)
				var bp := pos + Vector3(cos(ba) * lr * 0.82, rng.randf_range(0.05, lh * 0.65), sin(ba) * lr * 0.82)
				_add_facet_blob(st, bp, 0.075 * clampf(base_scale, 0.75, 1.45), 0.075 * clampf(base_scale, 0.75, 1.45), berry_col, 4)

	st.generate_normals()
	return st.commit()


static func _add_prism(st: SurfaceTool, p0_c: Vector3, p1_c: Vector3, r0: float, r1: float, sides: int, col: Color) -> void:
	var dir := p1_c - p0_c
	if dir.length_squared() < 0.0001:
		return
	var up := dir.normalized()
	var ref := Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.85 else Vector3.FORWARD
	var t := up.cross(ref).normalized()
	var b := up.cross(t).normalized()
	for s in range(sides):
		var a0 := float(s) / float(sides) * TAU
		var a1 := float(s + 1) / float(sides) * TAU
		var d0 := t * cos(a0) + b * sin(a0)
		var d1 := t * cos(a1) + b * sin(a1)
		var v0 := p0_c + d0 * r0
		var v1 := p0_c + d1 * r0
		var v2 := p1_c + d0 * r1
		var v3 := p1_c + d1 * r1
		st.set_color(col); st.add_vertex(v0); st.set_color(col); st.add_vertex(v2); st.set_color(col); st.add_vertex(v1)
		st.set_color(col); st.add_vertex(v1); st.set_color(col); st.add_vertex(v2); st.set_color(col); st.add_vertex(v3)


static func _add_radial_petals(st: SurfaceTool, top: Vector3, r: float, petals: int, lift: float, petal_col: Color, center_col: Color) -> void:
	for p in range(petals):
		var a := float(p) / float(petals) * TAU
		var pa := a - (PI / float(petals)) * 0.72
		var pb := a + (PI / float(petals)) * 0.72
		var tip := top + Vector3(cos(a) * r, lift, sin(a) * r)
		var pl := top + Vector3(cos(pa) * r * 0.42, 0.0, sin(pa) * r * 0.42)
		var pr := top + Vector3(cos(pb) * r * 0.42, 0.0, sin(pb) * r * 0.42)
		st.set_color(petal_col); st.add_vertex(top)
		st.set_color(petal_col); st.add_vertex(pl)
		st.set_color(petal_col); st.add_vertex(tip)
		st.set_color(petal_col); st.add_vertex(top)
		st.set_color(petal_col); st.add_vertex(tip)
		st.set_color(petal_col); st.add_vertex(pr)
	# Warm center disc
	_add_facet_blob(st, top + Vector3(0.0, 0.02, 0.0), r * 0.28, r * 0.18, center_col, 5)


static func _add_cup_blossom(st: SurfaceTool, top: Vector3, r: float, h: float, petals: int, col: Color) -> void:
	for p in range(petals):
		var a0 := float(p) / float(petals) * TAU
		var a1 := float(p + 1) / float(petals) * TAU
		var mid_a := (a0 + a1) * 0.5
		var v0 := top + Vector3(cos(a0) * r * 0.45, 0.0, sin(a0) * r * 0.45)
		var v1 := top + Vector3(cos(a1) * r * 0.45, 0.0, sin(a1) * r * 0.45)
		var tip := top + Vector3(cos(mid_a) * r * 1.15, h, sin(mid_a) * r * 1.15)
		st.set_color(col); st.add_vertex(top)
		st.set_color(col); st.add_vertex(v0)
		st.set_color(col); st.add_vertex(tip)
		st.set_color(col); st.add_vertex(top)
		st.set_color(col); st.add_vertex(tip)
		st.set_color(col); st.add_vertex(v1)


static func _add_facet_blob(st: SurfaceTool, center: Vector3, r: float, h: float, col: Color, segs: int) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = r
	sphere.height = h * 2.0
	sphere.radial_segments = segs
	sphere.rings = 2 if segs <= 4 else 3
	var tmp := SurfaceTool.new()
	tmp.create_from(sphere, 0)
	var arr := tmp.commit_to_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idxs: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for k in range(0, idxs.size(), 3):
		for j in range(3):
			st.set_color(col)
			st.add_vertex(center + verts[idxs[k + j]])
