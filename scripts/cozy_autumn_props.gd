class_name CozyAutumnProps
extends Node3D

@export var campfire_count: int = 12
@export var lantern_count: int = 24
@export var pumpkin_cluster_count: int = 26
@export var leaf_pile_count: int = 160

var _campfires: Array[Dictionary] = []
var _lantern_lights: Array[OmniLight3D] = []
var _pumpkin_lights: Array[OmniLight3D] = []
var _lantern_glass_mat: StandardMaterial3D
var _jack_glow_mat: StandardMaterial3D
var _flame_shader: Shader
var _ember_mesh: SphereMesh
var _smoke_mesh: SphereMesh
var _flame_quad: QuadMesh
var _time_acc: float = 0.0


func _ensure_assets() -> void:
	if _flame_shader == null:
		_flame_shader = load("res://shaders/flame.gdshader") as Shader
	if _flame_quad == null:
		_flame_quad = QuadMesh.new()
		_flame_quad.size = Vector2(0.92, 1.32)
	if _ember_mesh == null:
		_ember_mesh = SphereMesh.new()
		_ember_mesh.radius = 0.032
		_ember_mesh.height = 0.064
		_ember_mesh.radial_segments = 5
		_ember_mesh.rings = 3
	if _smoke_mesh == null:
		_smoke_mesh = SphereMesh.new()
		_smoke_mesh.radius = 0.22
		_smoke_mesh.height = 0.38
		_smoke_mesh.radial_segments = 6
		_smoke_mesh.rings = 4
	if _lantern_glass_mat == null:
		_lantern_glass_mat = StandardMaterial3D.new()
		_lantern_glass_mat.albedo_color = Color(1.0, 0.80, 0.38)
		_lantern_glass_mat.emission_enabled = true
		_lantern_glass_mat.emission = Color(1.0, 0.68, 0.24)
		_lantern_glass_mat.emission_energy_multiplier = 4.2
		_lantern_glass_mat.roughness = 0.25
	if _jack_glow_mat == null:
		_jack_glow_mat = StandardMaterial3D.new()
		_jack_glow_mat.albedo_color = Color(1.0, 0.78, 0.28)
		_jack_glow_mat.emission_enabled = true
		_jack_glow_mat.emission = Color(1.0, 0.64, 0.16)
		_jack_glow_mat.emission_energy_multiplier = 5.2
		_jack_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func clear_all() -> void:
	for ch in get_children():
		ch.queue_free()
	_campfires.clear()
	_lantern_lights.clear()
	_pumpkin_lights.clear()


func populate(terrain: TerrainGenerator) -> void:
	_ensure_assets()
	clear_all()

	var rng := RandomNumberGenerator.new()
	rng.seed = terrain.noise_seed * 6133 + 811

	var half_w := terrain.get_half_width() * 0.76
	var half_l := terrain.get_half_length()
	var water_y := terrain.water_level

	var stone_mat := _make_mat(Color(0.36, 0.34, 0.31), 0.94)
	var wood_mat := _make_mat(Color(0.32, 0.21, 0.13), 0.92)
	var iron_mat := _make_mat(Color(0.18, 0.18, 0.20), 0.48, 0.0, 0.82)
	var ash_mat := _make_mat(Color(0.14, 0.11, 0.10), 0.98)
	var ember_mat := _make_mat(Color(1.0, 0.68, 0.20), 0.2, 7.6)
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.albedo_color = Color(0.30, 0.26, 0.22, 0.22)
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var pumpkin_mats: Array[StandardMaterial3D] = [
		_make_mat(Color(0.92, 0.42, 0.09), 0.62),
		_make_mat(Color(0.86, 0.34, 0.08), 0.68),
		_make_mat(Color(0.95, 0.56, 0.14), 0.60),
	]
	var stem_mat := _make_mat(Color(0.28, 0.34, 0.16), 0.92)

	# 1. Cozy stone-ringed glowing campfires with firewood logs, benches & harvest pumpkins
	var fire_spots: Array[Vector3] = []
	var placed_fires := 0
	var attempts := 0
	while placed_fires < campfire_count and attempts < campfire_count * 45:
		attempts += 1
		var nt := rng.randf_range(0.18, 0.42)
		var wz := lerpf(half_l, -half_l, nt)
		var wx := rng.randf_range(-half_w * 0.68, half_w * 0.68)
		var wy := terrain.get_height_at(wx, wz)
		if wy < water_y + 1.8 or wy > water_y + terrain.height_scale * 0.50:
			continue
		if terrain.get_normal_at(wx, wz).y < 0.88:
			continue
		var too_close := false
		for fp: Vector3 in fire_spots:
			if fp.distance_to(Vector3(wx, wy, wz)) < 70.0:
				too_close = true
				break
		if too_close:
			continue
		fire_spots.append(Vector3(wx, wy, wz))
		_spawn_campfire(Vector3(wx, wy - 0.06, wz), rng, stone_mat, wood_mat, ash_mat, ember_mat, smoke_mat, pumpkin_mats, stem_mat)
		placed_fires += 1

	# 2. Charming rustic wooden trail lantern posts guiding you warmly through autumn & early winter
	var placed_lan := 0
	attempts = 0
	while placed_lan < lantern_count and attempts < lantern_count * 35:
		attempts += 1
		var nt := rng.randf_range(0.18, 0.46)
		var wz := lerpf(half_l, -half_l, nt)
		var wx := rng.randf_range(-half_w * 0.78, half_w * 0.78)
		var wy := terrain.get_height_at(wx, wz)
		if wy < water_y + 1.6 or wy > water_y + terrain.height_scale * 0.54:
			continue
		if terrain.get_normal_at(wx, wz).y < 0.82:
			continue
		_spawn_trail_lantern(Vector3(wx, wy - 0.12, wz), rng, wood_mat, iron_mat)
		if rng.randf() < 0.62:
			_spawn_pumpkin_cluster(Vector3(wx + rng.randf_range(-1.4, 1.4), wy - 0.04, wz + rng.randf_range(-1.4, 1.4)), terrain, rng, pumpkin_mats, stem_mat, true)
		placed_lan += 1

	# 3. Extra storybook harvest pumpkin clusters tucked across autumn clearings
	var placed_pk := 0
	attempts = 0
	while placed_pk < pumpkin_cluster_count and attempts < pumpkin_cluster_count * 26:
		attempts += 1
		var nt := rng.randf_range(0.18, 0.38)
		var wz := lerpf(half_l, -half_l, nt)
		var wx := rng.randf_range(-half_w, half_w)
		var wy := terrain.get_height_at(wx, wz)
		if wy < water_y + 1.6 or wy > water_y + terrain.height_scale * 0.48:
			continue
		if terrain.get_normal_at(wx, wz).y < 0.84:
			continue
		_spawn_pumpkin_cluster(Vector3(wx, wy - 0.04, wz), terrain, rng, pumpkin_mats, stem_mat, rng.randf() < 0.42)
		placed_pk += 1

	# 4. Warm golden & crimson fallen leaf mounds softening the forest floor
	var pile_mesh := SphereMesh.new()
	pile_mesh.radius = 0.95
	pile_mesh.height = 0.34
	pile_mesh.radial_segments = 8
	pile_mesh.rings = 4
	var pile_mat := StandardMaterial3D.new()
	pile_mat.vertex_color_use_as_albedo = false
	pile_mat.albedo_color = Color.WHITE
	pile_mat.roughness = 0.92
	var pile_xforms: Array[Transform3D] = []
	var pile_cols: Array[Color] = []
	var leaf_palette: Array[Color] = [
		Color(0.84, 0.46, 0.12),
		Color(0.90, 0.64, 0.16),
		Color(0.72, 0.24, 0.12),
		Color(0.64, 0.32, 0.13),
	]
	var lp_att := 0
	while pile_xforms.size() < leaf_pile_count and lp_att < leaf_pile_count * 20:
		lp_att += 1
		var nt := rng.randf_range(0.18, 0.40)
		var wz := lerpf(half_l, -half_l, nt)
		var wx := rng.randf_range(-half_w, half_w)
		var wy := terrain.get_height_at(wx, wz)
		if wy < water_y + 1.5 or wy > water_y + terrain.height_scale * 0.50:
			continue
		var n := terrain.get_normal_at(wx, wz)
		if n.y < 0.80:
			continue
		var s := Vector3(rng.randf_range(0.9, 2.3), rng.randf_range(0.55, 1.05), rng.randf_range(0.9, 2.3))
		var b := Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		b = b.scaled(s)
		pile_xforms.append(Transform3D(b, Vector3(wx, wy - 0.05, wz)))
		pile_cols.append(leaf_palette[rng.randi() % leaf_palette.size()])
	if not pile_xforms.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = pile_mesh
		mm.instance_count = pile_xforms.size()
		for i in range(pile_xforms.size()):
			mm.set_instance_transform(i, pile_xforms[i])
			mm.set_instance_color(i, pile_cols[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = pile_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


func _spawn_campfire(pos: Vector3, rng: RandomNumberGenerator, stone_mat: Material, wood_mat: Material, ash_mat: Material, ember_mat: Material, smoke_mat: Material, pumpkin_mats: Array[StandardMaterial3D], stem_mat: Material) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rng.randf_range(0.0, TAU)
	add_child(root)

	# Dark ash pit bed
	var pit_m := CylinderMesh.new(); pit_m.top_radius = 0.88; pit_m.bottom_radius = 0.96; pit_m.height = 0.14
	_add_mesh(root, pit_m, ash_mat, Vector3(0.0, 0.05, 0.0))

	# Ring of cozy rounded river stones
	var st_m := SphereMesh.new(); st_m.radius = 0.24; st_m.height = 0.30; st_m.radial_segments = 7; st_m.rings = 4
	for si in range(9):
		var a := (float(si) / 9.0) * TAU + rng.randf_range(-0.1, 0.1)
		var r := rng.randf_range(0.84, 0.98)
		var smi := _add_mesh(root, st_m, stone_mat, Vector3(cos(a) * r, 0.14, sin(a) * r))
		smi.scale = Vector3(rng.randf_range(0.85, 1.3), rng.randf_range(0.75, 1.15), rng.randf_range(0.85, 1.25))

	# Crossed firewood logs tepee inside the ring
	var log_m := CylinderMesh.new(); log_m.top_radius = 0.085; log_m.bottom_radius = 0.105; log_m.height = 1.05; log_m.radial_segments = 7
	for li in range(4):
		var la := float(li) * (PI * 0.5) + 0.35
		_add_mesh(root, log_m, wood_mat, Vector3(cos(la) * 0.22, 0.32, sin(la) * 0.22), Vector3(sin(la) * 0.72, la, -cos(la) * 0.72))

	# Rustic wooden log bench sitting comfortably beside the fire
	var bench_m := CylinderMesh.new(); bench_m.top_radius = 0.24; bench_m.bottom_radius = 0.26; bench_m.height = 2.05; bench_m.radial_segments = 8
	_add_mesh(root, bench_m, wood_mat, Vector3(0.0, 0.24, 2.05), Vector3(0.0, 0.0, PI * 0.5))

	# Layered living procedural campfire flames
	var flame_pivot := Node3D.new()
	flame_pivot.position = Vector3(0.0, 0.26, 0.0)
	root.add_child(flame_pivot)
	var ph := rng.randf_range(0.0, TAU)
	var fmat := ShaderMaterial.new()
	fmat.shader = _flame_shader
	fmat.set_shader_parameter("seed_offset", ph * 2.3)
	fmat.set_shader_parameter("speed", rng.randf_range(2.4, 3.0))
	fmat.set_shader_parameter("intensity", 4.6)
	for fi in range(3):
		var card := MeshInstance3D.new()
		card.mesh = _flame_quad
		card.material_override = fmat
		card.position = Vector3(0.0, 0.54, 0.0)
		card.rotation.y = float(fi) * (PI / 3.0)
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame_pivot.add_child(card)

	var embers: Array[MeshInstance3D] = []
	for _e in range(7):
		var emb := _add_mesh(root, _ember_mesh, ember_mat, Vector3(0.0, 0.6, 0.0))
		emb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		embers.append(emb)

	var smokes: Array[MeshInstance3D] = []
	for _sm in range(3):
		var sm := _add_mesh(root, _smoke_mesh, smoke_mat, Vector3(0.0, 1.8, 0.0))
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smokes.append(sm)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.66, 0.26)
	light.omni_range = 28.0
	light.omni_attenuation = 1.35
	light.light_energy = 4.6
	light.shadow_enabled = false
	light.position = Vector3(0.0, 1.25, 0.0)
	root.add_child(light)

	# One cheerful carved pumpkin sitting right next to the bench!
	_spawn_single_pumpkin(root, Vector3(1.42, 0.02, 1.55), rng.randf_range(0.28, 0.36), pumpkin_mats[0], stem_mat, true)

	_campfires.append({
		"flame": flame_pivot,
		"light": light,
		"embers": embers,
		"smokes": smokes,
		"phase": ph,
	})


func _spawn_trail_lantern(pos: Vector3, rng: RandomNumberGenerator, wood_mat: Material, iron_mat: Material) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rng.randf_range(0.0, TAU)
	add_child(root)

	var post_m := CylinderMesh.new(); post_m.top_radius = 0.068; post_m.bottom_radius = 0.095; post_m.height = 2.65; post_m.radial_segments = 7
	_add_mesh(root, post_m, wood_mat, Vector3(0.0, 1.32, 0.0))
	var arm_m := CylinderMesh.new(); arm_m.top_radius = 0.045; arm_m.bottom_radius = 0.055; arm_m.height = 0.72; arm_m.radial_segments = 6
	_add_mesh(root, arm_m, wood_mat, Vector3(0.28, 2.52, 0.0), Vector3(0.0, 0.0, PI * 0.5))
	var brace_m := CylinderMesh.new(); brace_m.top_radius = 0.032; brace_m.bottom_radius = 0.038; brace_m.height = 0.55; brace_m.radial_segments = 5
	_add_mesh(root, brace_m, wood_mat, Vector3(0.16, 2.34, 0.0), Vector3(0.0, 0.0, 0.78))

	# Hanging warm amber iron-framed glass lantern
	var hook_m := CylinderMesh.new(); hook_m.top_radius = 0.015; hook_m.bottom_radius = 0.015; hook_m.height = 0.24
	_add_mesh(root, hook_m, iron_mat, Vector3(0.56, 2.38, 0.0))
	var cap_m := CylinderMesh.new(); cap_m.top_radius = 0.06; cap_m.bottom_radius = 0.20; cap_m.height = 0.14; cap_m.radial_segments = 6
	_add_mesh(root, cap_m, iron_mat, Vector3(0.56, 2.24, 0.0))
	var glass_m := CylinderMesh.new(); glass_m.top_radius = 0.13; glass_m.bottom_radius = 0.10; glass_m.height = 0.30; glass_m.radial_segments = 6
	var gl := _add_mesh(root, glass_m, _lantern_glass_mat, Vector3(0.56, 2.04, 0.0))
	gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var base_m := CylinderMesh.new(); base_m.top_radius = 0.14; base_m.bottom_radius = 0.12; base_m.height = 0.06; base_m.radial_segments = 6
	_add_mesh(root, base_m, iron_mat, Vector3(0.56, 1.88, 0.0))

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.72, 0.30)
	light.omni_range = 16.0
	light.omni_attenuation = 1.45
	light.light_energy = 2.4
	light.shadow_enabled = false
	light.position = Vector3(0.56, 2.02, 0.0)
	root.add_child(light)
	_lantern_lights.append(light)


func _spawn_pumpkin_cluster(pos: Vector3, terrain: TerrainGenerator, rng: RandomNumberGenerator, pumpkin_mats: Array[StandardMaterial3D], stem_mat: Material, with_glow: bool) -> void:
	var count := rng.randi_range(2, 4)
	for i in range(count):
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(0.25, 0.95) if i > 0 else 0.0
		var px := pos.x + cos(a) * r
		var pz := pos.z + sin(a) * r
		var py := terrain.get_height_at(px, pz)
		_spawn_single_pumpkin(self, Vector3(px, py - 0.04, pz), rng.randf_range(0.22, 0.42), pumpkin_mats[rng.randi() % pumpkin_mats.size()], stem_mat, with_glow and i == 0)


func _spawn_single_pumpkin(parent: Node3D, pos: Vector3, rad: float, mat: Material, stem_mat: Material, glowing: bool) -> void:
	var pk := Node3D.new()
	pk.position = pos
	pk.rotation.y = randf_range(0.0, TAU)
	parent.add_child(pk)

	var body_m := SphereMesh.new()
	body_m.radius = rad
	body_m.height = rad * 1.48
	body_m.radial_segments = 10
	body_m.rings = 6
	var bmi := _add_mesh(pk, body_m, mat, Vector3(0.0, rad * 0.65, 0.0))
	bmi.scale = Vector3(1.12, 0.88, 1.06)

	var st_m := CylinderMesh.new()
	st_m.top_radius = rad * 0.12
	st_m.bottom_radius = rad * 0.20
	st_m.height = rad * 0.42
	st_m.radial_segments = 6
	_add_mesh(pk, st_m, stem_mat, Vector3(0.0, rad * 1.24, 0.0), Vector3(0.14, 0.0, -0.10))

	if glowing:
		# Glowing warm carved jack-o'-lantern eyes & cheerful smile!
		var em := BoxMesh.new(); em.size = Vector3(rad * 0.22, rad * 0.18, rad * 0.14)
		_add_mesh(pk, em, _jack_glow_mat, Vector3(-rad * 0.30, rad * 0.82, -rad * 0.94), Vector3(0.0, 0.0, 0.18))
		_add_mesh(pk, em, _jack_glow_mat, Vector3(rad * 0.30, rad * 0.82, -rad * 0.94), Vector3(0.0, 0.0, -0.18))
		var sm := BoxMesh.new(); sm.size = Vector3(rad * 0.62, rad * 0.16, rad * 0.14)
		_add_mesh(pk, sm, _jack_glow_mat, Vector3(0.0, rad * 0.48, -rad * 0.98))

		var pl := OmniLight3D.new()
		pl.light_color = Color(1.0, 0.64, 0.18)
		pl.omni_range = 6.5
		pl.omni_attenuation = 1.6
		pl.light_energy = 1.65
		pl.shadow_enabled = false
		pl.position = Vector3(0.0, rad * 0.72, -rad * 1.15)
		pk.add_child(pl)
		_pumpkin_lights.append(pl)


func _make_mat(col: Color, rough: float = 0.85, emit_mult: float = 0.0, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_mult > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit_mult
	return m


func _add_mesh(parent: Node3D, mesh_res: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_res
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func set_glow_factor(factor: float) -> void:
	var f := clampf(factor, 0.30, 1.35)
	if _lantern_glass_mat != null:
		_lantern_glass_mat.emission_energy_multiplier = 2.6 + f * 3.0
	if _jack_glow_mat != null:
		_jack_glow_mat.emission_energy_multiplier = 2.8 + f * 3.8
	for ll: OmniLight3D in _lantern_lights:
		if is_instance_valid(ll):
			ll.light_energy = 1.35 + f * 2.2
	for pl: OmniLight3D in _pumpkin_lights:
		if is_instance_valid(pl):
			pl.light_energy = 0.9 + f * 1.45


func _process(delta: float) -> void:
	_time_acc += delta
	for cf: Dictionary in _campfires:
		var ph: float = cf["phase"]
		var flicker := 0.82 + 0.16 * sin(_time_acc * 9.8 + ph) + 0.12 * sin(_time_acc * 18.2 + ph * 2.0)
		var flame: Node3D = cf["flame"]
		if is_instance_valid(flame):
			flame.scale = Vector3(0.94 + 0.08 * sin(_time_acc * 11.2 + ph), clampf(flicker * 1.08, 0.78, 1.26), 0.94 + 0.08 * cos(_time_acc * 10.6 + ph))
		var light: OmniLight3D = cf["light"]
		if is_instance_valid(light):
			light.light_energy = 4.6 * flicker
			var wt := clampf((flicker - 0.76) / 0.44, 0.0, 1.0)
			light.light_color = Color(1.0, 0.52, 0.14).lerp(Color(1.0, 0.82, 0.36), wt)
		var embers: Array = cf["embers"]
		for ei in range(embers.size()):
			var emb: MeshInstance3D = embers[ei]
			if is_instance_valid(emb):
				var ep := fposmod(_time_acc * (0.48 + float(ei) * 0.09) + ph + float(ei) * 0.16, 1.0)
				var ang := _time_acc * (2.6 + float(ei) * 0.35) + ph + float(ei) * 1.2
				emb.position = Vector3(sin(ang) * (0.12 + ep * 0.58), 0.55 + ep * 2.45, cos(ang) * (0.12 + ep * 0.58))
				emb.scale = Vector3.ONE * ((1.0 - ep * ep) * 1.1)
		var smokes: Array = cf["smokes"]
		for si in range(smokes.size()):
			var sm: MeshInstance3D = smokes[si]
			if is_instance_valid(sm):
				var sp := fposmod(_time_acc * (0.20 + float(si) * 0.03) + ph + float(si) * 0.33, 1.0)
				sm.position = Vector3(sin(_time_acc * 1.1 + float(si) * 2.0) * (0.14 + sp * 0.55) + sp * 0.45, 1.55 + sp * 3.8, cos(_time_acc * 0.9 + float(si) * 1.6) * (0.14 + sp * 0.45))
				var ss := lerpf(0.75, 2.85, sp) * (1.0 - smoothstep(0.65, 1.0, sp))
				sm.scale = Vector3.ONE * maxf(ss, 0.02)
