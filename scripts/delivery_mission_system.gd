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
var _forward_props_root: Node3D
var _forward_built: bool = false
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
var _joy_particles: Array[Dictionary] = []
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
	if _forward_props_root != null and is_instance_valid(_forward_props_root):
		_forward_props_root.queue_free()
	_forward_props_root = null
	_forward_built = false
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

	for jp: Dictionary in _joy_particles:
		var n: Node = jp.get("node")
		if is_instance_valid(n):
			n.queue_free()
	_joy_particles.clear()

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
	_spawn_santa_snowmen(_tree_pos, rng)
	_spawn_presents_under_tree(_tree_pos, rng)
	# Delivery corridor & stops are generated lazily ahead of the North Pole as you arrive!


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
			"festive_level": 1.0,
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

	# Massive rotating golden 5-point Star of Bethlehem crowning the giant tree (no skyward cylinder!)
	var top_pt: Vector3 = (tree_data["top_pos"] as Vector3) * sc + Vector3(0.0, 1.6, 0.0)
	_star_node = _build_giant_star(top_pt)
	_tree_root.add_child(_star_node)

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
	top_glow.light_color = Color(1.0, 0.90, 0.50)
	top_glow.omni_range = 85.0
	top_glow.omni_attenuation = 1.1
	top_glow.light_energy = 9.0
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
	var outer_r := 3.15
	var inner_r := 1.35
	var depth := 0.72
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
	star_mat.albedo_color = Color(1.0, 0.94, 0.56)
	star_mat.emission_enabled = true
	star_mat.emission = Color(1.0, 0.84, 0.30)
	star_mat.emission_energy_multiplier = 9.5
	star_mat.metallic = 0.68
	star_mat.roughness = 0.14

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


func _spawn_santa_snowmen(pos: Vector3, rng: RandomNumberGenerator) -> void:
	# 7 cheerful snowmen wearing bright red Santa hats with fluffy white trim & pom-poms!
	var snow_mat := _make_mat(Color(0.95, 0.97, 1.0), 0.82)
	var hat_red := _make_mat(Color(0.90, 0.14, 0.18), 0.72)
	var trim_wht := _make_mat(Color(0.98, 0.98, 1.0), 0.92)
	var coal_mat := _make_mat(Color(0.08, 0.08, 0.10), 0.65)
	var carrot_mat := _make_mat(Color(0.98, 0.44, 0.08), 0.72)
	var wood_mat := _make_mat(Color(0.32, 0.20, 0.12), 0.92)
	var scarf_cols: Array[Color] = [
		Color(0.88, 0.16, 0.22), Color(0.14, 0.56, 0.28),
		Color(0.18, 0.44, 0.86), Color(0.92, 0.66, 0.14),
	]

	var count := 7
	for i in range(count):
		var a := (float(i) / float(count)) * TAU + rng.randf_range(-0.18, 0.18)
		var dist := rng.randf_range(10.5, 16.0)
		var sx := pos.x + cos(a) * dist
		var sz := pos.z + sin(a) * dist
		var sy := _terrain.get_height_at(sx, sz)
		var sc := rng.randf_range(0.95, 1.42)

		var sm := Node3D.new()
		sm.position = Vector3(sx, sy - 0.1, sz) - _tree_root.position
		sm.rotation.y = atan2(-(pos.x - sx), -(pos.z - sz)) + rng.randf_range(-0.45, 0.45)
		sm.scale = Vector3.ONE * sc
		_tree_root.add_child(sm)

		# Three stacked plump snowballs
		var b0 := SphereMesh.new(); b0.radius = 0.72; b0.height = 1.38
		_add_part(sm, b0, snow_mat, Vector3(0.0, 0.62, 0.0))
		var b1 := SphereMesh.new(); b1.radius = 0.52; b1.height = 1.00
		_add_part(sm, b1, snow_mat, Vector3(0.0, 1.56, 0.0))
		var b2 := SphereMesh.new(); b2.radius = 0.36; b2.height = 0.70
		_add_part(sm, b2, snow_mat, Vector3(0.0, 2.26, 0.0))

		# Cozy scarf around neck
		var scarf_mat := _make_mat(scarf_cols[i % scarf_cols.size()], 0.78)
		var scf := TorusMesh.new(); scf.inner_radius = 0.25; scf.outer_radius = 0.36
		_add_part(sm, scf, scarf_mat, Vector3(0.0, 1.98, 0.0))
		var stail := BoxMesh.new(); stail.size = Vector3(0.14, 0.56, 0.06)
		_add_part(sm, stail, scarf_mat, Vector3(0.18, 1.72, -0.32), Vector3(0.18, 0.0, -0.22))

		# Carrot nose, coal eyes, smile & torso buttons
		var nose := CylinderMesh.new(); nose.top_radius = 0.012; nose.bottom_radius = 0.06; nose.height = 0.38
		_add_part(sm, nose, carrot_mat, Vector3(0.0, 2.26, -0.44), Vector3(-PI * 0.5, 0.0, 0.0))
		var eye_m := SphereMesh.new(); eye_m.radius = 0.046; eye_m.height = 0.092
		_add_part(sm, eye_m, coal_mat, Vector3(-0.13, 2.38, -0.31))
		_add_part(sm, eye_m, coal_mat, Vector3(0.13, 2.38, -0.31))
		var btn_m := SphereMesh.new(); btn_m.radius = 0.055; btn_m.height = 0.11
		for bi in range(3):
			_add_part(sm, btn_m, coal_mat, Vector3(0.0, 1.76 - float(bi) * 0.24, -0.49))

		# Twig arms waving happily
		var arm_m := CylinderMesh.new(); arm_m.top_radius = 0.025; arm_m.bottom_radius = 0.042; arm_m.height = 0.92
		_add_part(sm, arm_m, wood_mat, Vector3(-0.78, 1.72, 0.0), Vector3(0.0, 0.0, 1.05))
		_add_part(sm, arm_m, wood_mat, Vector3(0.78, 1.72, 0.0), Vector3(0.0, 0.0, -1.05))

		# Classic bright red Santa hat with fluffy white brim & drooping pom-pom!
		var brim := TorusMesh.new(); brim.inner_radius = 0.26; brim.outer_radius = 0.38
		_add_part(sm, brim, trim_wht, Vector3(0.0, 2.53, 0.0), Vector3(0.08, 0.0, 0.06))
		var cone := CylinderMesh.new(); cone.top_radius = 0.04; cone.bottom_radius = 0.33; cone.height = 0.62
		_add_part(sm, cone, hat_red, Vector3(0.0, 2.82, 0.02), Vector3(0.16, 0.0, 0.14))
		var droop := CylinderMesh.new(); droop.top_radius = 0.035; droop.bottom_radius = 0.09; droop.height = 0.32
		_add_part(sm, droop, hat_red, Vector3(-0.14, 3.04, 0.12), Vector3(0.85, 0.0, 0.72))
		var pom := SphereMesh.new(); pom.radius = 0.10; pom.height = 0.20
		_add_part(sm, pom, trim_wht, Vector3(-0.26, 2.94, 0.24))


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


func _ensure_forward_world() -> void:
	if _forward_built or _terrain == null:
		return
	_forward_built = true
	_terrain.generate_forward_leg()
	var rng := RandomNumberGenerator.new()
	rng.seed = _terrain.noise_seed * 6421 + 919
	_build_forward_scenery(_terrain, rng)
	_build_delivery_stops(_terrain, rng)


func _build_forward_scenery(terrain: TerrainGenerator, rng: RandomNumberGenerator) -> void:
	_forward_props_root = Node3D.new()
	_forward_props_root.name = "ForwardLegScenery"
	add_child(_forward_props_root)

	var z_start := -terrain.get_half_length() - 28.0
	var z_end := terrain.get_min_z() + 45.0
	var half_w := terrain.get_half_width() * 0.88
	var water_y := terrain.water_level

	var bark_tex := TextureGenerator.get_bark_textures()
	var wood_mat := StandardMaterial3D.new()
	wood_mat.vertex_color_use_as_albedo = true
	wood_mat.albedo_texture = bark_tex["albedo"]
	wood_mat.normal_enabled = true
	wood_mat.normal_texture = bark_tex["normal"]
	wood_mat.uv1_triplanar = true
	wood_mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	wood_mat.roughness = 0.94

	var fol_tex := TextureGenerator.get_foliage_textures()
	var fol_mat := StandardMaterial3D.new()
	fol_mat.vertex_color_use_as_albedo = true
	fol_mat.albedo_texture = fol_tex["albedo"]
	fol_mat.normal_enabled = true
	fol_mat.normal_texture = fol_tex["normal"]
	fol_mat.uv1_triplanar = true
	fol_mat.uv1_scale = Vector3(0.75, 0.75, 0.75)
	fol_mat.roughness = 0.82
	fol_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var wood_batch := SurfaceTool.new(); wood_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fol_batch := SurfaceTool.new(); fol_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var snow_batch := SurfaceTool.new(); snow_batch.begin(Mesh.PRIMITIVE_TRIANGLES)

	var light_xforms: Array[Transform3D] = []
	var light_cols: Array[Color] = []
	var orn_xforms: Array[Transform3D] = []
	var orn_cols: Array[Color] = []
	var bulb_palette: Array[Color] = [
		Color(1.0, 0.80, 0.26), Color(1.0, 0.22, 0.20),
		Color(0.28, 0.88, 1.0), Color(0.96, 0.96, 0.88),
	]

	var placed := 0
	var attempts := 0
	while placed < 220 and attempts < 2200:
		attempts += 1
		var wx := rng.randf_range(-half_w, half_w)
		var wz := rng.randf_range(z_end, z_start)
		var wy := terrain.get_height_at(wx, wz)
		if wy < water_y + 1.8 or wy > water_y + terrain.height_scale * 0.64:
			continue
		if terrain.get_normal_at(wx, wz).y < 0.78:
			continue

		# Return delivery leg blooms into vibrant SPRING:
		#   deep winter near North Pole -> melting frost & pink sakura blossoms -> sunny spring broadleafs & lush green harbor!
		var nt := terrain.get_north_progress(wz)
		var festive_level := smoothstep(0.56, 0.90, nt)
		var has_snow := wy >= terrain.get_snow_line_at(wz) or nt > 0.64
		var is_sakura := (nt < 0.70 and nt > 0.12 and rng.randf() < lerpf(0.24, 0.48, sin(clampf((nt - 0.12) / 0.58, 0.0, 1.0) * PI)))
		var is_xmas := (not is_sakura) and (has_snow or nt > 0.62) and rng.randf() < lerpf(0.10, 0.96, festive_level)
		var t_type := TreeGenerator.TreeType.SAKURA_DEAD if is_sakura else (TreeGenerator.TreeType.BROADLEAF if (not has_snow and rng.randf() < 0.56) else TreeGenerator.TreeType.PINE)
		var tdata := TreeGenerator.generate_tree_data(rng, t_type, {
			"has_snow": has_snow,
			"is_christmas": is_xmas,
			"is_frosted": is_xmas and rng.randf() < lerpf(0.12, 0.74, nt),
			"festive_level": festive_level,
			"season_t": nt,
			"is_spring": true,
			"force_bare": false,
		})
		var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)), Vector3(wx, wy - 0.22, wz))
		TreeGenerator.append_mesh_to_st(wood_batch, tdata["wood_mesh"], xf)
		TreeGenerator.append_mesh_to_st(fol_batch, tdata["foliage_mesh"], xf)
		if tdata["snow_mesh"] != null:
			TreeGenerator.append_mesh_to_st(snow_batch, tdata["snow_mesh"], xf)

		if is_xmas:
			var lpts: Array[Vector3] = tdata["light_points"]
			for i in range(0, lpts.size(), 2):
				light_xforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.75, 1.15)), xf * lpts[i]))
				var lc := bulb_palette[rng.randi() % bulb_palette.size()]
				light_cols.append(Color(lc.r, lc.g, lc.b, rng.randf()))
			var opts: Array[Vector3] = tdata["ornament_points"]
			for i in range(0, opts.size(), 2):
				orn_xforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.95, 1.45)), xf * opts[i]))
				var oc := bulb_palette[rng.randi() % bulb_palette.size()]
				orn_cols.append(Color(oc.r, oc.g, oc.b, rng.randf()))
		placed += 1

	var wood_mesh := wood_batch.commit()
	if wood_mesh.get_surface_count() > 0:
		var wmi := MeshInstance3D.new()
		wmi.mesh = wood_mesh
		wmi.material_override = wood_mat
		_forward_props_root.add_child(wmi)
	var fol_mesh := fol_batch.commit()
	if fol_mesh.get_surface_count() > 0:
		var fmi := MeshInstance3D.new()
		fmi.mesh = fol_mesh
		fmi.material_override = fol_mat
		_forward_props_root.add_child(fmi)
	var snow_mesh := snow_batch.commit()
	if snow_mesh.get_surface_count() > 0:
		var smi := MeshInstance3D.new()
		smi.mesh = snow_mesh
		smi.material_override = _tree_snow_mat
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_forward_props_root.add_child(smi)

	if not light_xforms.is_empty():
		var lmm := MultiMesh.new()
		lmm.transform_format = MultiMesh.TRANSFORM_3D
		lmm.use_custom_data = true
		lmm.mesh = _tree_bulb_mesh
		lmm.instance_count = light_xforms.size()
		for i in range(light_xforms.size()):
			lmm.set_instance_transform(i, light_xforms[i])
			lmm.set_instance_custom_data(i, light_cols[i])
		var lmi := MultiMeshInstance3D.new()
		lmi.multimesh = lmm
		lmi.material_override = _tree_lights_mat
		lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_forward_props_root.add_child(lmi)

	if not orn_xforms.is_empty():
		var omm := MultiMesh.new()
		omm.transform_format = MultiMesh.TRANSFORM_3D
		omm.use_custom_data = true
		omm.mesh = _tree_bulb_mesh
		omm.instance_count = orn_xforms.size()
		for i in range(orn_xforms.size()):
			omm.set_instance_transform(i, orn_xforms[i])
			omm.set_instance_custom_data(i, orn_cols[i])
		var omi := MultiMeshInstance3D.new()
		omi.multimesh = omm
		omi.material_override = _tree_orn_mat
		omi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_forward_props_root.add_child(omi)

	# Scattered boulders along the forward corridor so ridges feel grounded and natural
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 1.0
	rock_mesh.height = 1.4
	rock_mesh.radial_segments = 7
	rock_mesh.rings = 4
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.42, 0.43, 0.46)
	rock_mat.roughness = 0.92
	var r_xforms: Array[Transform3D] = []
	for _r in range(180):
		var rx := rng.randf_range(-half_w, half_w)
		var rz := rng.randf_range(z_end, z_start)
		var ry := terrain.get_height_at(rx, rz)
		if ry < water_y - 1.5 or ry > water_y + terrain.height_scale * 0.62:
			continue
		var s := Vector3(rng.randf_range(0.7, 2.4), rng.randf_range(0.5, 1.5), rng.randf_range(0.7, 2.2))
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(s)
		r_xforms.append(Transform3D(b, Vector3(rx, ry - s.y * 0.25, rz)))
	if not r_xforms.is_empty():
		var rmm := MultiMesh.new()
		rmm.transform_format = MultiMesh.TRANSFORM_3D
		rmm.mesh = rock_mesh
		rmm.instance_count = r_xforms.size()
		for i in range(r_xforms.size()):
			rmm.set_instance_transform(i, r_xforms[i])
		var rmi := MultiMeshInstance3D.new()
		rmi.multimesh = rmm
		rmi.material_override = rock_mat
		_forward_props_root.add_child(rmi)

	# Joyful spring wildflower drifts blooming across the thawing Leg 2 valleys toward Harbor Village!
	var fl_batch := SurfaceTool.new()
	fl_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fl_palette: Array[Color] = [
		Color(0.98, 0.62, 0.78),
		Color(1.0, 0.96, 0.88),
		Color(0.98, 0.82, 0.24),
		Color(0.68, 0.48, 0.98),
		Color(0.38, 0.64, 0.98),
	]
	var fl_count := 0
	var fl_att := 0
	while fl_count < 260 and fl_att < 2400:
		fl_att += 1
		var fx := rng.randf_range(-half_w, half_w)
		var fz := rng.randf_range(z_end, z_start)
		var fnt := terrain.get_north_progress(fz)
		if fnt > 0.64:
			continue
		var fy := terrain.get_height_at(fx, fz)
		if fy < water_y + 1.2 or fy > minf(water_y + terrain.height_scale * 0.46, terrain.get_snow_line_at(fz) - 1.2):
			continue
		if terrain.get_normal_at(fx, fz).y < 0.80:
			continue
		var col := fl_palette[rng.randi() % fl_palette.size()]
		var fmesh := FloraGenerator.generate_flower_data(rng, rng.randi() % 7, col)
		var fxf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.95, 1.45)), Vector3(fx, fy - 0.03, fz))
		FloraGenerator.append_mesh_to_st(fl_batch, fmesh, fxf)
		fl_count += 1
	var fl_final := fl_batch.commit()
	if fl_final.get_surface_count() > 0:
		var fl_mat := StandardMaterial3D.new()
		fl_mat.vertex_color_use_as_albedo = true
		fl_mat.roughness = 0.72
		fl_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var fl_mi := MeshInstance3D.new()
		fl_mi.mesh = fl_final
		fl_mi.material_override = fl_mat
		fl_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_forward_props_root.add_child(fl_mi)


func _find_stop_spot(terrain: TerrainGenerator, stop_index: int, rng: RandomNumberGenerator) -> Vector3:
	# Place delivery stops strictly FORWARD (-Z) beyond the North Pole seam so you NEVER backtrack!
	var fwd_fracs := [0.14, 0.31, 0.49, 0.67, 0.85]
	var frac: float = fwd_fracs[clampi(stop_index, 0, fwd_fracs.size() - 1)]
	var fwd_len := terrain.get_half_length() * 2.0
	var base_z := -terrain.get_half_length() - frac * fwd_len
	var best_pos := Vector3(0.0, terrain.get_height_at(0.0, base_z), base_z)
	var best_score := -9999.0

	for _i in range(56):
		var cx := rng.randf_range(-115.0, 115.0)
		var cz := base_z + rng.randf_range(-90.0, 90.0)
		var cy := terrain.get_height_at(cx, cz)
		var h_above := cy - terrain.water_level
		if h_above < 3.4 or h_above > terrain.height_scale * 0.92:
			continue
		var norm := terrain.get_normal_at(cx, cz)
		var score := norm.y * 10.0 - absf(cx) * 0.015 - absf(cz - base_z) * 0.008
		if score > best_score:
			best_score = score
			best_pos = Vector3(cx, cy, cz)
	return best_pos


func _build_delivery_stops(terrain: TerrainGenerator, rng: RandomNumberGenerator) -> void:
	for i in range(STOP_NAMES.size()):
		var stop_pos := _find_stop_spot(terrain, i, rng)
		var root := Node3D.new()
		root.name = "DeliveryStop_%d" % i
		root.position = stop_pos
		add_child(root)

		# Minimalist cozy delivery spot: a single warm crackling torch beside the waiting animal!
		var post_mat := _make_mat(Color(0.30, 0.19, 0.11), 0.92)
		var torch_pole := MeshInstance3D.new()
		var tpm := CylinderMesh.new()
		tpm.top_radius = 0.08
		tpm.bottom_radius = 0.06
		tpm.height = 1.95
		torch_pole.mesh = tpm
		torch_pole.material_override = post_mat
		torch_pole.position = Vector3(0.0, 0.95, 0.0)
		root.add_child(torch_pole)

		var wrap_mat := _make_mat(Color(0.18, 0.13, 0.09), 0.96)
		var torch_wrap := MeshInstance3D.new()
		var twm := CylinderMesh.new()
		twm.top_radius = 0.12
		twm.bottom_radius = 0.10
		twm.height = 0.28
		torch_wrap.mesh = twm
		torch_wrap.material_override = wrap_mat
		torch_wrap.position = Vector3(0.0, 1.88, 0.0)
		root.add_child(torch_wrap)

		var flame_pivot := Node3D.new()
		flame_pivot.position = Vector3(0.0, 1.98, 0.0)
		root.add_child(flame_pivot)

		var f_sh := load("res://shaders/flame.gdshader") as Shader
		var flame_mat := ShaderMaterial.new()
		flame_mat.shader = f_sh
		flame_mat.set_shader_parameter("seed_offset", float(i) * 4.7 + 1.3)
		flame_mat.set_shader_parameter("speed", 2.65)
		flame_mat.set_shader_parameter("intensity", 4.4)
		var fquad := QuadMesh.new()
		fquad.size = Vector2(0.76, 1.15)
		for fi in range(3):
			var card := MeshInstance3D.new()
			card.mesh = fquad
			card.material_override = flame_mat
			card.position = Vector3(0.0, 0.48, 0.0)
			card.rotation.y = float(fi) * (PI / 3.0)
			card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flame_pivot.add_child(card)

		var emb_mat := _make_mat(Color(1.0, 0.72, 0.24), 0.2, 7.2)
		var emb_m := SphereMesh.new(); emb_m.radius = 0.028; emb_m.height = 0.056
		var stop_embers: Array[MeshInstance3D] = []
		for _ei in range(5):
			var emb := MeshInstance3D.new()
			emb.mesh = emb_m
			emb.material_override = emb_mat
			emb.position = Vector3(0.0, 2.2, 0.0)
			emb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(emb)
			stop_embers.append(emb)

		var flame_mi := flame_pivot

		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.66, 0.28)
		light.omni_range = 28.0
		light.omni_attenuation = 1.35
		light.light_energy = 4.2
		light.shadow_enabled = false
		light.position = Vector3(0.0, 2.45, 0.0)
		root.add_child(light)

		# Waiting holiday animal eagerly expecting a present beside the torch!
		var recipient := _build_recipient_animal(i)
		var r_off := Vector3(1.85, 0.0, 1.15)
		var ry := terrain.get_height_at(stop_pos.x + r_off.x, stop_pos.z + r_off.z) - stop_pos.y
		var r_node: Node3D = recipient["node"]
		r_node.position = Vector3(r_off.x, ry, r_off.z)
		r_node.rotation.y = 0.35
		root.add_child(r_node)

		_stops.append({
			"name": STOP_NAMES[i],
			"pos": stop_pos,
			"node": root,
			"flame": flame_mi,
			"embers": stop_embers,
			"light": light,
			"recipient": recipient,
			"recipient_base_y": ry,
			"happy_t": 0.0,
			"fw_timer": 0.0,
			"delivered": false,
		})


func _make_mat(col: Color, rough: float = 0.85, emit_mult: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if emit_mult > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit_mult
	return m


func _add_part(parent: Node3D, mesh_res: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_res
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _build_recipient_animal(stop_idx: int) -> Dictionary:
	# 5 distinct adorable winter animals waiting at each delivery stop:
	#   0: Tuxedo Penguin  | 1: Festive Reindeer | 2: Polar Bear | 3: Arctic Fox | 4: Snow Hare
	var root := Node3D.new()
	var head: Node3D = null
	var tail: Node3D = null
	var flip_l: Node3D = null
	var flip_r: Node3D = null
	var kind := stop_idx % 5

	if kind == 0:
		# Tuxedo Penguin
		root.scale = Vector3.ONE * 1.45
		var blk := _make_mat(Color(0.08, 0.10, 0.14), 0.72)
		var wht := _make_mat(Color(0.96, 0.97, 0.99), 0.85)
		var org := _make_mat(Color(0.98, 0.56, 0.14), 0.65)
		var bm := CapsuleMesh.new(); bm.radius = 0.25; bm.height = 0.72
		_add_part(root, bm, blk, Vector3(0.0, 0.44, 0.0))
		var belly := SphereMesh.new(); belly.radius = 0.21; belly.height = 0.52
		var b_mi := _add_part(root, belly, wht, Vector3(0.0, 0.42, -0.10))
		b_mi.scale = Vector3(0.9, 1.0, 0.7)
		head = Node3D.new(); head.position = Vector3(0.0, 0.82, 0.0); root.add_child(head)
		var hm := SphereMesh.new(); hm.radius = 0.19; hm.height = 0.36
		_add_part(head, hm, blk, Vector3.ZERO)
		var beak := CylinderMesh.new(); beak.top_radius = 0.015; beak.bottom_radius = 0.06; beak.height = 0.14
		_add_part(head, beak, org, Vector3(0.0, -0.02, -0.22), Vector3(-PI * 0.5, 0.0, 0.0))
		var scarf := TorusMesh.new(); scarf.inner_radius = 0.14; scarf.outer_radius = 0.21
		_add_part(root, scarf, _make_mat(Color(0.92, 0.16, 0.22), 0.72), Vector3(0.0, 0.68, 0.0))
		flip_l = Node3D.new(); flip_l.position = Vector3(-0.24, 0.58, 0.0); root.add_child(flip_l)
		var fm := BoxMesh.new(); fm.size = Vector3(0.06, 0.36, 0.14)
		_add_part(flip_l, fm, blk, Vector3(-0.04, -0.15, 0.0), Vector3(0.0, 0.0, 0.25))
		flip_r = Node3D.new(); flip_r.position = Vector3(0.24, 0.58, 0.0); root.add_child(flip_r)
		_add_part(flip_r, fm, blk, Vector3(0.04, -0.15, 0.0), Vector3(0.0, 0.0, -0.25))
	elif kind == 1:
		# Festive Reindeer with tiny glowing antler bulbs & red ribbon collar!
		root.scale = Vector3.ONE * 1.15
		var fur := _make_mat(Color(0.84, 0.78, 0.70), 0.90)
		var ant := _make_mat(Color(0.56, 0.44, 0.32), 0.88)
		var red := _make_mat(Color(1.0, 0.20, 0.20), 0.25, 3.2)
		var gold := _make_mat(Color(1.0, 0.84, 0.28), 0.25, 3.4)
		var bm := CapsuleMesh.new(); bm.radius = 0.31; bm.height = 1.42
		_add_part(root, bm, fur, Vector3(0.0, 0.96, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
		for lp: Vector3 in [Vector3(-0.18, 0.46, -0.44), Vector3(0.18, 0.46, -0.44), Vector3(-0.18, 0.46, 0.44), Vector3(0.18, 0.46, 0.44)]:
			var lm := CylinderMesh.new(); lm.top_radius = 0.07; lm.bottom_radius = 0.045; lm.height = 0.92
			_add_part(root, lm, fur, lp)
		head = Node3D.new(); head.position = Vector3(0.0, 1.24, -0.58); root.add_child(head)
		var nm := CylinderMesh.new(); nm.top_radius = 0.11; nm.bottom_radius = 0.17; nm.height = 0.62
		_add_part(head, nm, fur, Vector3(0.0, 0.26, -0.10), Vector3(0.3, 0.0, 0.0))
		var hm := SphereMesh.new(); hm.radius = 0.18; hm.height = 0.34
		var hmi := _add_part(head, hm, fur, Vector3(0.0, 0.60, -0.28))
		hmi.scale = Vector3(0.88, 0.9, 1.32)
		var nose := SphereMesh.new(); nose.radius = 0.075; nose.height = 0.15
		_add_part(head, nose, red, Vector3(0.0, 0.58, -0.52))
		for side: float in [-1.0, 1.0]:
			var am := CylinderMesh.new(); am.top_radius = 0.02; am.bottom_radius = 0.036; am.height = 0.68
			_add_part(head, am, ant, Vector3(side * 0.18, 0.94, -0.22), Vector3(-0.15, 0.0, side * -0.45))
			var bm_bulb := SphereMesh.new(); bm_bulb.radius = 0.055; bm_bulb.height = 0.11
			_add_part(head, bm_bulb, gold if side > 0.0 else red, Vector3(side * 0.34, 1.18, -0.28))
		tail = Node3D.new(); tail.position = Vector3(0.0, 1.14, 0.68); root.add_child(tail)
		var tm := SphereMesh.new(); tm.radius = 0.10; tm.height = 0.20
		_add_part(tail, tm, _make_mat(Color(0.98, 0.98, 1.0)), Vector3.ZERO)
	elif kind == 2:
		# Cozy Polar Bear wearing a festive red bow!
		root.scale = Vector3.ONE * 1.18
		var fur := _make_mat(Color(0.94, 0.95, 0.97), 0.88)
		var dark := _make_mat(Color(0.14, 0.14, 0.16), 0.55)
		var bm := CapsuleMesh.new(); bm.radius = 0.50; bm.height = 1.65
		_add_part(root, bm, fur, Vector3(0.0, 0.84, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
		for lp: Vector3 in [Vector3(-0.32, 0.34, -0.48), Vector3(0.32, 0.34, -0.48), Vector3(-0.32, 0.34, 0.48), Vector3(0.32, 0.34, 0.48)]:
			var lm := CylinderMesh.new(); lm.top_radius = 0.17; lm.bottom_radius = 0.14; lm.height = 0.68
			_add_part(root, lm, fur, lp)
		head = Node3D.new(); head.position = Vector3(0.0, 1.02, -0.78); root.add_child(head)
		var hm := SphereMesh.new(); hm.radius = 0.34; hm.height = 0.62
		_add_part(head, hm, fur, Vector3(0.0, 0.08, -0.18))
		var sn := CylinderMesh.new(); sn.top_radius = 0.13; sn.bottom_radius = 0.19; sn.height = 0.30
		_add_part(head, sn, dark, Vector3(0.0, 0.0, -0.50), Vector3(PI * 0.5, 0.0, 0.0))
		for side: float in [-1.0, 1.0]:
			var em := SphereMesh.new(); em.radius = 0.10; em.height = 0.18
			_add_part(head, em, fur, Vector3(side * 0.24, 0.36, -0.10))
		var scarf := TorusMesh.new(); scarf.inner_radius = 0.28; scarf.outer_radius = 0.38
		_add_part(root, scarf, _make_mat(Color(0.92, 0.16, 0.22), 0.72), Vector3(0.0, 0.94, -0.56), Vector3(PI * 0.42, 0.0, 0.0))
	elif kind == 3:
		# Fluffy Arctic Fox with wagging snowy tail!
		root.scale = Vector3.ONE * 1.48
		var fur := _make_mat(Color(0.95, 0.96, 0.99), 0.88)
		var dark := _make_mat(Color(0.16, 0.16, 0.20), 0.60)
		var bm := CapsuleMesh.new(); bm.radius = 0.22; bm.height = 0.88
		_add_part(root, bm, fur, Vector3(0.0, 0.44, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
		for lp: Vector3 in [Vector3(-0.13, 0.20, -0.28), Vector3(0.13, 0.20, -0.28), Vector3(-0.13, 0.20, 0.28), Vector3(0.13, 0.20, 0.28)]:
			var lm := CylinderMesh.new(); lm.top_radius = 0.055; lm.bottom_radius = 0.036; lm.height = 0.40
			_add_part(root, lm, fur, lp)
		head = Node3D.new(); head.position = Vector3(0.0, 0.56, -0.44); root.add_child(head)
		var hm := SphereMesh.new(); hm.radius = 0.18; hm.height = 0.32
		_add_part(head, hm, fur, Vector3.ZERO)
		var sn := CylinderMesh.new(); sn.top_radius = 0.035; sn.bottom_radius = 0.085; sn.height = 0.22
		_add_part(head, sn, dark, Vector3(0.0, -0.02, -0.22), Vector3(PI * 0.5, 0.0, 0.0))
		for side: float in [-1.0, 1.0]:
			var em := CylinderMesh.new(); em.top_radius = 0.01; em.bottom_radius = 0.06; em.height = 0.16
			_add_part(head, em, fur, Vector3(side * 0.10, 0.19, -0.02))
		tail = Node3D.new(); tail.position = Vector3(0.0, 0.48, 0.42); root.add_child(tail)
		var tm := CapsuleMesh.new(); tm.radius = 0.10; tm.height = 0.58
		_add_part(tail, tm, fur, Vector3(0.0, 0.08, 0.24), Vector3(-1.15, 0.0, 0.0))
	else:
		# Snow Hare / Bunny with joyful tall bouncing ears!
		root.scale = Vector3.ONE * 1.85
		var fur := _make_mat(Color(0.96, 0.97, 1.0), 0.88)
		var pink := _make_mat(Color(0.98, 0.72, 0.76), 0.75)
		var bm := SphereMesh.new(); bm.radius = 0.24; bm.height = 0.42
		var b_mi := _add_part(root, bm, fur, Vector3(0.0, 0.24, 0.0))
		b_mi.scale = Vector3(0.92, 0.88, 1.22)
		head = Node3D.new(); head.position = Vector3(0.0, 0.39, -0.22); root.add_child(head)
		var hm := SphereMesh.new(); hm.radius = 0.16; hm.height = 0.30
		_add_part(head, hm, fur, Vector3.ZERO)
		var nose := SphereMesh.new(); nose.radius = 0.032; nose.height = 0.064
		_add_part(head, nose, pink, Vector3(0.0, -0.01, -0.15))
		for side: float in [-1.0, 1.0]:
			var em := CapsuleMesh.new(); em.radius = 0.044; em.height = 0.30
			_add_part(head, em, fur, Vector3(side * 0.07, 0.22, -0.02), Vector3(0.16, 0.0, side * -0.15))
		tail = Node3D.new(); tail.position = Vector3(0.0, 0.22, 0.28); root.add_child(tail)
		var tm := SphereMesh.new(); tm.radius = 0.088; tm.height = 0.176
		_add_part(tail, tm, fur, Vector3.ZERO)

	return {"node": root, "head": head, "tail": tail, "flip_l": flip_l, "flip_r": flip_r, "kind": kind}


func _spawn_joy_burst(world_pos: Vector3) -> void:
	# Floating glowing ruby-pink hearts & warm golden celebration sparkles rising off the happy animal!
	var colors: Array[Color] = [
		Color(1.0, 0.28, 0.44),
		Color(1.0, 0.86, 0.32),
		Color(1.0, 0.56, 0.72),
		Color(0.56, 1.0, 0.78),
	]
	for i in range(14):
		var col := colors[i % colors.size()]
		var mat := _make_mat(col, 0.2, 4.2)
		var p_node: Node3D
		if i % 2 == 0:
			# Stylized plump heart crafted from two spheres + diamond lower tip!
			p_node = Node3D.new()
			var sm := SphereMesh.new(); sm.radius = 0.13; sm.height = 0.26
			_add_part(p_node, sm, mat, Vector3(-0.09, 0.07, 0.0))
			_add_part(p_node, sm, mat, Vector3(0.09, 0.07, 0.0))
			var tip := BoxMesh.new(); tip.size = Vector3(0.22, 0.22, 0.14)
			_add_part(p_node, tip, mat, Vector3(0.0, -0.05, 0.0), Vector3(0.0, 0.0, PI * 0.25))
		else:
			var sp := MeshInstance3D.new()
			var om := SphereMesh.new(); om.radius = 0.11; om.height = 0.22
			sp.mesh = om
			sp.material_override = mat
			p_node = sp

		var a := (float(i) / 14.0) * TAU
		var r := randf_range(0.35, 1.35)
		p_node.position = world_pos + Vector3(cos(a) * r, randf_range(1.1, 1.85), sin(a) * r)
		add_child(p_node)
		_joy_particles.append({
			"node": p_node,
			"vel": Vector3(cos(a) * randf_range(0.6, 1.8), randf_range(2.2, 4.2), sin(a) * randf_range(0.6, 1.8)),
			"age": 0.0,
			"dur": randf_range(1.6, 2.8),
		})


func _activate_delivery_phase() -> void:
	if phase != Phase.FIND_TREE:
		return
	_ensure_forward_world()
	phase = Phase.DELIVER
	for s: Dictionary in _stops:
		(s["light"] as OmniLight3D).light_energy = 4.6
	if _audio != null:
		_audio.play_shard_pickup(0, false)
		_audio.play_shard_pickup(3, true)
		_audio.play_shard_pickup(5, false)
		_audio.play_shard_pickup(7, true)
	print("Presents gathered! Keep heading forward to deliver them to %d locations ahead!" % _stops.size())


func _deliver_stop(s: Dictionary, idx: int) -> void:
	s["delivered"] = true
	stops_delivered += 1

	var light: OmniLight3D = s["light"]
	light.light_color = Color(1.0, 0.78, 0.38)
	light.light_energy = 4.8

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
	var recip: Dictionary = s.get("recipient", {})
	var r_node: Node3D = recip.get("node")
	if r_node != null and is_instance_valid(r_node):
		_spawn_joy_burst(r_node.global_position)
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

	# Lazily generate the forward delivery corridor when approaching the North Pole
	# (still hidden beyond the 620m horizon fog so there is zero pop-in!)
	var dist_to_tree := Vector2(p_pos.x - _tree_pos.x, p_pos.z - _tree_pos.z).length()
	if not _forward_built and dist_to_tree < 560.0:
		_ensure_forward_world()

	# Animate & magnetize presents under the North Pole Christmas tree!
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

	# Animate waiting animals (eager curiosity -> ecstatic happy hops, twirls, tail wags & hearts!)
	for i in range(_stops.size()):
		var s: Dictionary = _stops[i]
		var sp: Vector3 = s["pos"]
		var recip: Dictionary = s.get("recipient", {})
		var r_node: Node3D = recip.get("node")
		if r_node != null and is_instance_valid(r_node):
			var base_ry := float(s["recipient_base_y"])
			var head_n: Node3D = recip.get("head")
			var tail_n: Node3D = recip.get("tail")
			var fl_n: Node3D = recip.get("flip_l")
			var fr_n: Node3D = recip.get("flip_r")
			var dist_p := Vector2(p_pos.x - sp.x, p_pos.z - sp.z).length()

			if bool(s["delivered"]):
				var ht := float(s["happy_t"]) + delta
				s["happy_t"] = ht
				# Joyful soaring bounce & happy wiggle spin!
				var hop := absf(sin(ht * 6.8 + float(i))) * (0.95 if ht < 4.2 else 0.42)
				r_node.position.y = base_ry + hop
				r_node.rotation.y += delta * (4.2 if ht < 3.4 else 1.2)
				if head_n != null:
					head_n.rotation.x = sin(ht * 10.0) * 0.22
					head_n.rotation.z = sin(ht * 8.2) * 0.16
				if tail_n != null:
					tail_n.rotation.y = sin(ht * 18.0) * 0.65
				if fl_n != null and fr_n != null:
					var flap := 0.35 + absf(sin(ht * 14.0)) * 0.95
					fl_n.rotation.z = -flap
					fr_n.rotation.z = flap
				# Gentle ongoing heart bubbles right after delivery!
				if ht < 3.8 and int((ht - delta) * 2.0) != int(ht * 2.0):
					_spawn_joy_burst(r_node.global_position)
			else:
				# Waiting eagerly: peeks around, tiny excited hops when player draws near!
				var near := 1.0 - smoothstep(10.0, 32.0, dist_p)
				if dist_p < 36.0:
					var look_yaw := atan2(-(p_pos.x - r_node.global_position.x), -(p_pos.z - r_node.global_position.z))
					r_node.rotation.y = lerp_angle(r_node.rotation.y, look_yaw, clampf(delta * 3.5, 0.0, 1.0))
				var wait_hop := absf(sin(_anim_time * 5.2 + float(i))) * 0.26 * near
				r_node.position.y = base_ry + wait_hop
				if head_n != null:
					head_n.rotation.y = sin(_anim_time * 1.4 + float(i) * 1.7) * 0.24 * (1.0 - near * 0.65)
					head_n.rotation.x = sin(_anim_time * 4.0) * 0.10 * near
				if tail_n != null:
					tail_n.rotation.y = sin(_anim_time * (3.2 + near * 9.0)) * (0.20 + near * 0.38)
				if fl_n != null and fr_n != null:
					var w_flap := 0.12 + absf(sin(_anim_time * 6.5)) * 0.35 * near
					fl_n.rotation.z = -w_flap
					fr_n.rotation.z = w_flap

		# Gentle living torch flame flicker, spiraling sparks & warm color-shifting light at every delivery stop
		var flm: Node3D = s.get("flame")
		var tl: OmniLight3D = s.get("light")
		if flm != null and is_instance_valid(flm):
			var flick := 0.80 + 0.18 * sin(_anim_time * 10.2 + float(i) * 2.1) + 0.12 * sin(_anim_time * 18.7 + float(i))
			flm.scale = Vector3(0.94 + 0.08 * sin(_anim_time * 11.4 + float(i)), clampf(flick * 1.08, 0.76, 1.28), 0.94 + 0.08 * cos(_anim_time * 10.6 + float(i)))
			if tl != null and is_instance_valid(tl):
				tl.light_energy = (4.8 if bool(s["delivered"]) else 4.4) * flick
				var wt := clampf((flick - 0.74) / 0.44, 0.0, 1.0)
				tl.light_color = Color(1.0, 0.54, 0.16).lerp(Color(1.0, 0.82, 0.38), wt)
		var sembs: Array = s.get("embers", [])
		for ei in range(sembs.size()):
			var emb: MeshInstance3D = sembs[ei]
			if is_instance_valid(emb):
				var ep := fposmod(_anim_time * (0.55 + float(ei) * 0.10) + float(i) * 1.7 + float(ei) * 0.21, 1.0)
				var ang := _anim_time * (2.9 + float(ei) * 0.35) + float(ei) * 1.4
				emb.position = Vector3(sin(ang) * (0.06 + ep * 0.38), 2.10 + ep * 1.85, cos(ang) * (0.06 + ep * 0.38))
				emb.scale = Vector3.ONE * ((1.0 - ep * ep) * 1.15)

		if bool(s["delivered"]):
			continue
		if phase == Phase.DELIVER:
			# Waiting animal shoots one signal firework every 45s once you are within 400m!
			if _fireworks != null:
				var stop_p: Vector3 = s["pos"]
				if p_pos.distance_to(stop_p) < 400.0:
					var fwt := float(s["fw_timer"]) - delta
					if fwt <= 0.0:
						s["fw_timer"] = 45.0
						var sig_pal: Array[Color] = [Color(1.0, 0.24, 0.34), Color(1.0, 0.88, 0.34)]
						match i % 5:
							1:
								sig_pal = [Color(0.24, 0.94, 0.60), Color(1.0, 0.90, 0.44)]
							2:
								sig_pal = [Color(0.38, 0.78, 1.0), Color(1.0, 0.82, 0.32)]
							3:
								sig_pal = [Color(1.0, 0.56, 0.22), Color(1.0, 0.24, 0.42)]
							4:
								sig_pal = [Color(0.76, 0.40, 1.0), Color(0.36, 0.92, 1.0)]
						_fireworks.launch_at(stop_p + Vector3(1.85, 1.2, 1.15), sig_pal, false)
					else:
						s["fw_timer"] = fwt
				else:
					s["fw_timer"] = 0.0
			var hd := Vector2(p_pos.x - sp.x, p_pos.z - sp.z).length()
			if hd < 8.5 and absf(p_pos.y - sp.y) < 16.0:
				_deliver_stop(s, i)

	# Animate floating celebratory hearts & sparkles
	var jp_i := _joy_particles.size() - 1
	while jp_i >= 0:
		var jp: Dictionary = _joy_particles[jp_i]
		var age := float(jp["age"]) + delta
		var dur := float(jp["dur"])
		var pn: Node3D = jp["node"]
		if age >= dur or not is_instance_valid(pn):
			if is_instance_valid(pn):
				pn.queue_free()
			_joy_particles.remove_at(jp_i)
		else:
			jp["age"] = age
			var v: Vector3 = jp["vel"]
			pn.position += v * delta
			pn.rotation.y += delta * 3.8
			var t_p := age / dur
			pn.scale = Vector3.ONE * lerpf(1.0, 0.08, t_p * t_p)
		jp_i -= 1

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
