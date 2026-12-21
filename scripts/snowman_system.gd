class_name SnowmanSystem
extends Node3D

@export var snowman_count: int = 135

var _mat_snow: StandardMaterial3D
var _mat_coal: StandardMaterial3D
var _mat_carrot: StandardMaterial3D
var _mat_twig: StandardMaterial3D
var _mat_tophat: StandardMaterial3D
var _mat_bucket: StandardMaterial3D
var _mat_white_fluff: StandardMaterial3D
var _wear_mats: Array[StandardMaterial3D] = []
var _snowmen: Array[Dictionary] = []


func _ready() -> void:
	_setup_materials()


func _setup_materials() -> void:
	if _mat_snow != null:
		return

	var rock_tex := TextureGenerator.get_rock_textures()
	var cloth_tex := TextureGenerator.get_cloth_textures()
	var bark_tex := TextureGenerator.get_bark_textures()

	_mat_snow = StandardMaterial3D.new()
	_mat_snow.albedo_color = Color(0.95, 0.97, 1.0)
	_mat_snow.normal_enabled = true
	_mat_snow.normal_texture = rock_tex["normal"]
	_mat_snow.normal_scale = 0.28
	_mat_snow.uv1_triplanar = true
	_mat_snow.roughness = 0.56
	_mat_snow.metallic = 0.06

	_mat_coal = StandardMaterial3D.new()
	_mat_coal.albedo_color = Color(0.08, 0.08, 0.10)
	_mat_coal.roughness = 0.65

	_mat_carrot = StandardMaterial3D.new()
	_mat_carrot.albedo_color = Color(0.98, 0.44, 0.10)
	_mat_carrot.roughness = 0.62

	_mat_twig = StandardMaterial3D.new()
	_mat_twig.albedo_color = Color(0.32, 0.22, 0.14)
	_mat_twig.normal_enabled = true
	_mat_twig.normal_texture = bark_tex["normal"]
	_mat_twig.uv1_triplanar = true
	_mat_twig.roughness = 0.92

	_mat_tophat = StandardMaterial3D.new()
	_mat_tophat.albedo_color = Color(0.11, 0.11, 0.14)
	_mat_tophat.albedo_texture = cloth_tex["albedo"]
	_mat_tophat.uv1_triplanar = true
	_mat_tophat.roughness = 0.78

	_mat_bucket = StandardMaterial3D.new()
	_mat_bucket.albedo_color = Color(0.56, 0.60, 0.66)
	_mat_bucket.metallic = 0.75
	_mat_bucket.roughness = 0.36

	_mat_white_fluff = StandardMaterial3D.new()
	_mat_white_fluff.albedo_color = Color(0.96, 0.95, 0.93)
	_mat_white_fluff.roughness = 0.90

	var palette := [
		Color(0.84, 0.18, 0.22), # Classic holiday crimson
		Color(0.16, 0.50, 0.54), # Deep winter teal
		Color(0.18, 0.46, 0.24), # Evergreen knit
		Color(0.92, 0.68, 0.18), # Mustard gold
		Color(0.24, 0.42, 0.82), # Cobalt blue
		Color(0.56, 0.24, 0.54), # Cozy berry plum
	]
	for col in palette:
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.albedo_texture = cloth_tex["albedo"]
		m.normal_enabled = true
		m.normal_texture = cloth_tex["normal"]
		m.normal_scale = 0.85
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(2.8, 2.8, 2.8)
		m.roughness = 0.84
		_wear_mats.append(m)


func _clear() -> void:
	for child in get_children():
		child.queue_free()
	_snowmen.clear()


func populate(terrain: TerrainGenerator, hint_origin: Vector3 = Vector3.INF) -> void:
	_setup_materials()
	_clear()

	var rng := RandomNumberGenerator.new()
	rng.seed = terrain.noise_seed * 4153 + 677

	var np := terrain.get_north_pole_position()
	var half_w := terrain.get_half_width() * 0.86
	var half_l := terrain.get_half_length() * 0.86
	var area_scale := clampf((terrain.terrain_width * terrain.terrain_length) / (1100.0 * 1100.0), 0.5, 2.2)
	var target_count := clampi(int(round(float(snowman_count) * area_scale)), 65, 260)

	var placed := 0
	var attempts := 0
	var max_attempts := target_count * 40

	# Place one welcoming guide snowman close to spawn so the player immediately sees which way it stares!
	if hint_origin.is_finite():
		var to_np := Vector2(np.x - hint_origin.x, np.z - hint_origin.z)
		var dir_np := to_np.normalized() if to_np.length() > 1.0 else Vector2(0.0, -1.0)
		var perp := Vector2(-dir_np.y, dir_np.x)
		for _h in range(18):
			var dist_h := rng.randf_range(16.0, 28.0)
			var side_h := rng.randf_range(-10.0, 10.0)
			var hx := hint_origin.x + dir_np.x * dist_h + perp.x * side_h
			var hz := hint_origin.z + dir_np.y * dist_h + perp.y * side_h
			var hy := terrain.get_height_at(hx, hz)
			if hy >= terrain.water_level + 1.0 and terrain.get_normal_at(hx, hz).y >= 0.78:
				_spawn_snowman_facing_pole(rng, Vector3(hx, hy, hz), np)
				placed += 1
				break

	# Scatter snowmen across the ENTIRE square map (beaches, meadows, forests & snowy peaks)
	# so you can always spot one looking straight toward the central North Pole tree!
	while placed < target_count and attempts < max_attempts:
		attempts += 1
		var wx := rng.randf_range(-half_w, half_w)
		var wz := rng.randf_range(-half_l, half_l)
		if Vector2(wx - np.x, wz - np.z).length() < 24.0:
			continue
		var wy := terrain.get_height_at(wx, wz)
		if wy < terrain.water_level + 1.2:
			continue
		var n := terrain.get_normal_at(wx, wz)
		if n.y < 0.78:
			continue

		_spawn_snowman_facing_pole(rng, Vector3(wx, wy, wz), np)
		placed += 1


func _spawn_snowman_facing_pole(rng: RandomNumberGenerator, pos: Vector3, north_pole: Vector3) -> void:
	var sm := _build_unique_snowman(rng)
	sm.position = Vector3(pos.x, pos.y - 0.12, pos.z)
	# Every snowman ALWAYS stares directly toward the central North Pole tree (-Z is snowman's face/carrot nose)
	var look_yaw := atan2(-(north_pole.x - pos.x), -(north_pole.z - pos.z))
	sm.rotation = Vector3(0.0, look_yaw, 0.0)
	add_child(sm)
	_snowmen.append({
		"node": sm,
		"pos": Vector3(pos.x, pos.y + float(sm.get_meta("approx_scale", 1.0)) * 0.9, pos.z),
		"scale": float(sm.get_meta("approx_scale", 1.0)),
		"wear_color": sm.get_meta("wear_color", Color(0.84, 0.18, 0.22)),
		"alive": true,
	})


func hit_in_sphere(center: Vector3, radius: float) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	for item: Dictionary in _snowmen:
		if not item["alive"]:
			continue
		var s: float = item["scale"]
		var r_eff := radius + s * 0.85
		if (item["pos"] as Vector3).distance_to(center) <= r_eff:
			item["alive"] = false
			var node: Node = item["node"]
			if is_instance_valid(node):
				node.queue_free()
			hits.append(item)
	return hits


func _build_unique_snowman(rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()

	# Varied overall height: clearly legible from a distance (~1.7m to ~4.2m)!
	var size_roll := rng.randf()
	var overall_scale: float
	if size_roll < 0.25:
		overall_scale = rng.randf_range(0.82, 1.05)
	elif size_roll < 0.78:
		overall_scale = rng.randf_range(1.05, 1.48)
	else:
		overall_scale = rng.randf_range(1.52, 2.08)

	# Varied number of stacked snow boulders: 2, 3, or 4!
	var ball_roll := rng.randf()
	var ball_count := 2 if ball_roll < 0.22 else (4 if ball_roll > 0.82 else 3)

	var wear_mat: StandardMaterial3D = _wear_mats[rng.randi() % _wear_mats.size()]
	var accent_mat: StandardMaterial3D = _wear_mats[rng.randi() % _wear_mats.size()]
	root.set_meta("approx_scale", overall_scale)
	root.set_meta("wear_color", wear_mat.albedo_color)

	var cur_y := 0.0
	var cur_r := rng.randf_range(0.58, 0.74) * overall_scale
	var head_center := Vector3.ZERO
	var head_r := 0.35 * overall_scale
	var torso_center := Vector3.ZERO
	var torso_r := 0.48 * overall_scale

	for i in range(ball_count):
		var squash_y := rng.randf_range(0.76, 0.94)
		var ball_pos := Vector3(
			rng.randf_range(-0.04, 0.04) * overall_scale,
			cur_y + cur_r * squash_y * 0.78,
			rng.randf_range(-0.04, 0.04) * overall_scale
		)
		var bm := SphereMesh.new()
		bm.radius = cur_r
		bm.height = cur_r * 2.0 * squash_y
		bm.radial_segments = 12
		bm.rings = 8
		var ball := _add_mesh(root, bm, _mat_snow, ball_pos, Vector3(rng.randf_range(-0.05, 0.05), rng.randf_range(0.0, TAU), rng.randf_range(-0.05, 0.05)))

		# Save torso & head references
		if i == ball_count - 2 or (ball_count == 2 and i == 0):
			torso_center = ball_pos
			torso_r = cur_r
			# Coal belly buttons down the torso front (-Z)
			var btn_count := rng.randi_range(2, 4)
			for b in range(btn_count):
				var bt := lerpf(-0.42, 0.42, float(b) / float(maxi(btn_count - 1, 1)))
				var angle_y := bt * 0.85
				var btn_pos := ball_pos + Vector3(0.0, sin(angle_y) * cur_r * squash_y * 0.92, -cos(angle_y) * cur_r * 0.96)
				var c_m := SphereMesh.new()
				c_m.radius = 0.045 * overall_scale
				c_m.height = 0.09 * overall_scale
				_add_mesh(root, c_m, _mat_coal, btn_pos)

		if i == ball_count - 1:
			head_center = ball_pos
			head_r = cur_r
			ball.scale = Vector3.ONE

		cur_y = ball_pos.y + cur_r * squash_y * 0.74
		cur_r *= rng.randf_range(0.68, 0.78)

	# --- FACE: CARROT NOSE (pointing dead straight toward the North Pole tree!), COAL EYES & SMILE ---
	var carrot_len := rng.randf_range(0.36, 0.62) * overall_scale
	var carrot_r := rng.randf_range(0.056, 0.082) * overall_scale
	var cm := CylinderMesh.new()
	cm.top_radius = carrot_r * 0.16
	cm.bottom_radius = carrot_r
	cm.height = carrot_len
	cm.radial_segments = 7
	var nose_tilt := Vector3(-PI * 0.5 + rng.randf_range(-0.06, 0.08), 0.0, 0.0)
	_add_mesh(root, cm, _mat_carrot, head_center + Vector3(0.0, -0.02 * head_r, -(head_r * 0.88 + carrot_len * 0.44)), nose_tilt)

	# Coal pebble eyes
	for side: float in [-1.0, 1.0]:
		var em := SphereMesh.new()
		em.radius = rng.randf_range(0.036, 0.052) * overall_scale
		em.height = em.radius * 2.0
		_add_mesh(root, em, _mat_coal, head_center + Vector3(side * head_r * 0.34, head_r * 0.24, -head_r * 0.86))

	# Smiling curved row of tiny coal stones
	var smile_n := rng.randi_range(4, 5)
	for s in range(smile_n):
		var st := lerpf(-1.0, 1.0, float(s) / float(smile_n - 1))
		var sm_pos := head_center + Vector3(st * head_r * 0.42, -head_r * 0.32 + st * st * head_r * 0.14, -head_r * (0.86 - absf(st) * 0.10))
		var sm_m := SphereMesh.new()
		sm_m.radius = 0.028 * overall_scale
		sm_m.height = sm_m.radius * 2.0
		_add_mesh(root, sm_m, _mat_coal, sm_pos)

	# --- STICK TWIG ARMS ---
	for side: float in [-1.0, 1.0]:
		var arm_len := rng.randf_range(0.68, 1.18) * overall_scale
		var arm_pitch := rng.randf_range(-0.45, 0.55)
		var arm_pos := torso_center + Vector3(side * (torso_r * 0.82 + arm_len * 0.42), torso_r * 0.16 + sin(arm_pitch) * arm_len * 0.25, 0.0)
		var arm_m := CylinderMesh.new()
		arm_m.top_radius = 0.022 * overall_scale
		arm_m.bottom_radius = 0.042 * overall_scale
		arm_m.height = arm_len
		arm_m.radial_segments = 5
		_add_mesh(root, arm_m, _mat_twig, arm_pos, Vector3(0.0, rng.randf_range(-0.25, 0.25), side * (-PI * 0.5 + arm_pitch)))

		# Cute little forked twig finger near the tip
		var f_m := CylinderMesh.new()
		f_m.top_radius = 0.014 * overall_scale
		f_m.bottom_radius = 0.022 * overall_scale
		f_m.height = arm_len * 0.34
		_add_mesh(root, f_m, _mat_twig, arm_pos + Vector3(side * arm_len * 0.32, 0.12 * overall_scale, 0.0), Vector3(0.0, 0.0, side * -0.55))

	# --- COZY WINTER SCARF (~82% wear one!) ---
	if rng.randf() < 0.82:
		var neck_y := head_center.y - head_r * 0.72
		var tm := TorusMesh.new()
		tm.inner_radius = head_r * 0.62
		tm.outer_radius = head_r * 1.02
		_add_mesh(root, tm, wear_mat, Vector3(head_center.x, neck_y, head_center.z))

		var tail_m := BoxMesh.new()
		tail_m.size = Vector3(0.16 * overall_scale, 0.46 * overall_scale, 0.05 * overall_scale)
		_add_mesh(root, tail_m, wear_mat, Vector3(head_center.x + head_r * 0.58, neck_y - 0.20 * overall_scale, head_center.z - head_r * 0.62), Vector3(-0.24, 0.18, 0.18))

	# --- VARIED HEADWEAR: Top Hat, Knit Beanie, Metal Bucket, or Earmuffs! ---
	var hat_roll := rng.randi() % 4
	var hat_base := head_center + Vector3(0.0, head_r * 0.72, 0.0)
	var hat_tilt := Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.0, TAU), rng.randf_range(-0.16, 0.16))

	match hat_roll:
		0:
			# Classic Top Hat with colored ribbon!
			var brim := CylinderMesh.new()
			brim.top_radius = head_r * 1.28; brim.bottom_radius = head_r * 1.28; brim.height = 0.07 * overall_scale
			_add_mesh(root, brim, _mat_tophat, hat_base, hat_tilt)
			var crown := CylinderMesh.new()
			crown.top_radius = head_r * 0.84; crown.bottom_radius = head_r * 0.76; crown.height = head_r * 1.25
			_add_mesh(root, crown, _mat_tophat, hat_base + Vector3(0.0, head_r * 0.62, 0.0), hat_tilt)
			var rib := CylinderMesh.new()
			rib.top_radius = head_r * 0.80; rib.bottom_radius = head_r * 0.79; rib.height = 0.12 * overall_scale
			_add_mesh(root, rib, accent_mat, hat_base + Vector3(0.0, 0.11 * overall_scale, 0.0), hat_tilt)
		1:
			# Cozy Knit Beanie with white brim & fluffy pom-pom!
			var brim := TorusMesh.new()
			brim.inner_radius = head_r * 0.68; brim.outer_radius = head_r * 1.04
			_add_mesh(root, brim, _mat_white_fluff, hat_base, hat_tilt)
			var dome := SphereMesh.new()
			dome.radius = head_r * 0.92; dome.height = head_r * 1.48
			_add_mesh(root, dome, wear_mat, hat_base + Vector3(0.0, head_r * 0.25, 0.0), hat_tilt)
			var pom := SphereMesh.new()
			pom.radius = head_r * 0.26; pom.height = head_r * 0.52
			_add_mesh(root, pom, _mat_white_fluff, hat_base + Vector3(0.0, head_r * 1.02, 0.0))
		2:
			# Charming rustic upside-down bucket hat!
			var buck := CylinderMesh.new()
			buck.top_radius = head_r * 0.68; buck.bottom_radius = head_r * 1.02; buck.height = head_r * 1.15
			_add_mesh(root, buck, _mat_bucket, hat_base + Vector3(0.0, head_r * 0.42, 0.0), hat_tilt)
		3:
			# Fuzzy winter earmuffs + arched headband
			var band := TorusMesh.new()
			band.inner_radius = head_r * 0.88; band.outer_radius = head_r * 1.02
			_add_mesh(root, band, accent_mat, head_center + Vector3(0.0, head_r * 0.08, 0.0), Vector3(0.0, 0.0, 0.0))
			for side: float in [-1.0, 1.0]:
				var muff := SphereMesh.new()
				muff.radius = head_r * 0.34; muff.height = head_r * 0.62
				_add_mesh(root, muff, wear_mat, head_center + Vector3(side * head_r * 0.98, 0.0, 0.0))

	return root


func _add_mesh(parent: Node3D, mesh_res: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_res
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi
