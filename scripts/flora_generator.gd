class_name FloraGenerator
extends RefCounted

enum FlowerStyle {
	DAISY,
	TULIP,
	LAVENDER_SPIKE,
	SUNBURST,
	BLUEBELL,
	POPPY,
	CLOVER_CLUSTER,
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


static func generate_flower_data(rng: RandomNumberGenerator, forced_style: int = -1, forced_petal: Color = Color(-1, 0, 0)) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var style := (rng.randi() % 7) if forced_style < 0 else (forced_style % 7)
	var stem_col := Color(0.16, 0.36, 0.13).lerp(Color(0.28, 0.46, 0.17), rng.randf())
	var leaf_col := stem_col.lerp(Color(0.24, 0.50, 0.16), 0.45)

	var palettes: Dictionary = {
		FlowerStyle.DAISY: [Color(0.99, 0.97, 0.90), Color(0.98, 0.84, 0.82), Color(0.84, 0.93, 1.0), Color(1.0, 0.94, 0.72)],
		FlowerStyle.TULIP: [Color(0.96, 0.34, 0.44), Color(0.98, 0.60, 0.22), Color(0.94, 0.42, 0.76), Color(0.99, 0.84, 0.26), Color(0.86, 0.22, 0.36)],
		FlowerStyle.LAVENDER_SPIKE: [Color(0.64, 0.40, 0.96), Color(0.44, 0.50, 0.98), Color(0.78, 0.46, 0.90), Color(0.54, 0.34, 0.86)],
		FlowerStyle.SUNBURST: [Color(1.0, 0.82, 0.16), Color(0.98, 0.56, 0.16), Color(0.96, 0.34, 0.30), Color(1.0, 0.72, 0.24)],
		FlowerStyle.BLUEBELL: [Color(0.34, 0.58, 0.98), Color(0.48, 0.46, 0.96), Color(0.66, 0.72, 1.0), Color(0.58, 0.42, 0.92)],
		FlowerStyle.POPPY: [Color(0.96, 0.22, 0.20), Color(0.98, 0.44, 0.18), Color(0.98, 0.66, 0.68), Color(0.98, 0.90, 0.76)],
		FlowerStyle.CLOVER_CLUSTER: [Color(0.96, 0.56, 0.76), Color(0.98, 0.94, 0.84), Color(0.98, 0.76, 0.32), Color(0.82, 0.52, 0.88)],
	}
	var pal: Array = palettes[style]
	var petal_col: Color = pal[rng.randi() % pal.size()] if forced_petal.r < 0.0 else forced_petal
	var center_col := Color(0.96, 0.72, 0.14)
	if style == FlowerStyle.SUNBURST:
		center_col = Color(0.30, 0.18, 0.09)
	elif style == FlowerStyle.POPPY:
		center_col = Color(0.14, 0.12, 0.14)

	var stems_in_clump := rng.randi_range(3, 6) if style != FlowerStyle.CLOVER_CLUSTER else rng.randi_range(4, 7)
	for i in range(stems_in_clump):
		var spread := rng.randf_range(0.08, 0.46)
		var az := (float(i) / float(stems_in_clump)) * TAU + rng.randf_range(-0.55, 0.55)
		var base := Vector3(cos(az) * spread * 0.48, 0.0, sin(az) * spread * 0.48)

		var size_roll := rng.randf()
		var h: float
		if style == FlowerStyle.CLOVER_CLUSTER:
			h = rng.randf_range(0.18, 0.42)
		elif size_roll < 0.26:
			h = rng.randf_range(0.26, 0.48)
		elif size_roll < 0.76:
			h = rng.randf_range(0.50, 0.86)
		else:
			h = rng.randf_range(0.90, 1.38)

		# Graceful curved 2-segment stem instead of a straight rigid stick!
		var lean_1 := Vector3(cos(az) * rng.randf_range(0.06, 0.20), 1.0, sin(az) * rng.randf_range(0.06, 0.20)).normalized()
		var mid_pt := base + lean_1 * (h * 0.54)
		var lean_2 := Vector3(cos(az) * rng.randf_range(0.12, 0.34), 1.0, sin(az) * rng.randf_range(0.12, 0.34)).normalized()
		if style == FlowerStyle.BLUEBELL:
			lean_2 = Vector3(cos(az) * 0.62, 0.78, sin(az) * 0.62).normalized()
		var top := mid_pt + lean_2 * (h * 0.46)

		var stem_r := clampf(h * 0.032, 0.015, 0.036)
		_add_prism(st, base, mid_pt, stem_r, stem_r * 0.82, 3, stem_col)
		_add_prism(st, mid_pt, top, stem_r * 0.82, stem_r * 0.58, 3, stem_col)

		# Lush pair of basal arched leaves per stem
		var leaves_n := rng.randi_range(1, 2)
		for lv in range(leaves_n):
			var l_ang := az + rng.randf_range(-1.4, 1.4) + float(lv) * 2.3
			var l_len := h * rng.randf_range(0.28, 0.46)
			var l_tip := base + Vector3(cos(l_ang) * l_len, h * rng.randf_range(0.18, 0.32), sin(l_ang) * l_len)
			var l_side := Vector3(-sin(l_ang), 0.0, cos(l_ang)) * (l_len * 0.24)
			var l_mid := base.lerp(l_tip, 0.48) + Vector3(0.0, h * 0.05, 0.0)
			st.set_color(leaf_col); st.add_vertex(base)
			st.set_color(leaf_col); st.add_vertex(l_mid - l_side)
			st.set_color(leaf_col); st.add_vertex(l_tip)
			st.set_color(leaf_col); st.add_vertex(base)
			st.set_color(leaf_col); st.add_vertex(l_tip)
			st.set_color(leaf_col); st.add_vertex(l_mid + l_side)

		# Subtle per-blossom color tinting for painterly meadow richness
		var shade := rng.randf_range(0.88, 1.14)
		var b_col := Color(clampf(petal_col.r * shade, 0.0, 1.0), clampf(petal_col.g * shade, 0.0, 1.0), clampf(petal_col.b * shade, 0.0, 1.0))

		# Sculpt distinct blossom crown per botanical style
		match style:
			FlowerStyle.DAISY:
				var r := rng.randf_range(0.15, 0.30) * clampf(h / 0.60, 0.72, 1.42)
				_add_radial_petals(st, top, r, rng.randi_range(6, 9), 0.05, b_col, center_col)
			FlowerStyle.TULIP:
				var r := rng.randf_range(0.12, 0.22) * clampf(h / 0.60, 0.72, 1.42)
				_add_cup_blossom(st, top, r, r * 1.48, 5, b_col)
			FlowerStyle.LAVENDER_SPIKE:
				var florets := rng.randi_range(5, 8)
				for f in range(florets):
					var ft := lerpf(0.42, 0.98, float(f) / float(maxi(florets - 1, 1)))
					var f_pos := base.lerp(top, ft)
					var f_r := lerpf(0.082, 0.044, ft) * clampf(h / 0.65, 0.75, 1.38)
					_add_facet_blob(st, f_pos + Vector3(sin(float(f) * 2.3) * 0.032, 0.0, cos(float(f) * 2.3) * 0.032), f_r, f_r * 1.28, b_col, 5)
			FlowerStyle.SUNBURST:
				var r := rng.randf_range(0.20, 0.36) * clampf(h / 0.66, 0.78, 1.48)
				_add_radial_petals(st, top, r, rng.randi_range(8, 11), 0.02, b_col, center_col)
			FlowerStyle.BLUEBELL:
				# Graceful hanging bell cup below arched tip
				var br := rng.randf_range(0.11, 0.19) * clampf(h / 0.62, 0.75, 1.35)
				_add_cup_blossom(st, top + Vector3(0.0, br * 0.4, 0.0), br * 0.85, -br * 1.35, 5, b_col)
			FlowerStyle.POPPY:
				# Wide lush overlapping scalloped poppy bowl
				var pr := rng.randf_range(0.19, 0.34) * clampf(h / 0.62, 0.75, 1.40)
				_add_radial_petals(st, top, pr, 5, 0.10, b_col, center_col)
			FlowerStyle.CLOVER_CLUSTER:
				# Soft dense ground-hugging pom-pom blossom mound
				var cr := rng.randf_range(0.13, 0.22)
				_add_facet_blob(st, top, cr, cr * 0.82, b_col, 6)

	st.generate_normals()
	return st.commit()


static func generate_bush_data(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Huge range: low creeping moss-shrubs (~0.6m) to grand billowing bushes (~3.4m)!
	var size_roll := rng.randf()
	var base_scale: float
	if size_roll < 0.28:
		base_scale = rng.randf_range(0.58, 0.94)
	elif size_roll < 0.76:
		base_scale = rng.randf_range(0.98, 1.72)
	else:
		base_scale = rng.randf_range(1.78, 2.85)

	var bush_palette: Array[Color] = [
		Color(0.13, 0.33, 0.14), # Deep evergreen juniper
		Color(0.19, 0.40, 0.15), # Lush meadow green
		Color(0.28, 0.45, 0.17), # Bright mossy sage
		Color(0.38, 0.42, 0.16), # Warm olive-gold
		Color(0.58, 0.30, 0.16), # Autumn rust shrub
	]
	var leaf_col: Color = bush_palette[rng.randi() % bush_palette.size()]
	var wood_col := Color(0.28, 0.20, 0.14)
	var has_berries := rng.randf() < 0.44
	var berry_palette: Array[Color] = [
		Color(0.88, 0.14, 0.18),
		Color(0.28, 0.36, 0.86),
		Color(0.96, 0.62, 0.16),
		Color(0.96, 0.56, 0.74), # Flowering berry shrub pink
	]
	var berry_col: Color = berry_palette[rng.randi() % berry_palette.size()]

	var branch_count := rng.randi_range(2, 4)
	for _br in range(branch_count):
		var a := rng.randf_range(0.0, TAU)
		var b_top := Vector3(cos(a) * 0.38 * base_scale, 0.55 * base_scale, sin(a) * 0.38 * base_scale)
		_add_prism(st, Vector3.ZERO, b_top, 0.08 * base_scale, 0.03 * base_scale, 4, wood_col)

	var lobe_count := rng.randi_range(5, 9)
	var stretch_x := rng.randf_range(0.80, 1.35)
	var stretch_z := rng.randf_range(0.80, 1.35)
	for lb in range(lobe_count):
		var la := (float(lb) / float(lobe_count)) * TAU + rng.randf_range(-0.4, 0.4)
		var dist := 0.0 if lb == 0 else rng.randf_range(0.32, 0.80) * base_scale
		var lr := rng.randf_range(0.42, 0.86) * base_scale
		var lh := lr * rng.randf_range(0.65, 1.05)
		var pos := Vector3(cos(la) * dist * stretch_x, rng.randf_range(0.28, 0.68) * base_scale, sin(la) * dist * stretch_z)
		var shade := rng.randf_range(0.82, 1.18)
		var c := Color(clampf(leaf_col.r * shade, 0.0, 1.0), clampf(leaf_col.g * shade, 0.0, 1.0), clampf(leaf_col.b * shade, 0.0, 1.0))
		_add_facet_blob(st, pos, lr, lh, c, 6)

		if has_berries and rng.randf() < 0.78:
			var berry_n := rng.randi_range(2, 5)
			for _k in range(berry_n):
				var ba := rng.randf_range(0.0, TAU)
				var bp := pos + Vector3(cos(ba) * lr * 0.82, rng.randf_range(0.05, lh * 0.65), sin(ba) * lr * 0.82)
				_add_facet_blob(st, bp, 0.08 * clampf(base_scale, 0.75, 1.45), 0.08 * clampf(base_scale, 0.75, 1.45), berry_col, 4)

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
		var pa := a - (PI / float(petals)) * 0.74
		var pb := a + (PI / float(petals)) * 0.74
		var tip := top + Vector3(cos(a) * r, lift, sin(a) * r)
		var pl := top + Vector3(cos(pa) * r * 0.44, 0.0, sin(pa) * r * 0.44)
		var pr := top + Vector3(cos(pb) * r * 0.44, 0.0, sin(pb) * r * 0.44)
		st.set_color(petal_col); st.add_vertex(top)
		st.set_color(petal_col); st.add_vertex(pl)
		st.set_color(petal_col); st.add_vertex(tip)
		st.set_color(petal_col); st.add_vertex(top)
		st.set_color(petal_col); st.add_vertex(tip)
		st.set_color(petal_col); st.add_vertex(pr)
	_add_facet_blob(st, top + Vector3(0.0, 0.02, 0.0), r * 0.28, r * 0.18, center_col, 5)


static func _add_cup_blossom(st: SurfaceTool, top: Vector3, r: float, h: float, petals: int, col: Color) -> void:
	for p in range(petals):
		var a0 := float(p) / float(petals) * TAU
		var a1 := float(p + 1) / float(petals) * TAU
		var mid_a := (a0 + a1) * 0.5
		var v0 := top + Vector3(cos(a0) * r * 0.46, 0.0, sin(a0) * r * 0.46)
		var v1 := top + Vector3(cos(a1) * r * 0.46, 0.0, sin(a1) * r * 0.46)
		var tip := top + Vector3(cos(mid_a) * r * 1.18, h, sin(mid_a) * r * 1.18)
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
