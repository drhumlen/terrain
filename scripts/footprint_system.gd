class_name FootprintSystem
extends Node3D

signal footstep_triggered(surface: String, intensity: float)

@export var max_footprints: int = 120
@export var footprint_lifetime: float = 28.0

var _terrain: TerrainGenerator
var _volcanoes: VolcanoSystem
var _player: PlayerController
var _snow_line_y: float = 46.0

var _print_mesh: BoxMesh
var _puff_mesh: SphereMesh
var _prints: Array[Dictionary] = []
var _puffs: Array[Dictionary] = []

var _step_dist_acc: float = 0.0
var _last_pos: Vector3 = Vector3.ZERO
var _left_foot: bool = true
var _was_grounded: bool = true


func _ready() -> void:
	_setup_resources()


func _setup_resources() -> void:
	if _print_mesh == null:
		_print_mesh = BoxMesh.new()
		_print_mesh.size = Vector3(0.22, 0.035, 0.36)
	if _puff_mesh == null:
		_puff_mesh = SphereMesh.new()
		_puff_mesh.radius = 0.14
		_puff_mesh.height = 0.24
		_puff_mesh.radial_segments = 6
		_puff_mesh.rings = 4


func setup(terrain: TerrainGenerator, player: PlayerController, volcanoes: VolcanoSystem = null) -> void:
	_terrain = terrain
	_player = player
	_volcanoes = volcanoes
	_snow_line_y = terrain.water_level + terrain.height_scale * 0.42
	_last_pos = player.global_position
	_setup_resources()


func sync_to_terrain(water_level: float, height_scale: float) -> void:
	_snow_line_y = water_level + height_scale * 0.42


func clear_all() -> void:
	for p: Dictionary in _prints:
		if is_instance_valid(p["node"]):
			(p["node"] as Node).queue_free()
	_prints.clear()
	for pf: Dictionary in _puffs:
		if is_instance_valid(pf["node"]):
			(pf["node"] as Node).queue_free()
	_puffs.clear()


func spawn_puff_burst(world_pos: Vector3, surface: String, count: int = 5, scale_mul: float = 1.0) -> void:
	var col := Color(0.95, 0.97, 1.0, 0.72) if surface == "snow" else Color(0.76, 0.72, 0.56, 0.48)
	for _i in range(count):
		var mi := MeshInstance3D.new()
		mi.mesh = _puff_mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = mat
		mi.position = world_pos + Vector3(randf_range(-0.22, 0.22), 0.10, randf_range(-0.22, 0.22))
		mi.scale = Vector3.ONE * randf_range(0.55, 1.05) * scale_mul
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var a := randf_range(0.0, TAU)
		var spd := randf_range(0.8, 2.2) * scale_mul
		_puffs.append({
			"node": mi,
			"mat": mat,
			"vel": Vector3(cos(a) * spd, randf_range(0.7, 1.8) * scale_mul, sin(a) * spd),
			"age": 0.0,
			"life": randf_range(0.45, 0.85),
			"base_alpha": col.a,
		})


func _get_surface_at(pos: Vector3) -> String:
	var water_y := _terrain.water_level
	# 1. Volcanic basalt slopes & crater rim
	if _volcanoes != null and _volcanoes.get_height_at(pos.x, pos.z) > -1000.0:
		return "volcanic"
	# 2. Shallow lakes, ponds, ocean & swimming
	if pos.y <= water_y + 0.35 and _terrain.get_height_at(pos.x, pos.z) < water_y + 0.2:
		return "water"
	# 3. Wet & dry shoreline sand
	if pos.y < water_y + 2.6:
		return "sand"
	# 4. Steep rocky mountain cliffs & scree
	if _terrain.get_normal_at(pos.x, pos.z).y < 0.80:
		return "rock"
	# 5. High snowy mountain fields
	if pos.y >= _snow_line_y - 3.5:
		return "snow"
	# 6. Lush grassy meadows & wildflower valleys
	return "grass"


func _stamp_snow_footprint(pos: Vector3, yaw: float) -> void:
	if _prints.size() >= max_footprints:
		var old: Dictionary = _prints.pop_front()
		if is_instance_valid(old["node"]):
			(old["node"] as Node).queue_free()

	var side_offset := Vector3(cos(yaw), 0.0, -sin(yaw)) * (-0.16 if _left_foot else 0.16)
	_left_foot = not _left_foot
	var fpos := pos + side_offset
	var fy := _terrain.get_height_at(fpos.x, fpos.z)
	var n := _terrain.get_normal_at(fpos.x, fpos.z)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.54, 0.64, 0.80, 0.68) # Cool pressed snow shadow indent
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.88

	var mi := MeshInstance3D.new()
	mi.mesh = _print_mesh
	mi.material_override = mat
	var align_q := Quaternion(Vector3.UP, n)
	mi.basis = Basis(align_q) * Basis(Vector3.UP, yaw)
	mi.position = Vector3(fpos.x, fy + 0.025, fpos.z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

	_prints.append({
		"node": mi,
		"mat": mat,
		"age": 0.0,
		"base_alpha": 0.68,
	})


func _process(delta: float) -> void:
	if _terrain == null or _player == null:
		return

	var cur_pos := _player.global_position
	var surface := _get_surface_at(cur_pos)

	# Landing burst from jump or paraglider!
	if _player.is_grounded and not _was_grounded:
		if surface != "water":
			spawn_puff_burst(cur_pos, surface, 7, 1.35)
			emit_signal("footstep_triggered", surface, 1.45)
	_was_grounded = _player.is_grounded

	# Alternating footsteps, snow prints & tiny movement puffs
	if _player.is_grounded or _player.is_swimming:
		var step_delta := Vector2(cur_pos.x - _last_pos.x, cur_pos.z - _last_pos.z).length()
		_step_dist_acc += step_delta
		var stride_len := 1.45 if _player.is_sprinting else 1.25
		if _step_dist_acc >= stride_len:
			_step_dist_acc = 0.0
			var step_int := 1.25 if _player.is_sprinting else 0.90
			if surface == "snow":
				_stamp_snow_footprint(cur_pos, _player.rotation.y)
				spawn_puff_burst(cur_pos, "snow", 2, 0.72)
			elif surface == "sand":
				spawn_puff_burst(cur_pos, "grass", 2, 0.58)
			elif surface == "rock" or surface == "volcanic":
				spawn_puff_burst(cur_pos, "grass", 1, 0.45)
			elif surface == "grass" and _player.is_sprinting:
				spawn_puff_burst(cur_pos, "grass", 2, 0.65)
			emit_signal("footstep_triggered", surface, step_int)
	_last_pos = cur_pos

	# Slowly fade snow footprints away as drifting snow fills them in
	var p_i := _prints.size() - 1
	while p_i >= 0:
		var p: Dictionary = _prints[p_i]
		var age: float = float(p["age"]) + delta
		if age >= footprint_lifetime:
			if is_instance_valid(p["node"]):
				(p["node"] as Node).queue_free()
			_prints.remove_at(p_i)
		else:
			p["age"] = age
			var fade := 1.0 - smoothstep(footprint_lifetime * 0.55, footprint_lifetime, age)
			var mat: StandardMaterial3D = p["mat"]
			mat.albedo_color.a = float(p["base_alpha"]) * fade
		p_i -= 1

	# Drift and fade soft landing/footstep puffs
	var pf_i := _puffs.size() - 1
	while pf_i >= 0:
		var pf: Dictionary = _puffs[pf_i]
		var age: float = float(pf["age"]) + delta
		var life: float = pf["life"]
		if age >= life:
			if is_instance_valid(pf["node"]):
				(pf["node"] as Node).queue_free()
			_puffs.remove_at(pf_i)
		else:
			pf["age"] = age
			var node: MeshInstance3D = pf["node"]
			node.position += (pf["vel"] as Vector3) * delta
			pf["vel"] = (pf["vel"] as Vector3) * (1.0 - delta * 2.8)
			node.scale += Vector3.ONE * (delta * 0.65)
			var mat: StandardMaterial3D = pf["mat"]
			mat.albedo_color.a = float(pf["base_alpha"]) * (1.0 - age / life)
		pf_i -= 1
