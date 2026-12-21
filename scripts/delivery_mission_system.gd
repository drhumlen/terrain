class_name DeliveryMissionSystem
extends Node3D

signal mission_completed()

enum Phase {
	FIND_TREE,
	DELIVER,
	COMPLETE,
}

const STOP_NAMES: Array[String] = [
	"Frostpeak Outpost",
	"Glacier Ridge",
	"Timberline Crossing",
	"Pine Valley",
	"Harbor Village",
]

const STOP_PROGRESS: Array[float] = [0.72, 0.56, 0.40, 0.25, 0.11]
const TOTAL_PRESENTS: int = 12

const GIFT_PALETTES: Array[Array] = [
	[Color(0.88, 0.14, 0.20), Color(1.0, 0.82, 0.28)], # Crimson & Gold
	[Color(0.10, 0.54, 0.28), Color(0.98, 0.92, 0.78)], # Emerald & Cream
	[Color(0.16, 0.36, 0.84), Color(0.88, 0.94, 1.0)],  # Sapphire & Silver
	[Color(0.94, 0.95, 0.98), Color(0.92, 0.16, 0.24)], # Ivory & Ruby
	[Color(0.56, 0.20, 0.76), Color(1.0, 0.84, 0.32)],  # Plum & Gold
	[Color(0.08, 0.62, 0.66), Color(0.96, 0.56, 0.26)], # Teal & Copper
]

var phase: int = Phase.FIND_TREE
var presents_collected: int = 0
var stops_delivered: int = 0
var _complete_timer: float = 0.0
var _anim_time: float = 0.0

var _terrain: TerrainGenerator
var _player: Node3D
var _audio: AudioSystem
var _fireworks: FireworkSystem

var _tree_root: Node3D
var _star_node: Node3D
var _tree_pos: Vector3 = Vector3.ZERO
var _tree_lights_mat: ShaderMaterial
var _tree_snow_mat: ShaderMaterial
var _tree_orn_mat: ShaderMaterial
var _tree_bulb_mesh: SphereMesh
var _tree_icicle_mesh: CylinderMesh
var _hero_lights: Array[OmniLight3D] = []

var _presents: Array[Dictionary] = []
var _stops: Array[Dictionary] = []
var _beam_mat_active: StandardMaterial3D
var _beam_mat_done: StandardMaterial3D


func setup(terrain: TerrainGenerator, player: Node3D, audio_sys: AudioSystem, fireworks: FireworkSystem) -> void:
	_terrain = terrain
	_player = player
	_audio = audio_sys
	_fireworks = fireworks
	_ensure_shared_assets()


func _ensure_shared_assets() -> void:
	if _tree_bulb_mesh == null:
		_tree_bulb_mesh = SphereMesh.new()
		_tree_bulb_mesh.radius = 0.16
		_tree_bulb_mesh.height = 0.32
		_tree_bulb_mesh.radial_segments = 7
		_tree_bulb_mesh.rings = 5
	if _tree_icicle_mesh == null:
		_tree_icicle_mesh = CylinderMesh.new()
		_tree_icicle_mesh.top_radius = 0.075
		_tree_icicle_mesh.bottom_radius = 0.006
		_tree_icicle_mesh.height = 0.62
		_tree_icicle_mesh.radial_segments = 6

	if _tree_lights_mat == null:
		_tree_lights_mat = ShaderMaterial.new()
		_tree_lights_mat.shader = load("res://shaders/christmas_lights.gdshader") as Shader
		_tree_lights_mat.set_shader_parameter("glow_factor", 1.15)
	if _tree_orn_mat == null:
		_tree_orn_mat = ShaderMaterial.new()
		_tree_orn_mat.shader = load("res://shaders/ornament_glitter.gdshader") as Shader
		_tree_orn_mat.set_shader_parameter("glow_factor", 0.95)
	if _tree_snow_mat == null:
		_tree_snow_mat = ShaderMaterial.new()
		_tree_snow_mat.shader = load("res://shaders/tree_snow.gdshader") as Shader
		_tree_snow_mat.set_shader_parameter("snow_glitter_intensity", 1.2)

	if _beam_mat_active == null:
		_beam_mat_active = StandardMaterial3D.new()
		_beam_mat_active.albedo_color = Color(1.0, 0.84, 0.36, 0.14)
		_beam_mat_active.emission_enabled = true
		_beam_mat_active.emission = Color(1.0, 0.78, 0.28)
		_beam_mat_active.emission_energy_multiplier = 2.6
		_beam_mat_active.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_beam_mat_active.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_beam_mat_active.cull_mode = BaseMaterial3D.CULL_DISABLED

	if _beam_mat_done == null:
		_beam_mat_done = StandardMaterial3D.new()
		_beam_mat_done.albedo_color = Color(0.42, 0.96, 0.62, 0.05)
		_beam_mat_done.emission_enabled = true
		_beam_mat_done.emission = Color(0.42, 0.96, 0.62)
		_beam_mat_done.emission_energy_multiplier = 1.1
		_beam_mat_done.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_beam_mat_done.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_beam_mat_done.cull_mode = BaseMaterial3D.CULL_DISABLED


func clear_all() -> void:
	if _tree_root != null and is_instance_valid(_tree_root):
		_tree_root.queue_free()
	_tree_root = null
	_star_node = null
	_hero_lights.clear()

	for p: Dictionary in _presents:
		var n: Node = p.get("node")
		if is_instance_valid(n):
			n.queue_free()
	_presents.clear()

	for s: Dictionary in _stops:
		var n: Node = s.get("node")
		if is_instance_valid(n):
			n.queue_free()
	_stops.clear()

	phase = Phase.FIND_TREE
	presents_collected = 0
	stops_delivered = 0
	_complete_timer = 0.0


func populate(terrain: TerrainGenerator) -> void:
	_terrain = terrain
	_ensure_shared_assets()
	clear_all()

	_tree_pos = terrain.get_north_pole_position()
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain.noise_seed * 9157 + 443

	_build_giant_christmas_tree(_tree_pos, rng)
	_spawn_presents_under_tree(_tree_pos, rng)
	_build_delivery_stops(terrain, rng)


func update_lighting(sun_dir: Vector3, sun_col: Color, glow_factor: float) -> void:
	if _tree_snow_mat != null:
		_tree_snow_mat.set_shader_parameter("sun_direction", sun_dir)
		_tree_snow_mat.set_shader_parameter("sun_color", sun_col)
	if _tree_lights_mat != null:
		_tree_lights_mat.set_shader_parameter("glow_factor", clampf(0.55 + glow_factor * 0.95, 0.55, 1.8))
	if _tree_orn_mat != null:
		_tree_orn_mat.set_shader_parameter("glow_factor", clampf(0.45 + glow_factor * 0.85, 0.45, 1.5))
	for hl: OmniLight3D in _hero_lights:
		if is_instance_valid(hl):
			hl.light_energy = 1.6 + glow_factor * 2.8


func _build_giant_christmas_tree(pos: Vector3, rng: RandomNumberGenerator) -> void:
	_tree_root = Node3D.new()
	_tree_root.name = "NorthPoleChristmasTree"
	_tree_root.position = pos - Vector3(0.0, 0.45, 0.0)
	add_child(_tree_root)

	# Generate a lush, tall multi-whorl holiday pine and scale it into a towering ~38m landmark!
	var tree_data: Dictionary = {}
	for _try in range(8):
		tree_data = TreeGenerator.generate_tree_data(rng, TreeGenerator.TreeType.PINE, {
			"has_snow": true,
			"is_christmas": true,
			"is_frosted": false,
		})
		if float(tree_data["height"]) >= 16.0:
			break

	var raw_h := maxf(float(tree_data["height"]), 8.0)
	var target_h := 38.0
	var sc := target_h / raw_h
	var sc_vec := Vector3.ONE * sc

	# Bark material
	var bark_tex := TextureGenerator.get_bark_textures()
	var wood_mat := StandardMaterial3D.new()
	wood_mat.vertex_color_use_as_albedo = true
	wood_mat.albedo_texture = bark_tex["albedo"]
	wood_mat.normal_enabled = true
	wood_mat.normal_texture = bark_tex["normal"]
	wood_mat.normal_scale = 1.25
	wood_mat.uv1_triplanar = true
	wood_mat.uv1_scale = Vector3(0.28, 0.28, 0.28)
	wood_mat.roughness = 0.92

	# Foliage material
	var fol_tex := TextureGenerator.get_foliage_textures()
	var fol_mat := StandardMaterial3D.new()
	fol_mat.vertex_color_use_as_albedo = true
	fol_mat.albedo_texture = fol_tex["albedo"]
	fol_mat.normal_enabled = true
	fol_mat.normal_texture = fol_tex["normal"]
	fol_mat.normal_scale = 0.85
	fol_mat.uv1_triplanar = true
	fol_mat.uv1_scale = Vector3(0.42, 0.42, 0.42)
	fol_mat.roughness = 0.82
	fol_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var wood_mi := MeshInstance3D.new()
	wood_mi.mesh = tree_data["wood_mesh"]
	wood_mi.scale = sc_vec
	wood_mi.material_override = wood_mat
	wood_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_tree_root.add_child(wood_mi)

	var fol_mi := MeshInstance3D.new()
	fol_mi.mesh = tree_data["foliage_mesh"]
	fol_mi.scale = sc_vec
	fol_mi.material_override = fol_mat
	fol_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_tree_root.add_child(fol_mi)

	if tree_data["snow_mesh"] != null:
		var snow_mi := MeshInstance3D.new()
		snow_mi.mesh = tree_data["snow_mesh"]
		snow_mi.scale = sc_vec
		snow_mi.material_override = _tree_snow_mat
		snow_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tree_root.add_child(snow_mi)

	# Festive rainbow-gold string lights, glossy baubles, sparkling tinsel & crystal icicles!
	var bulb_colors: Array[Color] = [
		Color(1.0, 0.82, 0.28),
		Color(1.0, 0.20, 0.20),
		Color(0.22, 0.90, 0.44),
		Color(0.32, 0.72, 1.0),
		Color(1.0, 0.96, 0.84),
	]
	var orn_colors: Array[Color] = [
		Color(0.95, 0.14, 0.20),
		Color(1.0, 0.82, 0.26),
		Color(0.16, 0.74, 0.98),
		Color(0.96, 0.94, 0.90),
		Color(0.74, 0.30, 0.96),
	]

	var light_pts: Array[Vector3] = tree_data["light_points"]
	var lmm := MultiMesh.new()
	lmm.transform_format = MultiMesh.TRANSFORM_3D
	lmm.use_custom_data = true
	lmm.mesh = _tree_bulb_mesh
	lmm.instance_count = light_pts.size()
	for i in range(light_pts.size()):
		var p := light_pts[i] * sc
		var s := rng.randf_range(1.15, 1.85)
		lmm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), p))
		var c := bulb_colors[i % bulb_colors.size()]
		lmm.set_instance_custom_data(i, Color(c.r, c.g, c.b, rng.randf()))
	var lmi := MultiMeshInstance3D.new()
	lmi.multimesh = lmm
	lmi.material_override = _tree_lights_mat
	lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tree_root.add_child(lmi)

	var orn_pts: Array[Vector3] = tree_data["ornament_points"]
	var omm := MultiMesh.new()
	omm.transform_format = MultiMesh.TRANSFORM_3D
	omm.use_custom_data = true
	omm.mesh = _tree_bulb_mesh
	omm.instance_count = orn_pts.size()
	for i in range(orn_pts.size()):
		var p := orn_pts[i] * sc
		var s := rng.randf_range(1.85, 2.75)
		omm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), p))
		var c := orn_colors[i % orn_colors.size()]
		omm.set_instance_custom_data(i, Color(c.r, c.g, c.b, rng.randf()))
	var omi := MultiMeshInstance3D.new()
	omi.multimesh = omm
	omi.material_override = _tree_orn_mat
	omi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tree_root.add_child(omi)

	var tinsel_pts: Array[Vector3] = tree_data["tinsel_points"]
	var tmm := MultiMesh.new()
	tmm.transform_format = MultiMesh.TRANSFORM_3D
	tmm.use_custom_data = true
	tmm.mesh = _tree_bulb_mesh
	tmm.instance_count = tinsel_pts.size()
	for i in range(tinsel_pts.size()):
		var p := tinsel_pts[i] * sc
		var s := rng.randf_range(0.85, 1.35)
		tmm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), p))
		var tc := Color(1.0, 0.86, 0.36) if (i % 2 == 0) else Color(0.90, 0.95, 1.0)
		tmm.set_instance_custom_data(i, Color(tc.r, tc.g, tc.b, rng.randf()))
	var tmi := MultiMeshInstance3D.new()
	tmi.multimesh = tmm
	tmi.material_override = _tree_orn_mat
	tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tree_root.add_child(tmi)

	var ic_pts: Array[Vector3] = tree_data["icicle_points"]
	var imm := MultiMesh.new()
	imm.transform_format = MultiMesh.TRANSFORM_3D
	imm.use_custom_data = true
	imm.mesh = _tree_icicle_mesh
	imm.instance_count = ic_pts.size()
	for i in range(ic_pts.size()):
		var p := ic_pts[i] * sc
		var s := rng.randf_range(1.2, 2.2)
		imm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), p))
		imm.set_instance_custom_data(i, Color(0.88, 0.96, 1.0, rng.randf()))
	var imi := MultiMeshInstance3D.new()
	imi.multimesh = imm
	imi.material_override = _tree_orn_mat
	imi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tree_root.add_child(imi)

	# Massive rotating golden 5-point Star of Bethlehem crowning the giant tree!
	var top_pt: Vector3 = (tree_data["top_pos"] as Vector3) * sc + Vector3(0.0, 1.6, 0.0)
	_star_node = _build_giant_star(top_pt)
	_tree_root.add_child(_star_node)

	# Soft soaring golden skyward beacon rising from the star so you spot the tree across the tundra!
	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.55
	bm.bottom_radius = 2.0
	bm.height = 360.0
	beam.mesh = bm
	beam.material_override = _beam_mat_active
	beam.position = top_pt + Vector3(0.0, 180.0, 0.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tree_root.add_child(beam)

	# Cozy golden lighting bathing the tree canopy & the mound of presents below
	var base_glow := OmniLight3D.new()
	base_glow.light_color = Color(1.0, 0.80, 0.44)
	base_glow.omni_range = 42.0
	base_glow.omni_attenuation = 1.2
	base_glow.light_energy = 4.2
	base_glow.shadow_enabled = false
	base_glow.position = Vector3(0.0, 6.2, 0.0)
	_tree_root.add_child(base_glow)
	_hero_lights.append(base_glow)

	var mid_glow := OmniLight3D.new()
	mid_glow.light_color = Color(1.0, 0.72, 0.42)
	mid_glow.omni_range = 46.0
	mid_glow.omni_attenuation = 1.25
	mid_glow.light_energy = 3.6
	mid_glow.shadow_enabled = false
	mid_glow.position = Vector3(0.0, target_h * 0.54, 0.0)
	_tree_root.add_child(mid_glow)
	_hero_lights.append(mid_glow)

	var top_glow := OmniLight3D.new()
	top_glow.light_color = Color(1.0, 0.88, 0.46)
	top_glow.omni_range = 65.0
	top_glow.omni_attenuation = 1.15
	top_glow.light_energy = 5.5
	top_glow.shadow_enabled = false
	top_glow.position = top_pt
	_tree_root.add_child(top_glow)
	_hero_lights.append(top_glow)


func _build_giant_star(pos: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points := 5
	var outer_r := 2.4
	var inner_r := 1.02
	var depth := 0.56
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

	var star_mat := StandardMaterial3D.new()
	star_mat.albedo_color = Color(1.0, 0.90, 0.40)
	star_mat.emission_enabled = true
	star_mat.emission = Color(1.0, 0.80, 0.24)
	star_mat.emission_energy_multiplier = 4.6
	star_mat.metallic = 0.72
	star_mat.roughness = 0.16

	var star_mi := MeshInstance3D.new()
	star_mi.mesh = st.commit()
	star_mi.material_override = star_mat
	star_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(star_mi)
	return holder


func _build_gift_box_node(box_size: Vector3, wrap_col: Color, ribbon_col: Color, emissive_boost: float = 0.35) -> Node3D:
	var root := Node3D.new()

	var wrap_mat := StandardMaterial3D.new()
	wrap_mat.albedo_color = wrap_col
	wrap_mat.roughness = 0.36
	wrap_mat.metallic = 0.12
	wrap_mat.emission_enabled = true
	wrap_mat.emission = wrap_col
	wrap_mat.emission_energy_multiplier = emissive_boost

	var rib_mat := StandardMaterial3D.new()
	rib_mat.albedo_color = ribbon_col
	rib_mat.roughness = 0.20
	rib_mat.metallic = 0.68
	rib_mat.emission_enabled = true
	rib_mat.emission = ribbon_col
	rib_mat.emission_energy_multiplier = emissive_boost * 1.45

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box_size
	body.mesh = bm
	body.material_override = wrap_mat
	body.position = Vector3(0.0, box_size.y * 0.5, 0.0)
	root.add_child(body)

	var rib_w := minf(box_size.x, box_size.z) * 0.18
	var rib_x := MeshInstance3D.new()
	var rxm := BoxMesh.new()
	rxm.size = Vector3(box_size.x + 0.03, box_size.y + 0.03, rib_w)
	rib_x.mesh = rxm
	rib_x.material_override = rib_mat
	rib_x.position = Vector3(0.0, box_size.y * 0.5, 0.0)
	root.add_child(rib_x)

	var rib_z := MeshInstance3D.new()
	var rzm := BoxMesh.new()
	rzm.size = Vector3(rib_w, box_size.y + 0.03, box_size.z + 0.03)
	rib_z.mesh = rzm
	rib_z.material_override = rib_mat
	rib_z.position = Vector3(0.0, box_size.y * 0.5, 0.0)
	root.add_child(rib_z)

	# Crisp bow loops sitting on top of the wrapped gift!
	for i in range(4):
		var loop := MeshInstance3D.new()
		var lm := TorusMesh.new()
		lm.inner_radius = rib_w * 0.35
		lm.outer_radius = rib_w * 1.05
		lm.rings = 10
		lm.ring_segments = 6
		loop.mesh = lm
		loop.material_override = rib_mat
		var a := float(i) * PI * 0.5 + PI * 0.25
		loop.position = Vector3(cos(a) * rib_w * 0.65, box_size.y + rib_w * 0.58, sin(a) * rib_w * 0.65)
		loop.rotation = Vector3(sin(a) * 0.55, a, cos(a) * 0.55)
		root.add_child(loop)

	return root


func _spawn_presents_under_tree(pos: Vector3, rng: RandomNumberGenerator) -> void:
	for i in range(TOTAL_PRESENTS):
		var angle := (float(i) / float(TOTAL_PRESENTS)) * TAU + rng.randf_range(-0.14, 0.14)
		var ring_r := rng.randf_range(3.6, 8.6) if (i % 3 != 0) else rng.randf_range(4.2, 6.2)
		var px := pos.x + cos(angle) * ring_r
		var pz := pos.z + sin(angle) * ring_r
		var py := _terrain.get_height_at(px, pz)
		var sz := Vector3(rng.randf_range(0.95, 1.65), rng.randf_range(0.75, 1.45), rng.randf_range(0.95, 1.65))
		var pal: Array = GIFT_PALETTES[i % GIFT_PALETTES.size()]
		var node := _build_gift_box_node(sz, pal[0], pal[1], 0.42)
		node.position = Vector3(px, py + 0.05, pz)
		node.rotation.y = rng.randf_range(0.0, TAU)
		add_child(node)
		_presents.append({
			"node": node,
			"base_pos": node.position,
			"phase": rng.randf() * TAU,
			"state": 0, # 0 = sitting under tree, 1 = flying to player, 2 = collected
			"fly_t": 0.0,
			"fly_delay": 0.0,
		})


func _find_stop_spot(terrain: TerrainGenerator, target_north_t: float, rng: RandomNumberGenerator) -> Vector3:
	var half_l := terrain.get_half_length()
	var base_z := half_l - target_north_t * terrain.terrain_length
	var best_pos := Vector3(0.0, terrain.water_level + 8.0, base_z)
	var best_score := -9999.0

	for _i in range(42):
		var cx := rng.randf_range(-115.0, 115.0)
		var cz := base_z + rng.randf_range(-120.0, 120.0)
		var cy := terrain.get_height_at(cx, cz)
		var h_above := cy - terrain.water_level
		if h_above < 3.4 or h_above > terrain.height_scale * 0.56:
			continue
		var norm := terrain.get_normal_at(cx, cz)
		var score := norm.y * 10.0 - absf(cx) * 0.015 - absf(cz - base_z) * 0.008
		if score > best_score:
			best_score = score
			best_pos = Vector3(cx, cy, cz)
	return best_pos


func _build_delivery_stops(terrain: TerrainGenerator, rng: RandomNumberGenerator) -> void:
	for i in range(STOP_NAMES.size()):
		var stop_pos := _find_stop_spot(terrain, STOP_PROGRESS[i], rng)
		var root := Node3D.new()
		root.name = "DeliveryStop_%d" % i
		root.position = stop_pos
		add_child(root)

		# Festive candy-cane & lantern drop-off ring on the ground
		var pad_r := 6.6
		var post_red := StandardMaterial3D.new()
		post_red.albedo_color = Color(0.92, 0.16, 0.22)
		post_red.roughness = 0.28
		var post_white := StandardMaterial3D.new()
		post_white.albedo_color = Color(0.98, 0.98, 1.0)
		post_white.roughness = 0.30
		var gold_mat := StandardMaterial3D.new()
		gold_mat.albedo_color = Color(1.0, 0.86, 0.34)
		gold_mat.emission_enabled = true
		gold_mat.emission = Color(1.0, 0.78, 0.26)
		gold_mat.emission_energy_multiplier = 3.2

		for k in range(8):
			var a := (float(k) / 8.0) * TAU
			var lx := cos(a) * pad_r
			var lz := sin(a) * pad_r
			var ly := terrain.get_height_at(stop_pos.x + lx, stop_pos.z + lz) - stop_pos.y
			var stake := MeshInstance3D.new()
			var sm := CylinderMesh.new()
			sm.top_radius = 0.12
			sm.bottom_radius = 0.14
			sm.height = 1.65
			stake.mesh = sm
			stake.material_override = post_red if (k % 2 == 0) else post_white
			stake.position = Vector3(lx, ly + 0.78, lz)
			root.add_child(stake)

			var cap := MeshInstance3D.new()
			var cm := SphereMesh.new()
			cm.radius = 0.20
			cm.height = 0.40
			cap.mesh = cm
			cap.material_override = gold_mat
			cap.position = Vector3(lx, ly + 1.68, lz)
			root.add_child(cap)

		# Center wooden delivery signpost with warm glowing lantern
		var post_mat := StandardMaterial3D.new()
		post_mat.albedo_color = Color(0.32, 0.20, 0.12)
		post_mat.roughness = 0.9
		var pole := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.16
		pm.bottom_radius = 0.22
		pm.height = 4.6
		pole.mesh = pm
		pole.material_override = post_mat
		pole.position = Vector3(0.0, 2.25, 0.0)
		root.add_child(pole)

		# Tall beacon beam (hidden until presents are picked up!)
		var beam := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.42
		bm.bottom_radius = 1.45
		bm.height = 240.0
		beam.mesh = bm
		beam.material_override = _beam_mat_active
		beam.position = Vector3(0.0, 120.0, 0.0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.visible = false
		root.add_child(beam)

		# Floating golden gift icon spinning high above active drop-offs so you spot it gliding!
		var marker_gift := _build_gift_box_node(Vector3(1.85, 1.55, 1.85), Color(0.95, 0.18, 0.26), Color(1.0, 0.84, 0.30), 1.45)
		marker_gift.position = Vector3(0.0, 7.6, 0.0)
		marker_gift.visible = false
		root.add_child(marker_gift)

		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.82, 0.42)
		light.omni_range = 32.0
		light.omni_attenuation = 1.3
		light.light_energy = 1.6
		light.shadow_enabled = false
		light.position = Vector3(0.0, 4.8, 0.0)
		root.add_child(light)

		# Ground glowing ring indicator
		var ring_mat := StandardMaterial3D.new()
		ring_mat.albedo_color = Color(1.0, 0.82, 0.30, 0.55)
		ring_mat.emission_enabled = true
		ring_mat.emission = Color(1.0, 0.76, 0.24)
		ring_mat.emission_energy_multiplier = 2.4
		ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var ring := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = pad_r - 0.35
		rm.outer_radius = pad_r + 0.18
		rm.rings = 32
		rm.ring_segments = 8
		ring.mesh = rm
		ring.material_override = ring_mat
		ring.position = Vector3(0.0, 0.38, 0.0)
		ring.visible = false
		root.add_child(ring)

		_stops.append({
			"name": STOP_NAMES[i],
			"pos": stop_pos,
			"node": root,
			"beam": beam,
			"marker": marker_gift,
			"ring": ring,
			"light": light,
			"delivered": false,
		})


func _activate_delivery_phase() -> void:
	if phase != Phase.FIND_TREE:
		return
	phase = Phase.DELIVER
	for s: Dictionary in _stops:
		(s["beam"] as MeshInstance3D).visible = true
		(s["marker"] as Node3D).visible = true
		(s["ring"] as MeshInstance3D).visible = true
		(s["light"] as OmniLight3D).light_energy = 4.6
	if _audio != null:
		_audio.play_shard_pickup(0, false)
		_audio.play_shard_pickup(3, true)
		_audio.play_shard_pickup(5, false)
		_audio.play_shard_pickup(7, true)
	print("Presents gathered! Deliver them to all %d marked locations back south!" % _stops.size())


func _deliver_stop(s: Dictionary, idx: int) -> void:
	s["delivered"] = true
	stops_delivered += 1

	var beam: MeshInstance3D = s["beam"]
	beam.material_override = _beam_mat_done
	(s["marker"] as Node3D).visible = false
	(s["ring"] as MeshInstance3D).visible = false
	var light: OmniLight3D = s["light"]
	light.light_color = Color(0.50, 1.0, 0.72)
	light.light_energy = 3.2

	# Drop off a cheerful pile of wrapped presents visibly right under the signpost!
	var root: Node3D = s["node"]
	var rng := RandomNumberGenerator.new()
	rng.seed = (_terrain.noise_seed if _terrain != null else 1) * 771 + idx * 97
	for g in range(3):
		var a := float(g) * (TAU / 3.0) + rng.randf_range(-0.2, 0.2)
		var r := rng.randf_range(1.25, 2.35)
		var gx := cos(a) * r
		var gz := sin(a) * r
		var gy := _terrain.get_height_at((s["pos"] as Vector3).x + gx, (s["pos"] as Vector3).z + gz) - (s["pos"] as Vector3).y
		var pal: Array = GIFT_PALETTES[(idx * 2 + g) % GIFT_PALETTES.size()]
		var sz := Vector3(rng.randf_range(0.9, 1.35), rng.randf_range(0.75, 1.25), rng.randf_range(0.9, 1.35))
		var gift := _build_gift_box_node(sz, pal[0], pal[1], 0.55)
		gift.position = Vector3(gx, gy + 0.04, gz)
		gift.rotation.y = rng.randf_range(0.0, TAU)
		root.add_child(gift)

	if _audio != null:
		_audio.play_shard_pickup(2, false)
		_audio.play_shard_pickup(5, true)
		_audio.play_shard_pickup(7, false)
	if _fireworks != null:
		_fireworks.launch([Color(0.95, 0.18, 0.26), Color(1.0, 0.84, 0.28), Color(0.24, 0.92, 0.52)])

	if stops_delivered >= _stops.size():
		phase = Phase.COMPLETE
		_complete_timer = 4.8
		if _fireworks != null:
			_fireworks.launch([Color(1.0, 0.86, 0.30), Color(0.95, 0.20, 0.32)])
			_fireworks.launch([Color(0.24, 0.94, 0.58), Color(0.42, 0.78, 1.0)])
		print("All Christmas presents delivered! Celebrating before the next seed...")


func _process(delta: float) -> void:
	_anim_time += delta

	if _star_node != null and is_instance_valid(_star_node):
		_star_node.rotation.y += delta * 0.65

	if _player == null or _terrain == null:
		return

	var p_pos := _player.global_position

	# Animate & magnetize presents under the North Pole Christmas tree!
	var dist_to_tree := Vector2(p_pos.x - _tree_pos.x, p_pos.z - _tree_pos.z).length()
	var sweep_triggered := (phase == Phase.FIND_TREE and dist_to_tree < 10.5 and absf(p_pos.y - _tree_pos.y) < 18.0)

	var newly_queued := 0
	for p: Dictionary in _presents:
		var st := int(p["state"])
		var node: Node3D = p["node"]
		if not is_instance_valid(node):
			continue

		if st == 0:
			var base_p: Vector3 = p["base_pos"]
			node.position.y = base_p.y + sin(_anim_time * 2.2 + float(p["phase"])) * 0.08
			if sweep_triggered or p_pos.distance_to(base_p) < 5.5:
				p["state"] = 1
				p["fly_delay"] = float(newly_queued) * 0.09
				p["fly_t"] = 0.0
				newly_queued += 1
		elif st == 1:
			var delay := float(p["fly_delay"])
			if delay > 0.0:
				p["fly_delay"] = delay - delta
				continue
			var ft := float(p["fly_t"]) + delta * 1.95
			p["fly_t"] = ft
			var base_p: Vector3 = p["base_pos"]
			var target := p_pos + Vector3(0.0, 1.35, 0.0)
			var t_e := clampf(ft, 0.0, 1.0)
			var arc_y := sin(t_e * PI) * 2.8
			node.position = base_p.lerp(target, t_e * t_e) + Vector3(0.0, arc_y, 0.0)
			node.rotation.y += delta * 9.0
			node.scale = Vector3.ONE * lerpf(1.0, 0.22, t_e)
			if ft >= 1.0:
				p["state"] = 2
				node.visible = false
				presents_collected += 1
				if _audio != null:
					_audio.play_shard_pickup(presents_collected % 8, presents_collected % 2 == 0)
				if presents_collected >= TOTAL_PRESENTS and phase == Phase.FIND_TREE:
					_activate_delivery_phase()

	# Spin floating markers & check drop-off arrivals
	for i in range(_stops.size()):
		var s: Dictionary = _stops[i]
		if bool(s["delivered"]):
			continue
		var mk: Node3D = s["marker"]
		if mk.visible:
			mk.rotation.y += delta * 1.35
			mk.position.y = 7.6 + sin(_anim_time * 2.6 + float(i)) * 0.65
		if phase == Phase.DELIVER:
			var sp: Vector3 = s["pos"]
			var hd := Vector2(p_pos.x - sp.x, p_pos.z - sp.z).length()
			if hd < 8.5 and absf(p_pos.y - sp.y) < 16.0:
				_deliver_stop(s, i)

	if phase == Phase.COMPLETE:
		_complete_timer -= delta
		if _complete_timer <= 0.0:
			emit_signal("mission_completed")


func get_compass_targets() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if phase == Phase.FIND_TREE:
		out.append({"pos": _tree_pos, "label": "N-POLE", "color": Color(1.0, 0.90, 0.36)})
	elif phase == Phase.DELIVER:
		for s: Dictionary in _stops:
			if not bool(s["delivered"]):
				out.append({"pos": s["pos"], "label": str(s["name"]), "color": Color(1.0, 0.36, 0.42)})
	return out


func get_mission_status() -> Dictionary:
	if phase == Phase.FIND_TREE:
		if presents_collected > 0:
			return {
				"text": "North Pole Gifts: %d / %d" % [presents_collected, TOTAL_PRESENTS],
				"color": Color(1.0, 0.88, 0.44),
			}
		return {
			"text": "Reach the North Pole Tree",
			"color": Color(0.96, 0.88, 0.56),
		}
	elif phase == Phase.DELIVER:
		var remaining := _stops.size() - stops_delivered
		return {
			"text": "Deliver Gifts: %d / %d stops  (%d left)" % [stops_delivered, _stops.size(), remaining],
			"color": Color(1.0, 0.68, 0.54),
		}
	else:
		return {
			"text": "All Gifts Delivered! Next World...",
			"color": Color(0.56, 0.98, 0.68),
		}
