class_name RockThrowSystem
extends Node3D

signal water_splashed(strength: float)

var _terrain: TerrainGenerator
var _player: PlayerController
var _water_mat: ShaderMaterial

var _rock_mesh: ArrayMesh
var _rock_mat: StandardMaterial3D
var _droplet_mesh: SphereMesh
var _droplet_mat: StandardMaterial3D

var _rocks: Array[Dictionary] = []
var _splashes: Array[Dictionary] = []
# Rolling ring buffer of up to 8 live ripples: Vector4(world_x, world_z, age_sec, strength)
var _ripples: Array[Vector4] = []

var _was_player_in_water: bool = false
var _swim_ripple_timer: float = 0.0
var _charge_time: float = 0.0
var _charging: bool = false
var _prev_joy_throw: bool = false
var _rclick_tracking: bool = false
var _rclick_start: Vector2 = Vector2.ZERO


func _ready() -> void:
	_setup_resources()


func _setup_resources() -> void:
	if _rock_mesh == null:
		var sphere := SphereMesh.new()
		sphere.radius = 0.5
		sphere.height = 0.84
		sphere.radial_segments = 8
		sphere.rings = 5
		var st := SurfaceTool.new()
		st.create_from(sphere, 0)
		var arr := st.commit_to_arrays()
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in range(verts.size()):
			var v := verts[i]
			var j := 1.0 + sin(v.x * 5.1) * cos(v.z * 4.4) * 0.22
			verts[i] = Vector3(v.x * j, v.y * 0.82 * j, v.z * j)
		arr[Mesh.ARRAY_VERTEX] = verts
		var raw := ArrayMesh.new()
		raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var st2 := SurfaceTool.new()
		st2.create_from(raw, 0)
		st2.generate_normals()
		_rock_mesh = st2.commit()

	if _rock_mat == null:
		var rock_tex := TextureGenerator.get_rock_textures()
		_rock_mat = StandardMaterial3D.new()
		_rock_mat.albedo_color = Color(0.50, 0.48, 0.46)
		_rock_mat.albedo_texture = rock_tex["albedo"]
		_rock_mat.normal_enabled = true
		_rock_mat.normal_texture = rock_tex["normal"]
		_rock_mat.uv1_triplanar = true
		_rock_mat.roughness = 0.86

	if _droplet_mesh == null:
		_droplet_mesh = SphereMesh.new()
		_droplet_mesh.radius = 0.11
		_droplet_mesh.height = 0.22
		_droplet_mesh.radial_segments = 5
		_droplet_mesh.rings = 3

	if _droplet_mat == null:
		_droplet_mat = StandardMaterial3D.new()
		_droplet_mat.albedo_color = Color(0.86, 0.94, 1.0, 0.85)
		_droplet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_droplet_mat.roughness = 0.12
		_droplet_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func setup(terrain: TerrainGenerator, player: PlayerController, water_mat: ShaderMaterial) -> void:
	_terrain = terrain
	_player = player
	_water_mat = water_mat
	_setup_resources()


func add_ripple(world_xz: Vector2, strength: float) -> void:
	var clamped_s := clampf(strength, 0.22, 2.2)
	_ripples.append(Vector4(world_xz.x, world_xz.y, 0.0, clamped_s))
	if _ripples.size() > 8:
		_ripples.remove_at(0)
	if clamped_s >= 0.34:
		emit_signal("water_splashed", clamped_s)


func throw_rock(charge_ratio: float = -1.0) -> void:
	if _terrain == null or _player == null:
		return
	_setup_resources()

	var ratio := clampf(charge_ratio, 0.0, 1.0) if charge_ratio >= 0.0 else randf_range(0.15, 0.72)
	var rock_size := lerpf(0.24, 0.76, ratio)
	var launch_speed := lerpf(13.5, 29.0, ratio)

	var cam := get_viewport().get_camera_3d()
	var dir := Vector3(-sin(_player.rotation.y), 0.34, -cos(_player.rotation.y)).normalized()
	if cam != null:
		var look := -cam.global_basis.z
		dir = Vector3(look.x, clampf(look.y + 0.38, 0.16, 0.78), look.z).normalized()

	var spawn_pos := _player.global_position + Vector3(0.0, 1.55, 0.0) + dir * 0.95
	var mi := MeshInstance3D.new()
	mi.name = "ThrownRock"
	mi.mesh = _rock_mesh
	mi.material_override = _rock_mat
	mi.scale = Vector3.ONE * rock_size
	mi.position = spawn_pos
	add_child(mi)

	_rocks.append({
		"node": mi,
		"vel": dir * launch_speed + Vector3(_player.velocity.x * 0.35, 2.2, _player.velocity.z * 0.35),
		"size": rock_size,
		"spin": Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0)),
		"age": 0.0,
		"splashed": false,
		"bounces": 0,
	})


func _spawn_splash_burst(world_pos: Vector3, strength: float) -> void:
	var count := clampi(int(6 + strength * 7.0), 6, 18)
	for _i in range(count):
		var dm := MeshInstance3D.new()
		dm.mesh = _droplet_mesh
		dm.material_override = _droplet_mat
		dm.position = world_pos + Vector3(0.0, 0.18, 0.0)
		var ds := randf_range(0.55, 1.25) * clampf(strength, 0.5, 1.6)
		dm.scale = Vector3.ONE * ds
		add_child(dm)
		var a := randf_range(0.0, TAU)
		var out_spd := randf_range(1.6, 4.8) * clampf(strength, 0.5, 1.6)
		_splashes.append({
			"node": dm,
			"vel": Vector3(cos(a) * out_spd, randf_range(3.8, 7.6) * clampf(strength, 0.55, 1.65), sin(a) * out_spd),
			"age": 0.0,
			"life": randf_range(0.55, 0.95),
		})


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_R:
			_charging = true
			_charge_time = 0.0
	elif event is InputEventKey and not event.pressed:
		if (event as InputEventKey).keycode == KEY_R and _charging:
			_charging = false
			throw_rock(clampf(_charge_time / 0.85, 0.0, 1.0))
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_rclick_tracking = true
				_rclick_start = mb.position
			elif _rclick_tracking:
				_rclick_tracking = false
				if mb.position.distance_to(_rclick_start) < 8.0:
					throw_rock()


func _process(delta: float) -> void:
	if _terrain == null:
		return

	if _charging:
		_charge_time = minf(_charge_time + delta, 1.0)

	# Controller R1 (right shoulder) charges and throws rocks cleanly (no duplicate bindings!)
	var joy_ids := Input.get_connected_joypads()
	if not joy_ids.is_empty():
		var j := joy_ids[0]
		var throw_now := Input.is_joy_button_pressed(j, JOY_BUTTON_RIGHT_SHOULDER)
		if throw_now and not _prev_joy_throw:
			_charging = true
			_charge_time = 0.0
		elif not throw_now and _prev_joy_throw and _charging:
			_charging = false
			throw_rock(clampf(_charge_time / 0.85, 0.0, 1.0))
		_prev_joy_throw = throw_now
	else:
		_prev_joy_throw = false

	_update_player_water_splashes(delta)
	_update_rocks(delta)
	_update_splashes(delta)
	_update_ripples_uniform(delta)


func _update_player_water_splashes(delta: float) -> void:
	if _player == null:
		return
	var water_y := _terrain.water_level
	var ground_y := _terrain.get_height_at(_player.global_position.x, _player.global_position.z)
	var over_water := ground_y < water_y - 0.15
	var in_water := over_water and _player.global_position.y <= water_y + 0.25

	if in_water and not _was_player_in_water:
		# Big splash scaled by drop speed when landing or diving into the lake/ponds!
		var drop_spd := absf(_player.velocity.y)
		var strength := clampf(0.55 + drop_spd * 0.10, 0.55, 1.85)
		var hit_pos := Vector3(_player.global_position.x, water_y, _player.global_position.z)
		add_ripple(Vector2(hit_pos.x, hit_pos.z), strength)
		_spawn_splash_burst(hit_pos, strength)
	elif in_water:
		# Soft trailing wake ripples while wading/swimming
		var h_spd := Vector2(_player.velocity.x, _player.velocity.z).length()
		if h_spd > 0.8:
			_swim_ripple_timer -= delta
			if _swim_ripple_timer <= 0.0:
				_swim_ripple_timer = clampf(0.58 - h_spd * 0.04, 0.24, 0.58)
				add_ripple(Vector2(_player.global_position.x, _player.global_position.z), clampf(0.28 + h_spd * 0.05, 0.28, 0.65))

	_was_player_in_water = in_water


func _update_rocks(delta: float) -> void:
	var water_y := _terrain.water_level
	var remove_ids: Array[int] = []

	for i in range(_rocks.size()):
		var r: Dictionary = _rocks[i]
		var node: Node3D = r["node"]
		var vel: Vector3 = r["vel"]
		var age: float = float(r["age"]) + delta
		r["age"] = age

		vel.y -= 20.5 * delta
		node.position += vel * delta
		node.rotation += (r["spin"] as Vector3) * delta

		# Water impact -> big ripple & splash scaled directly by rock size * impact speed!
		if not r["splashed"] and node.position.y <= water_y:
			var ground_below := _terrain.get_height_at(node.position.x, node.position.z)
			if ground_below < water_y - 0.1:
				r["splashed"] = true
				var impact_spd := vel.length()
				var rock_sz: float = r["size"]
				var splash_strength := clampf(rock_sz * impact_spd * 0.16, 0.35, 2.2)
				var hit_pos := Vector3(node.position.x, water_y, node.position.z)
				add_ripple(Vector2(hit_pos.x, hit_pos.z), splash_strength)
				_spawn_splash_burst(hit_pos, splash_strength)
				# Slow down sharply underwater
				vel *= 0.28

		# Ground bounce & settle
		var ground_y := _terrain.get_height_at(node.position.x, node.position.z) + float(r["size"]) * 0.35
		if node.position.y <= ground_y:
			node.position.y = ground_y
			if int(r["bounces"]) < 2 and absf(vel.y) > 2.2:
				vel.y = -vel.y * 0.36
				vel.x *= 0.58
				vel.z *= 0.58
				r["bounces"] = int(r["bounces"]) + 1
			else:
				vel *= 0.72
				r["spin"] = (r["spin"] as Vector3) * 0.7

		r["vel"] = vel
		if age > 10.0:
			remove_ids.append(i)

	for idx in range(remove_ids.size() - 1, -1, -1):
		var ri := remove_ids[idx]
		var old_n: Node = _rocks[ri]["node"]
		if is_instance_valid(old_n):
			old_n.queue_free()
		_rocks.remove_at(ri)


func _update_splashes(delta: float) -> void:
	var remove_ids: Array[int] = []
	for i in range(_splashes.size()):
		var s: Dictionary = _splashes[i]
		var age: float = float(s["age"]) + delta
		var life: float = s["life"]
		var node: MeshInstance3D = s["node"]
		if age >= life:
			remove_ids.append(i)
			continue
		var vel: Vector3 = s["vel"]
		vel.y -= 17.0 * delta
		node.position += vel * delta
		var fade := 1.0 - (age / life)
		node.scale *= clampf(0.95 + fade * 0.05, 0.85, 1.0)
		s["vel"] = vel
		s["age"] = age

	for idx in range(remove_ids.size() - 1, -1, -1):
		var ri := remove_ids[idx]
		var old_n: Node = _splashes[ri]["node"]
		if is_instance_valid(old_n):
			old_n.queue_free()
		_splashes.remove_at(ri)


func _update_ripples_uniform(delta: float) -> void:
	var kept: Array[Vector4] = []
	for imp: Vector4 in _ripples:
		var new_age := imp.z + delta
		var max_life := 2.4 + imp.w * 2.0
		if new_age < max_life:
			kept.append(Vector4(imp.x, imp.y, new_age, imp.w))
	_ripples = kept

	if _water_mat != null:
		var padded: Array[Vector4] = []
		for i in range(8):
			if i < _ripples.size():
				padded.append(_ripples[i])
			else:
				padded.append(Vector4(0.0, 0.0, 99.0, 0.0))
		_water_mat.set_shader_parameter("impact_ripples", padded)
		_water_mat.set_shader_parameter("ripple_count", float(_ripples.size()))
