class_name TreeGenerator
extends RefCounted

enum TreeType {
	PINE,
	BROADLEAF,
	SAKURA_DEAD,
}


static func generate_tree_data(rng: RandomNumberGenerator, tree_type: int, params: Dictionary = {}) -> Dictionary:
	var wood_st := SurfaceTool.new()
	wood_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var foliage_st := SurfaceTool.new()
	foliage_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var snow_st := SurfaceTool.new()
	snow_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var light_points: Array[Vector3] = []
	var ornament_points: Array[Vector3] = []
	var icicle_points: Array[Vector3] = []
	var tinsel_points: Array[Vector3] = []
	var top_pos := Vector3.ZERO
	var total_h := 8.0

	match tree_type:
		TreeType.PINE:
			var res := _build_pine(rng, wood_st, foliage_st, snow_st, light_points, ornament_points, icicle_points, tinsel_points, params)
			top_pos = res["top_pos"]
			total_h = res["height"]
		TreeType.BROADLEAF:
			var res := _build_broadleaf(rng, wood_st, foliage_st, snow_st, params)
			top_pos = res["top_pos"]
			total_h = res["height"]
		_:
			var res := _build_sakura_dead(rng, wood_st, foliage_st, params)
			top_pos = res["top_pos"]
			total_h = res["height"]

	wood_st.generate_normals()
	foliage_st.generate_normals()
	snow_st.generate_normals()

	var wood_mesh := wood_st.commit()
	var foliage_mesh := foliage_st.commit()
	var snow_mesh := snow_st.commit()

	return {
		"wood_mesh": wood_mesh if wood_mesh.get_surface_count() > 0 else null,
		"foliage_mesh": foliage_mesh if foliage_mesh.get_surface_count() > 0 else null,
		"snow_mesh": snow_mesh if snow_mesh.get_surface_count() > 0 else null,
		"top_pos": top_pos,
		"light_points": light_points,
		"ornament_points": ornament_points,
		"icicle_points": icicle_points,
		"tinsel_points": tinsel_points,
		"height": total_h,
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


static func _build_pine(
	rng: RandomNumberGenerator,
	wood_st: SurfaceTool,
	foliage_st: SurfaceTool,
	snow_st: SurfaceTool,
	light_points: Array[Vector3],
	ornament_points: Array[Vector3],
	icicle_points: Array[Vector3],
	tinsel_points: Array[Vector3],
	params: Dictionary
) -> Dictionary:
	var has_snow: bool = params.get("has_snow", false)
	var is_christmas: bool = params.get("is_christmas", false)
	var is_frosted: bool = params.get("is_frosted", false)
	var festive: float = clampf(float(params.get("festive_level", 0.55)), 0.0, 1.0)

	# Huge natural variety: short alpine dwarf pines to towering old-growth firs!
	var size_roll := rng.randf()
	var height: float
	var base_r: float
	if size_roll < 0.24:
		height = rng.randf_range(5.2, 8.6)
		base_r = rng.randf_range(0.24, 0.36)
	elif size_roll < 0.78:
		height = rng.randf_range(8.8, 15.8)
		base_r = rng.randf_range(0.36, 0.56)
	else:
		height = rng.randf_range(16.2, 26.5)
		base_r = rng.randf_range(0.56, 0.88)

	var bark_col: Color = params.get("bark_color", Color(0.27, 0.19, 0.14))
	var pine_palette: Array[Color] = [
		Color(0.09, 0.22, 0.12), # Deep alpine spruce
		Color(0.12, 0.27, 0.13), # Classic emerald fir
		Color(0.14, 0.26, 0.16), # Blue-green mountain pine
		Color(0.11, 0.24, 0.10), # Dark cedar green
		Color(0.28, 0.42, 0.46), # Blue-silver alpine spruce
	]
	var frosted_palette: Array[Color] = [
		Color(0.86, 0.91, 0.97), # Crisp frosted white pine
		Color(0.92, 0.95, 1.0),  # Snow-flocked ivory fir
		Color(0.76, 0.85, 0.94), # Pale winter-mist spruce
		Color(0.82, 0.88, 0.95), # Silver frost evergreen
	]
	var needle_base: Color = frosted_palette[rng.randi() % frosted_palette.size()] if is_frosted else pine_palette[rng.randi() % pine_palette.size()]
	var snow_col := Color(0.95, 0.97, 1.0) if is_frosted else Color(0.93, 0.96, 1.0)

	# Build subtly curved segmented trunk
	var segs := rng.randi_range(4, 6)
	var seg_len := height / float(segs)
	var cur_pos := Vector3.ZERO
	var cur_dir := Vector3(rng.randf_range(-0.07, 0.07), 1.0, rng.randf_range(-0.07, 0.07)).normalized()
	var cur_r := base_r

	var trunk_pts: Array[Vector3] = [cur_pos]
	for s in range(segs):
		var next_r := maxf(cur_r * rng.randf_range(0.70, 0.82), 0.045)
		var next_pos := cur_pos + cur_dir * seg_len
		_add_branch(wood_st, cur_pos, cur_dir, seg_len, cur_r, next_r, 6 if s == 0 else 5, bark_col)
		cur_pos = next_pos
		cur_r = next_r
		cur_dir = (cur_dir + Vector3(rng.randf_range(-0.06, 0.06), 0.08, rng.randf_range(-0.06, 0.06))).normalized()
		trunk_pts.append(cur_pos)

	# Build varied tiered branch whorls along the upper 78% of the trunk
	var crown_start := rng.randf_range(0.16, 0.28)
	var whorl_count := rng.randi_range(5, 9) if height > 12.0 else rng.randi_range(4, 6)
	var width_scale := rng.randf_range(0.24, 0.36) * height

	for w in range(whorl_count):
		var wt := float(w) / float(maxi(whorl_count - 1, 1))
		var h_frac := lerpf(crown_start, 0.92, wt)
		var origin := _interp_polyline(trunk_pts, h_frac)
		var whorl_r := lerpf(width_scale, width_scale * 0.16, pow(wt, 0.92)) * rng.randf_range(0.86, 1.15)
		var branches_in_whorl := rng.randi_range(5, 7) if wt < 0.65 else rng.randi_range(4, 5)
		var phase_a := rng.randf_range(0.0, TAU)

		# Subtle organic droop on lower pine boughs, upward tilt near apex
		var droop_y := lerpf(-0.24, 0.28, wt)

		for b in range(branches_in_whorl):
			var az := phase_a + (float(b) / float(branches_in_whorl)) * TAU + rng.randf_range(-0.22, 0.22)
			var b_len := whorl_r * rng.randf_range(0.82, 1.18)
			var b_dir := Vector3(cos(az), droop_y + rng.randf_range(-0.10, 0.10), sin(az)).normalized()
			var b_r0 := maxf(lerpf(base_r * 0.28, 0.04, wt), 0.03)
			_add_branch(wood_st, origin, b_dir, b_len * 0.85, b_r0, 0.025, 4, bark_col)

			# Layered pine needle fan/bough along branch length
			var mid_pt := origin + b_dir * (b_len * 0.52)
			var tip_pt := origin + b_dir * b_len
			var fan_w := lerpf(1.35, 0.52, wt) * clampf(height / 11.0, 0.65, 1.65)
			var fan_h := lerpf(0.85, 0.42, wt) * clampf(height / 11.0, 0.65, 1.65)
			_add_needle_bough(foliage_st, origin.lerp(tip_pt, 0.22), tip_pt, fan_w, fan_h, needle_base, rng)

			if has_snow or is_frosted:
				var snow_w := fan_w * (1.02 if is_frosted else 0.88)
				var snow_h := fan_h * (0.48 if is_frosted else 0.36)
				_add_snow_bough(snow_st, origin.lerp(tip_pt, 0.22 if is_frosted else 0.28), tip_pt + Vector3(0.0, 0.08, 0.0), snow_w, snow_h, snow_col)

			if is_christmas:
				# Richer twinkling light placement scaling up dramatically moving north!
				if rng.randf() < lerpf(0.68, 1.0, festive):
					light_points.append(tip_pt + Vector3(0.0, 0.08, 0.0))
				if rng.randf() < lerpf(0.28, 0.94, festive):
					light_points.append(origin.lerp(tip_pt, rng.randf_range(0.55, 0.84)) + Vector3(0.0, 0.12, 0.0))
				if festive > 0.55 and rng.randf() < (festive - 0.45) * 1.15:
					light_points.append(origin.lerp(tip_pt, rng.randf_range(0.32, 0.58)) + Vector3(0.0, 0.10, 0.0))
				# Varied hanging baubles nestled beneath branches
				if rng.randf() < lerpf(0.40, 0.98, festive):
					ornament_points.append(mid_pt + Vector3(0.0, -0.22, 0.0))
				if wt < 0.78 and rng.randf() < lerpf(0.18, 0.86, festive):
					ornament_points.append(origin.lerp(tip_pt, 0.82) + Vector3(0.0, -0.24, 0.0))
				if festive > 0.65 and wt < 0.62 and rng.randf() < 0.65:
					ornament_points.append(origin.lerp(tip_pt, 0.40) + Vector3(0.0, -0.26, 0.0))
				# Delicate hanging sparkling icicles / crystal drops on outer tips
				if rng.randf() < lerpf(0.25, 0.88, festive):
					icicle_points.append(tip_pt + Vector3(0.0, -0.20, 0.0))

	# Sweeping spiral fairy-light & glittering tinsel garland (doubles into criss-cross garlands up north!)
	if is_christmas:
		var garland_layers := 2 if festive > 0.72 else 1
		var spiral_base_a := rng.randf_range(0.0, TAU)
		for gl in range(garland_layers):
			var dir_sign := 1.0 if gl == 0 else -1.0
			var spiral_turns := rng.randf_range(2.2, 3.2) + festive * 2.2
			var garland_steps := int(lerpf(18.0, 52.0, festive))
			var spiral_start_a := spiral_base_a + float(gl) * PI
			for gs in range(garland_steps):
				var gt := float(gs) / float(maxi(garland_steps - 1, 1))
				var h_f := lerpf(crown_start + 0.05, 0.91, gt)
				var center_p := _interp_polyline(trunk_pts, h_f)
				var r_g := lerpf(width_scale * (0.98 + float(gl) * 0.04), width_scale * 0.22, pow(gt, 0.92))
				var ang := spiral_start_a + dir_sign * gt * spiral_turns * TAU
				var swag := sin(gt * spiral_turns * 6.0) * 0.22 * (1.0 - gt * 0.45)
				var pt := center_p + Vector3(cos(ang) * r_g, -swag, sin(ang) * r_g)
				tinsel_points.append(pt)
				if gs % 2 == 0 and rng.randf() < lerpf(0.50, 0.95, festive):
					light_points.append(pt + Vector3(0.0, 0.05, 0.0))

	# Pointed upper conifer apex tuft
	var apex_base := cur_pos - Vector3(0.0, height * 0.08, 0.0)
	var apex_tip := cur_pos + Vector3(0.0, height * 0.09, 0.0)
	_add_cone_cluster(foliage_st, apex_base, apex_tip, clampf(height * 0.08, 0.48, 1.45), 6, needle_base, rng)
	if has_snow or is_frosted:
		_add_cone_cluster(snow_st, apex_base + Vector3(0.0, height * (0.01 if is_frosted else 0.03), 0.0), apex_tip + Vector3(0.0, 0.07, 0.0), clampf(height * (0.078 if is_frosted else 0.068), 0.42, 1.32), 6, snow_col, rng)

	return {"top_pos": apex_tip + Vector3(0.0, 0.28, 0.0), "height": height}


static func _build_broadleaf(
	rng: RandomNumberGenerator,
	wood_st: SurfaceTool,
	foliage_st: SurfaceTool,
	snow_st: SurfaceTool,
	params: Dictionary
) -> Dictionary:
	var has_snow: bool = params.get("has_snow", false)

	# Varied broadleaf heights: compact young saplings to grand spreading oaks & maples
	var size_roll := rng.randf()
	var height: float
	var base_r: float
	if size_roll < 0.25:
		height = rng.randf_range(4.8, 7.6)
		base_r = rng.randf_range(0.24, 0.36)
	elif size_roll < 0.78:
		height = rng.randf_range(8.0, 13.8)
		base_r = rng.randf_range(0.38, 0.62)
	else:
		height = rng.randf_range(14.5, 22.0)
		base_r = rng.randf_range(0.62, 0.96)

	var season: float = clampf(float(params.get("season_t", 0.0)), 0.0, 1.0)
	var is_spring: bool = bool(params.get("is_spring", false))
	var is_birch := rng.randf() < 0.28
	var bark_col := Color(0.76, 0.74, 0.70) if is_birch else Color(0.30, 0.22, 0.16)

	var green_pal: Array[Color] = [
		Color(0.16, 0.39, 0.13), # Lush summer oak
		Color(0.22, 0.45, 0.15), # Vibrant spring leaf
		Color(0.28, 0.48, 0.17), # Bright mossy green
	]
	var spring_pal: Array[Color] = [
		Color(0.32, 0.58, 0.18), # Tender bright spring green
		Color(0.44, 0.66, 0.20), # Fresh lime-leaf sprout
		Color(0.98, 0.72, 0.82), # Delicate pink blossom crown
		Color(0.96, 0.93, 0.86), # Creamy white apple blossom
	]
	var autumn_pal: Array[Color] = [
		Color(0.92, 0.68, 0.16), # Glowing golden birch
		Color(0.90, 0.42, 0.14), # Fiery burnt orange
		Color(0.80, 0.20, 0.18), # Deep crimson maple
		Color(0.88, 0.56, 0.16), # Warm amber honey
	]
	var late_autumn_pal: Array[Color] = [
		Color(0.84, 0.54, 0.16), # Cozy glowing honey-gold
		Color(0.82, 0.36, 0.14), # Warm autumn copper
		Color(0.76, 0.28, 0.16), # Rich storybook rust-crimson
	]
	var leaf_col: Color
	if is_spring:
		if season > 0.48:
			leaf_col = spring_pal[rng.randi() % 2] if rng.randf() < 0.68 else spring_pal[2 + (rng.randi() % 2)]
		elif season > 0.20:
			leaf_col = spring_pal[rng.randi() % spring_pal.size()]
		else:
			leaf_col = green_pal[rng.randi() % green_pal.size()] if rng.randf() < 0.65 else spring_pal[rng.randi() % 2]
	elif season < 0.18:
		leaf_col = green_pal[rng.randi() % green_pal.size()]
	elif season < 0.25:
		# Smoothly turning from green into crisp bursts of gold & amber
		leaf_col = green_pal[rng.randi() % green_pal.size()] if rng.randf() > (season - 0.18) / 0.07 else autumn_pal[rng.randi() % autumn_pal.size()]
	elif season < 0.36:
		leaf_col = autumn_pal[0] if is_birch else autumn_pal[rng.randi() % autumn_pal.size()]
	else:
		leaf_col = late_autumn_pal[rng.randi() % late_autumn_pal.size()]
	var snow_col := Color(0.92, 0.95, 1.0)

	# Slightly curved main trunk
	var segs := rng.randi_range(2, 3)
	var trunk_h := height * rng.randf_range(0.42, 0.56)
	var seg_len := trunk_h / float(segs)
	var cur_pos := Vector3.ZERO
	var cur_dir := Vector3(rng.randf_range(-0.12, 0.12), 1.0, rng.randf_range(-0.12, 0.12)).normalized()
	var cur_r := base_r

	for s in range(segs):
		var next_r := cur_r * rng.randf_range(0.72, 0.84)
		var next_pos := cur_pos + cur_dir * seg_len
		_add_branch(wood_st, cur_pos, cur_dir, seg_len, cur_r, next_r, 6 if s == 0 else 5, bark_col)
		cur_pos = next_pos
		cur_r = next_r
		cur_dir = (cur_dir + Vector3(rng.randf_range(-0.18, 0.18), 0.12, rng.randf_range(-0.18, 0.18))).normalized()

	# Spreading crown forks & recursive leaf puffs
	var max_top_y := cur_pos.y
	var bough_count := rng.randi_range(3, 5)
	for b in range(bough_count):
		var az := (float(b) / float(bough_count)) * TAU + rng.randf_range(-0.35, 0.35)
		var pitch := rng.randf_range(0.42, 0.82)
		var b_dir := Vector3(cos(az) * sin(pitch), cos(pitch), sin(az) * sin(pitch)).normalized()
		var b_len := height * rng.randf_range(0.28, 0.44)
		var b_r0 := cur_r * rng.randf_range(0.52, 0.72)
		var b_r1 := b_r0 * 0.42
		_add_branch(wood_st, cur_pos, b_dir, b_len, b_r0, b_r1, 5, bark_col)
		var b_tip := cur_pos + b_dir * b_len

		# Secondary forks off each bough
		var sub_count := rng.randi_range(2, 3)
		for sb in range(sub_count):
			var s_origin := cur_pos.lerp(b_tip, rng.randf_range(0.55, 0.98))
			var s_az := az + rng.randf_range(-0.95, 0.95)
			var s_pitch := rng.randf_range(0.25, 0.80)
			var s_dir := Vector3(cos(s_az) * sin(s_pitch), cos(s_pitch), sin(s_az) * sin(s_pitch)).normalized()
			var s_len := b_len * rng.randf_range(0.42, 0.72)
			_add_branch(wood_st, s_origin, s_dir, s_len, b_r1 * 0.85, maxf(b_r1 * 0.32, 0.03), 4, bark_col)
			var s_tip := s_origin + s_dir * s_len
			max_top_y = maxf(max_top_y, s_tip.y)

			var puff_r := rng.randf_range(1.25, 2.45) * clampf(height / 11.0, 0.70, 1.65)
			_add_leaf_puff(foliage_st, s_tip, puff_r, rng, leaf_col)
			if has_snow and rng.randf() < 0.75:
				_add_leaf_puff(snow_st, s_tip + Vector3(0.0, puff_r * 0.48, 0.0), puff_r * 0.62, rng, snow_col)

		var main_r := rng.randf_range(1.5, 2.6) * clampf(height / 11.0, 0.70, 1.65)
		_add_leaf_puff(foliage_st, b_tip, main_r, rng, leaf_col)
		max_top_y = maxf(max_top_y, b_tip.y + main_r * 0.6)

	# Central crown canopy dome
	_add_leaf_puff(foliage_st, cur_pos + Vector3(0.0, height * 0.24, 0.0), height * 0.20, rng, leaf_col)

	return {"top_pos": Vector3(cur_pos.x, max_top_y, cur_pos.z), "height": height}


static func _build_sakura_dead(
	rng: RandomNumberGenerator,
	wood_st: SurfaceTool,
	foliage_st: SurfaceTool,
	params: Dictionary
) -> Dictionary:
	var season_t: float = clampf(float(params.get("season_t", 0.2)), 0.0, 1.0)
	var is_spring: bool = bool(params.get("is_spring", false))
	var force_bare: bool = bool(params.get("force_bare", false))
	var sakura_palette: Array[Color] = [
		Color(0.98, 0.62, 0.76), # Soft sakura cherry-blossom pink
		Color(0.96, 0.44, 0.62), # Vibrant spring rose
		Color(1.0, 0.78, 0.84),  # Pale blush petal
		Color(0.99, 0.94, 0.90), # Crisp white plum blossom
	]
	var autumn_leaf_palette: Array[Color] = [
		Color(0.86, 0.40, 0.16), # Burnt orange autumn leaf
		Color(0.88, 0.62, 0.18), # Fading amber leaf
		Color(0.68, 0.24, 0.16), # Late-fall crimson-rust
		Color(0.50, 0.28, 0.16), # Dry russet leaf
	]

	var size_roll := rng.randf()
	var trunk_h: float
	var base_r: float
	if size_roll < 0.28:
		trunk_h = rng.randf_range(3.2, 5.8)
		base_r = rng.randf_range(0.24, 0.40)
	elif size_roll < 0.76:
		trunk_h = rng.randf_range(6.2, 11.2)
		base_r = rng.randf_range(0.38, 0.62)
	else:
		trunk_h = rng.randf_range(12.0, 19.5)
		base_r = rng.randf_range(0.62, 1.05)

	var bark_col: Color = params.get("bark_color", Color(0.36, 0.27, 0.21) if (is_spring or season_t < 0.45) else Color(0.44, 0.34, 0.26))
	var active_pal: Array[Color] = sakura_palette if (is_spring or season_t < 0.28) else autumn_leaf_palette
	var leaf_prob := 0.96 if is_spring else (0.82 if season_t < 0.28 else (0.74 if season_t < 0.52 else 0.44))
	var has_leaves := (not force_bare) and (rng.randf() < leaf_prob)
	var primary_leaf_col: Color = active_pal[rng.randi() % active_pal.size()]
	var secondary_leaf_col: Color = active_pal[rng.randi() % active_pal.size()]

	var segs := rng.randi_range(3, 4)
	var cur_pos := Vector3.ZERO
	var cur_dir := Vector3(rng.randf_range(-0.14, 0.14), 1.0, rng.randf_range(-0.14, 0.14)).normalized()
	var cur_r := base_r
	var seg_len := trunk_h / float(segs)

	for s in range(segs):
		var next_r := cur_r * rng.randf_range(0.68, 0.80)
		var next_pos := cur_pos + cur_dir * seg_len
		_add_branch(wood_st, cur_pos, cur_dir, seg_len, cur_r, next_r, 6 if s == 0 else 5, bark_col)

		if s >= 1:
			var bough_count := rng.randi_range(2, 4)
			for b in range(bough_count):
				var az := (float(b) / float(bough_count)) * TAU + rng.randf_range(-0.45, 0.45)
				var pitch := rng.randf_range(0.38, 0.82)
				var b_dir := Vector3(cos(az) * sin(pitch), cos(pitch), sin(az) * sin(pitch)).normalized()
				var b_len := trunk_h * rng.randf_range(0.24, 0.46) * (1.0 - float(s) * 0.10)
				var b_r0 := next_r * rng.randf_range(0.46, 0.68)
				var b_r1 := b_r0 * rng.randf_range(0.28, 0.45)
				_add_branch(wood_st, next_pos, b_dir, b_len, b_r0, b_r1, 5, bark_col)
				var b_tip := next_pos + b_dir * b_len

				var twig_count := rng.randi_range(1, 3)
				for _tw in range(twig_count):
					var t_frac := rng.randf_range(0.45, 0.98)
					var t_origin := next_pos.lerp(b_tip, t_frac)
					var t_az := az + rng.randf_range(-1.1, 1.1)
					var t_pitch := rng.randf_range(0.22, 0.88)
					var t_dir := Vector3(cos(t_az) * sin(t_pitch), cos(t_pitch), sin(t_az) * sin(t_pitch)).normalized()
					var t_len := b_len * rng.randf_range(0.38, 0.68)
					var t_r0 := lerpf(b_r0, b_r1, t_frac) * 0.72
					_add_branch(wood_st, t_origin, t_dir, t_len, t_r0, maxf(t_r0 * 0.28, 0.02), 4, bark_col)
					var t_tip := t_origin + t_dir * t_len

					if has_leaves and rng.randf() < 0.78:
						var col := primary_leaf_col if rng.randf() < 0.65 else secondary_leaf_col
						_add_petal_spray(foliage_st, t_tip, rng, col, rng.randf_range(0.45, 1.15) * clampf(trunk_h / 9.0, 0.7, 1.6))

				if has_leaves and rng.randf() < 0.65:
					var col := primary_leaf_col if rng.randf() < 0.6 else secondary_leaf_col
					_add_petal_spray(foliage_st, b_tip, rng, col, rng.randf_range(0.55, 1.25) * clampf(trunk_h / 9.0, 0.7, 1.6))

		cur_pos = next_pos
		cur_r = next_r
		cur_dir = (cur_dir + Vector3(rng.randf_range(-0.24, 0.24), 0.10, rng.randf_range(-0.24, 0.24))).normalized()

	if has_leaves and rng.randf() < 0.75:
		_add_petal_spray(foliage_st, cur_pos, rng, primary_leaf_col, rng.randf_range(0.75, 1.45) * clampf(trunk_h / 9.0, 0.75, 1.7))

	return {"top_pos": cur_pos, "height": trunk_h}


static func _interp_polyline(pts: Array[Vector3], t: float) -> Vector3:
	if pts.is_empty():
		return Vector3.ZERO
	if pts.size() == 1:
		return pts[0]
	var ft := clampf(t, 0.0, 0.9999) * float(pts.size() - 1)
	var i := int(floor(ft))
	return pts[i].lerp(pts[i + 1], ft - float(i))


static func _add_branch(st: SurfaceTool, origin: Vector3, dir: Vector3, length: float, r0: float, r1: float, sides: int, col: Color) -> void:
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
		st.set_color(col); st.add_vertex(p0)
		st.set_color(col); st.add_vertex(p2)
		st.set_color(col); st.add_vertex(p1)
		st.set_color(col); st.add_vertex(p1)
		st.set_color(col); st.add_vertex(p2)
		st.set_color(col); st.add_vertex(p3)


static func _add_needle_bough(st: SurfaceTool, base: Vector3, tip: Vector3, half_w: float, drop_h: float, base_col: Color, rng: RandomNumberGenerator) -> void:
	var dir := tip - base
	if dir.length_squared() < 0.001:
		return
	var horiz := Vector3(dir.x, 0.0, dir.z)
	if horiz.length_squared() < 0.001:
		horiz = Vector3.FORWARD
	var side := Vector3(-horiz.z, 0.0, horiz.x).normalized()
	var mid := base.lerp(tip, 0.48)
	var shade := rng.randf_range(0.84, 1.18)
	var c := Color(clampf(base_col.r * shade, 0.0, 1.0), clampf(base_col.g * shade, 0.0, 1.0), clampf(base_col.b * shade, 0.0, 1.0))

	var p_top := base + Vector3(0.0, drop_h * 0.45, 0.0)
	var p_left := mid - side * half_w + Vector3(0.0, -drop_h * 0.28, 0.0)
	var p_right := mid + side * half_w + Vector3(0.0, -drop_h * 0.28, 0.0)
	var p_back_mid := mid + Vector3(0.0, drop_h * 0.22, 0.0)

	# Full sculpted 3D pine frond wedge (catches sunlight cleanly from above & side!)
	st.set_color(c); st.add_vertex(p_top); st.set_color(c); st.add_vertex(p_left); st.set_color(c); st.add_vertex(tip)
	st.set_color(c); st.add_vertex(p_top); st.set_color(c); st.add_vertex(tip); st.set_color(c); st.add_vertex(p_right)
	st.set_color(c * 0.78); st.add_vertex(base); st.set_color(c * 0.78); st.add_vertex(tip); st.set_color(c * 0.78); st.add_vertex(p_left)
	st.set_color(c * 0.78); st.add_vertex(base); st.set_color(c * 0.78); st.add_vertex(p_right); st.set_color(c * 0.78); st.add_vertex(tip)
	st.set_color(c * 1.06); st.add_vertex(p_top); st.set_color(c * 1.06); st.add_vertex(p_right); st.set_color(c * 1.06); st.add_vertex(p_back_mid)
	st.set_color(c * 1.06); st.add_vertex(p_top); st.set_color(c * 1.06); st.add_vertex(p_back_mid); st.set_color(c * 1.06); st.add_vertex(p_left)


static func _add_snow_bough(st: SurfaceTool, base: Vector3, tip: Vector3, half_w: float, lift_h: float, col: Color) -> void:
	var dir := tip - base
	if dir.length_squared() < 0.001:
		return
	var horiz := Vector3(dir.x, 0.0, dir.z)
	if horiz.length_squared() < 0.001:
		horiz = Vector3.FORWARD
	var side := Vector3(-horiz.z, 0.0, horiz.x).normalized()
	var mid := base.lerp(tip, 0.5)
	var p_top := base + Vector3(0.0, lift_h * 1.35, 0.0)
	var p_left := mid - side * half_w + Vector3(0.0, lift_h * 0.2, 0.0)
	var p_right := mid + side * half_w + Vector3(0.0, lift_h * 0.2, 0.0)
	var p_tip := tip + Vector3(0.0, lift_h * 0.35, 0.0)

	st.set_color(col); st.add_vertex(p_top); st.set_color(col); st.add_vertex(p_left); st.set_color(col); st.add_vertex(p_tip)
	st.set_color(col); st.add_vertex(p_top); st.set_color(col); st.add_vertex(p_tip); st.set_color(col); st.add_vertex(p_right)


static func _add_cone_cluster(st: SurfaceTool, base: Vector3, tip: Vector3, radius: float, sides: int, col: Color, rng: RandomNumberGenerator) -> void:
	var shade := rng.randf_range(0.88, 1.12)
	var c := Color(clampf(col.r * shade, 0.0, 1.0), clampf(col.g * shade, 0.0, 1.0), clampf(col.b * shade, 0.0, 1.0))
	for s in range(sides):
		var a0 := float(s) / float(sides) * TAU
		var a1 := float(s + 1) / float(sides) * TAU
		var p0 := base + Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p1 := base + Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		st.set_color(c); st.add_vertex(p0)
		st.set_color(c); st.add_vertex(tip)
		st.set_color(c); st.add_vertex(p1)


static func _add_leaf_puff(st: SurfaceTool, center: Vector3, radius: float, rng: RandomNumberGenerator, base_col: Color) -> void:
	# Faceted low-poly organic canopy cluster for crisp golden-hour shading
	var shade := rng.randf_range(0.84, 1.18)
	var c := Color(clampf(base_col.r * shade, 0.0, 1.0), clampf(base_col.g * shade, 0.0, 1.0), clampf(base_col.b * shade, 0.0, 1.0))
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 1.55
	sphere.radial_segments = 6
	sphere.rings = 3
	var tmp := SurfaceTool.new()
	tmp.create_from(sphere, 0)
	var arr := tmp.commit_to_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idxs: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for k in range(0, idxs.size(), 3):
		for j in range(3):
			var v := verts[idxs[k + j]]
			var warp := 1.0 + sin(v.x * 2.1 + v.z * 1.9) * 0.14
			st.set_color(c)
			st.add_vertex(center + Vector3(v.x * warp, v.y * 0.88, v.z * warp))


static func _add_petal_spray(st: SurfaceTool, center: Vector3, rng: RandomNumberGenerator, base_col: Color, radius: float) -> void:
	var leaf_count := rng.randi_range(5, 10)
	for _i in range(leaf_count):
		var offset := Vector3(
			rng.randf_range(-radius, radius),
			rng.randf_range(-radius * 0.45, radius * 0.65),
			rng.randf_range(-radius, radius)
		)
		var pos := center + offset
		var leaf_len := rng.randf_range(0.24, 0.54)
		var leaf_w := leaf_len * rng.randf_range(0.45, 0.72)

		var b := Basis.from_euler(Vector3(rng.randf_range(-1.1, 1.1), rng.randf_range(0.0, TAU), rng.randf_range(-0.9, 0.9)))
		var p_base := pos + b * Vector3(0.0, 0.0, -leaf_len * 0.5)
		var p_tip := pos + b * Vector3(0.0, 0.0, leaf_len * 0.5)
		var p_left := pos + b * Vector3(-leaf_w * 0.5, 0.04, 0.0)
		var p_right := pos + b * Vector3(leaf_w * 0.5, 0.04, 0.0)

		var shade := rng.randf_range(0.86, 1.16)
		var c := Color(clampf(base_col.r * shade, 0.0, 1.0), clampf(base_col.g * shade, 0.0, 1.0), clampf(base_col.b * shade, 0.0, 1.0))

		st.set_color(c); st.add_vertex(p_base)
		st.set_color(c); st.add_vertex(p_left)
		st.set_color(c); st.add_vertex(p_tip)

		st.set_color(c); st.add_vertex(p_base)
		st.set_color(c); st.add_vertex(p_tip)
		st.set_color(c); st.add_vertex(p_right)
