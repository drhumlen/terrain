class_name TorchSystem
extends Node3D

signal torch_count_changed(count: int)

@export var max_torches: int = 64

var _terrain: TerrainGenerator
var _player: Node3D
var _torches: Array[Dictionary] = []

var _mat_wood: StandardMaterial3D
var _mat_iron: StandardMaterial3D
var _mat_wrap: StandardMaterial3D
var _mat_flame_inner: StandardMaterial3D
var _mat_flame_outer: StandardMaterial3D
var _mat_ember: StandardMaterial3D
var _mat_smoke: StandardMaterial3D
var _flame_shader: Shader
var _ember_mesh: SphereMesh
var _smoke_mesh: SphereMesh
var _flame_quad: QuadMesh

var _time_acc: float = 0.0
var _prev_joy_place: bool = false
var _prev_joy_remove: bool = false


func _ready() -> void:
	_setup_materials()


func _setup_materials() -> void:
	if _mat_wood != null:
		return

	var bark_tex := TextureGenerator.get_bark_textures()
	_mat_wood = StandardMaterial3D.new()
	_mat_wood.albedo_color = Color(0.36, 0.24, 0.15)
	_mat_wood.albedo_texture = bark_tex["albedo"]
	_mat_wood.normal_enabled = true
	_mat_wood.normal_texture = bark_tex["normal"]
	_mat_wood.uv1_triplanar = true
	_mat_wood.roughness = 0.92

	_mat_iron = StandardMaterial3D.new()
	_mat_iron.albedo_color = Color(0.22, 0.22, 0.24)
	_mat_iron.metallic = 0.85
	_mat_iron.roughness = 0.42

	_mat_wrap = StandardMaterial3D.new()
	_mat_wrap.albedo_color = Color(0.20, 0.14, 0.10)
	_mat_wrap.roughness = 0.94

	_mat_flame_inner = StandardMaterial3D.new()
	_mat_flame_inner.albedo_color = Color(1.0, 0.96, 0.72)
	_mat_flame_inner.emission_enabled = true
	_mat_flame_inner.emission = Color(1.0, 0.88, 0.42)
	_mat_flame_inner.emission_energy_multiplier = 4.6
	_mat_flame_inner.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_mat_flame_outer = StandardMaterial3D.new()
	_mat_flame_outer.albedo_color = Color(1.0, 0.56, 0.14, 0.82)
	_mat_flame_outer.emission_enabled = true
	_mat_flame_outer.emission = Color(1.0, 0.44, 0.08)
	_mat_flame_outer.emission_energy_multiplier = 3.2
	_mat_flame_outer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_flame_outer.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_mat_ember = StandardMaterial3D.new()
	_mat_ember.albedo_color = Color(1.0, 0.76, 0.28)
	_mat_ember.emission_enabled = true
	_mat_ember.emission = Color(1.0, 0.62, 0.18)
	_mat_ember.emission_energy_multiplier = 7.5
	_mat_ember.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_mat_smoke = StandardMaterial3D.new()
	_mat_smoke.albedo_color = Color(0.24, 0.22, 0.20, 0.24)
	_mat_smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_smoke.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	if _flame_shader == null:
		_flame_shader = load("res://shaders/flame.gdshader") as Shader
	if _flame_quad == null:
		_flame_quad = QuadMesh.new()
		_flame_quad.size = Vector2(0.56, 0.86)
	if _ember_mesh == null:
		_ember_mesh = SphereMesh.new()
		_ember_mesh.radius = 0.022
		_ember_mesh.height = 0.044
		_ember_mesh.radial_segments = 5
		_ember_mesh.rings = 3
	if _smoke_mesh == null:
		_smoke_mesh = SphereMesh.new()
		_smoke_mesh.radius = 0.12
		_smoke_mesh.height = 0.22
		_smoke_mesh.radial_segments = 6
		_smoke_mesh.rings = 4


func setup(terrain: TerrainGenerator, player: Node3D) -> void:
	_terrain = terrain
	_player = player
	_setup_materials()


func get_positions() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for t: Dictionary in _torches:
		var node: Node3D = t["node"]
		if is_instance_valid(node):
			pts.append(node.global_position)
	return pts


func clear_all() -> void:
	for t: Dictionary in _torches:
		var node: Node = t["node"]
		if is_instance_valid(node):
			node.queue_free()
	_torches.clear()
	emit_signal("torch_count_changed", 0)


func place_torch_at_player() -> bool:
	if _terrain == null or _player == null:
		return false
	if _torches.size() >= max_torches:
		return false

	# Plant slightly ahead of the traveler in their facing direction
	var fwd := Vector3(-sin(_player.rotation.y), 0.0, -cos(_player.rotation.y))
	var pos := _player.global_position + fwd * 1.45
	var ground_y := _terrain.get_height_at(pos.x, pos.z)

	# Don't plant torches submerged underwater
	if ground_y < _terrain.water_level + 0.15:
		return false

	_spawn_torch(Vector3(pos.x, ground_y - 0.12, pos.z))
	return true


func remove_nearest_torch() -> bool:
	if _player == null or _torches.is_empty():
		return false

	var best_idx := -1
	var best_dist := 6.5
	for i in range(_torches.size()):
		var node: Node3D = _torches[i]["node"]
		var d := node.global_position.distance_to(_player.global_position)
		if d < best_dist:
			best_dist = d
			best_idx = i

	if best_idx < 0:
		return false

	var rem_node: Node = _torches[best_idx]["node"]
	if is_instance_valid(rem_node):
		rem_node.queue_free()
	_torches.remove_at(best_idx)
	emit_signal("torch_count_changed", _torches.size())
	return true


func hit_in_sphere(center: Vector3, radius: float) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var i := _torches.size() - 1
	while i >= 0:
		var node: Node3D = _torches[i]["node"]
		if is_instance_valid(node):
			var t_pos := node.global_position + Vector3(0.0, 0.95, 0.0)
			if t_pos.distance_to(center) <= radius + 0.55:
				hits.append({"pos": t_pos})
				node.queue_free()
				_torches.remove_at(i)
		i -= 1
	if not hits.is_empty():
		emit_signal("torch_count_changed", _torches.size())
	return hits


func _spawn_torch(world_pos: Vector3) -> void:
	_setup_materials()
	var root := Node3D.new()
	root.name = "GroundTorch"
	root.position = world_pos
	root.rotation = Vector3(randf_range(-0.07, 0.07), randf_range(0.0, TAU), randf_range(-0.07, 0.07))

	# Wooden stake planted solidly into the ground
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.058
	pm.bottom_radius = 0.036
	pm.height = 1.65
	pm.radial_segments = 7
	pole.mesh = pm
	pole.material_override = _mat_wood
	pole.position = Vector3(0.0, 0.80, 0.0)
	root.add_child(pole)

	# Charred pitch-soaked wrap
	var wrap := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 0.095
	wm.bottom_radius = 0.068
	wm.height = 0.30
	wm.radial_segments = 8
	wrap.mesh = wm
	wrap.material_override = _mat_wrap
	wrap.position = Vector3(0.0, 1.56, 0.0)
	root.add_child(wrap)

	# Forged iron collar basket ring
	var collar := MeshInstance3D.new()
	var cm := TorusMesh.new()
	cm.inner_radius = 0.065
	cm.outer_radius = 0.115
	collar.mesh = cm
	collar.material_override = _mat_iron
	collar.position = Vector3(0.0, 1.66, 0.0)
	root.add_child(collar)

	# Layered crossed procedural shader flame tongues (looks fiery from every angle!)
	var flame_pivot := Node3D.new()
	flame_pivot.position = Vector3(0.0, 1.66, 0.0)
	root.add_child(flame_pivot)

	var ph := randf_range(0.0, TAU)
	var fmat := ShaderMaterial.new()
	fmat.shader = _flame_shader
	fmat.set_shader_parameter("seed_offset", ph * 2.1)
	fmat.set_shader_parameter("speed", randf_range(2.3, 3.0))
	fmat.set_shader_parameter("intensity", 4.2)
	fmat.set_shader_parameter("wind_lean", randf_range(-0.08, 0.14))

	for fi in range(3):
		var card := MeshInstance3D.new()
		card.mesh = _flame_quad
		card.material_override = fmat
		card.position = Vector3(0.0, 0.36, 0.0)
		card.rotation.y = float(fi) * (PI / 3.0)
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame_pivot.add_child(card)

	# Glowing hot core tucked inside the forged iron basket
	var core := MeshInstance3D.new()
	var cm_core := SphereMesh.new()
	cm_core.radius = 0.085
	cm_core.height = 0.16
	cm_core.radial_segments = 7
	cm_core.rings = 4
	core.mesh = cm_core
	core.material_override = _mat_flame_inner
	core.position = Vector3(0.0, 0.06, 0.0)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame_pivot.add_child(core)

	# Rising glowing sparks/embers swirling upward off the torch
	var embers: Array[MeshInstance3D] = []
	for _e in range(6):
		var emb := MeshInstance3D.new()
		emb.mesh = _ember_mesh
		emb.material_override = _mat_ember
		emb.position = Vector3(0.0, 1.85, 0.0)
		emb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(emb)
		embers.append(emb)

	# Subtle curling smoke wisps above the licking flame tips
	var smokes: Array[MeshInstance3D] = []
	for _sm in range(3):
		var sm := MeshInstance3D.new()
		sm.mesh = _smoke_mesh
		sm.material_override = _mat_smoke
		sm.position = Vector3(0.0, 2.35, 0.0)
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(sm)
		smokes.append(sm)

	# Warm cozy flickering torchlight pool
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.68, 0.26)
	light.omni_range = 20.5
	light.omni_attenuation = 1.4
	light.light_energy = 3.2
	light.shadow_enabled = false
	light.position = Vector3(0.0, 2.02, 0.0)
	root.add_child(light)

	add_child(root)
	_torches.append({
		"node": root,
		"flame": flame_pivot,
		"light": light,
		"embers": embers,
		"smokes": smokes,
		"phase": ph,
	})
	emit_signal("torch_count_changed", _torches.size())


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_T:
			place_torch_at_player()
		elif kc == KEY_G:
			remove_nearest_torch()


func _process(delta: float) -> void:
	_time_acc += delta

	# Controller D-Pad Right = place torch, D-Pad Left = remove nearby torch
	var joy_ids := Input.get_connected_joypads()
	if not joy_ids.is_empty():
		var j := joy_ids[0]
		var place_now := Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_RIGHT)
		if place_now and not _prev_joy_place:
			place_torch_at_player()
		_prev_joy_place = place_now

		var rem_now := Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_LEFT)
		if rem_now and not _prev_joy_remove:
			remove_nearest_torch()
		_prev_joy_remove = rem_now
	else:
		_prev_joy_place = false
		_prev_joy_remove = false

	# Animate organic roaring flames, spiraling sparks, smoke wisps & color-shifting firelight
	for t: Dictionary in _torches:
		var ph: float = t["phase"]
		var flicker := 0.80 + 0.18 * sin(_time_acc * 10.5 + ph) + 0.12 * sin(_time_acc * 19.3 + ph * 2.1) + 0.06 * sin(_time_acc * 31.0 + ph)
		var flame: Node3D = t["flame"]
		flame.scale = Vector3(0.94 + 0.10 * sin(_time_acc * 12.2 + ph), clampf(flicker * 1.06, 0.74, 1.28), 0.94 + 0.10 * cos(_time_acc * 11.4 + ph))
		flame.rotation = Vector3(sin(_time_acc * 5.8 + ph) * 0.08, 0.0, cos(_time_acc * 5.2 + ph) * 0.08)

		var light: OmniLight3D = t["light"]
		light.light_energy = 3.0 * flicker
		var warm_t := clampf((flicker - 0.75) / 0.45, 0.0, 1.0)
		light.light_color = Color(1.0, 0.54, 0.16).lerp(Color(1.0, 0.80, 0.36), warm_t)

		var embers: Array = t["embers"]
		for ei in range(embers.size()):
			var emb: MeshInstance3D = embers[ei]
			var ep := fposmod(_time_acc * (0.58 + float(ei) * 0.11) + ph + float(ei) * 0.19, 1.0)
			var ang := _time_acc * (3.1 + float(ei) * 0.4) + ph + float(ei) * 1.3
			emb.position = Vector3(
				sin(ang) * (0.05 + ep * 0.34),
				1.76 + ep * 1.65,
				cos(ang) * (0.05 + ep * 0.34)
			)
			var es := (1.0 - ep * ep) * (0.75 + 0.45 * absf(sin(_time_acc * 22.0 + float(ei) * 3.0)))
			emb.scale = Vector3.ONE * es

		var smokes: Array = t.get("smokes", [])
		for si in range(smokes.size()):
			var sm: MeshInstance3D = smokes[si]
			var sp := fposmod(_time_acc * (0.28 + float(si) * 0.04) + ph + float(si) * 0.33, 1.0)
			sm.position = Vector3(
				sin(_time_acc * 1.4 + float(si) * 2.2) * (0.08 + sp * 0.28) + sp * 0.22,
				2.18 + sp * 1.55,
				cos(_time_acc * 1.2 + float(si) * 1.8) * (0.08 + sp * 0.22)
			)
			var ss := lerpf(0.65, 2.05, sp) * (1.0 - smoothstep(0.65, 1.0, sp))
			sm.scale = Vector3.ONE * maxf(ss, 0.02)
