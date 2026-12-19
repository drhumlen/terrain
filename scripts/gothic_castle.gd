class_name GothicCastle
extends Node3D

var _window_mat: StandardMaterial3D
var _rose_mat: StandardMaterial3D
var _flame_mat: StandardMaterial3D
var _castle_lights: Array[OmniLight3D] = []
var _banners: Array[MeshInstance3D] = []
var _time_acc: float = 0.0
var _glow_factor: float = 0.65

var _mat_stone: StandardMaterial3D
var _mat_stone_dark: StandardMaterial3D
var _mat_roof: StandardMaterial3D
var _mat_snow: StandardMaterial3D
var _mat_banner: StandardMaterial3D


func _ready() -> void:
	_setup_materials()


func _setup_materials() -> void:
	if _mat_stone != null:
		return

	_mat_stone = StandardMaterial3D.new()
	_mat_stone.albedo_color = Color(0.28, 0.27, 0.30) # Cool weathered gothic granite
	_mat_stone.roughness = 0.90

	_mat_stone_dark = StandardMaterial3D.new()
	_mat_stone_dark.albedo_color = Color(0.18, 0.18, 0.21) # Deep charcoal buttress/plinth stone
	_mat_stone_dark.roughness = 0.92

	_mat_roof = StandardMaterial3D.new()
	_mat_roof.albedo_color = Color(0.12, 0.15, 0.22) # Dark gothic slate roofs
	_mat_roof.roughness = 0.58
	_mat_roof.metallic = 0.18

	_mat_snow = StandardMaterial3D.new()
	_mat_snow.albedo_color = Color(0.92, 0.95, 1.0)
	_mat_snow.roughness = 0.52

	_mat_banner = StandardMaterial3D.new()
	_mat_banner.albedo_color = Color(0.58, 0.11, 0.14) # Royal gothic crimson
	_mat_banner.roughness = 0.85
	_mat_banner.cull_mode = BaseMaterial3D.CULL_DISABLED

	_window_mat = StandardMaterial3D.new()
	_window_mat.albedo_color = Color(1.0, 0.82, 0.44)
	_window_mat.emission_enabled = true
	_window_mat.emission = Color(1.0, 0.66, 0.24)
	_window_mat.emission_energy_multiplier = 2.4

	_rose_mat = StandardMaterial3D.new()
	_rose_mat.albedo_color = Color(1.0, 0.72, 0.46)
	_rose_mat.emission_enabled = true
	_rose_mat.emission = Color(0.98, 0.56, 0.26)
	_rose_mat.emission_energy_multiplier = 2.8

	_flame_mat = StandardMaterial3D.new()
	_flame_mat.albedo_color = Color(1.0, 0.85, 0.35)
	_flame_mat.emission_enabled = true
	_flame_mat.emission = Color(1.0, 0.58, 0.16)
	_flame_mat.emission_energy_multiplier = 4.2


func _clear() -> void:
	for child in get_children():
		child.queue_free()
	_castle_lights.clear()
	_banners.clear()


func place_on_terrain(terrain: TerrainGenerator) -> void:
	_setup_materials()
	_clear()

	# Find a dramatic elevated ridge/promontory overlooking the central lake!
	var best_pos := Vector3(-85.0, terrain.water_level + 18.0, -95.0)
	var best_score := -99999.0
	var water_y := terrain.water_level

	for i in range(48):
		var angle := (float(i) / 48.0) * TAU
		for dist: float in [115.0, 145.0, 175.0, 210.0]:
			var wx: float = cos(angle) * dist
			var wz: float = sin(angle) * dist
			var wy := terrain.get_height_at(wx, wz)
			var n := terrain.get_normal_at(wx, wz)
			if wy < water_y + 12.0 or wy > water_y + 52.0:
				continue
			if n.y < 0.76:
				continue
			# Favor dramatic northern/northwestern skyline opposite typical spawn view
			var elev_pref := -absf((wy - water_y) - 28.0) * 0.35
			var skyline_bonus := sin(-angle - 0.6) * 6.0
			var score := n.y * 12.0 + elev_pref + skyline_bonus
			if score > best_score:
				best_score = score
				best_pos = Vector3(wx, wy, wz)

	global_position = best_pos
	# Face the grand gatehouse & rose window toward the central lake!
	var to_lake := Vector3(-best_pos.x, 0.0, -best_pos.z)
	if to_lake.length_squared() > 0.01:
		rotation.y = atan2(-to_lake.x, -to_lake.z)

	_build_castle()
	set_glow_factor(_glow_factor)


func _build_castle() -> void:
	# Massive stone foundation plinth sinking deep into the hillside so walls never float
	_add_box(Vector3(38.0, 18.0, 46.0), Vector3(0.0, -8.5, 0.0), _mat_stone_dark)
	_add_box(Vector3(36.0, 1.2, 44.0), Vector3(0.0, 0.4, 0.0), _mat_stone)

	# Outer curtain walls + crenellated battlements
	_build_curtain_wall(Vector3(-16.5, 5.2, 0.0), Vector3(2.2, 9.6, 40.0), true)
	_build_curtain_wall(Vector3(16.5, 5.2, 0.0), Vector3(2.2, 9.6, 40.0), true)
	_build_curtain_wall(Vector3(0.0, 5.2, 19.5), Vector3(34.0, 9.6, 2.2), false)
	# Front curtain wall flanks framing the gatehouse
	_build_curtain_wall(Vector3(-11.0, 5.2, -19.5), Vector3(13.0, 9.6, 2.2), false)
	_build_curtain_wall(Vector3(11.0, 5.2, -19.5), Vector3(13.0, 9.6, 2.2), false)

	# 4 Corner watch towers with soaring gothic slate spires
	var corner_positions := [
		Vector3(-16.5, 0.0, -19.5),
		Vector3(16.5, 0.0, -19.5),
		Vector3(-16.5, 0.0, 19.5),
		Vector3(16.5, 0.0, 19.5),
	]
	for i in range(corner_positions.size()):
		var cp: Vector3 = corner_positions[i]
		_build_spire_tower(cp, 3.3, 18.5 + (2.5 if cp.z > 0 else 0.0), 11.5, i % 2 == 0)

	# Grand Gatehouse facing the lake (-Z)
	_build_gatehouse(Vector3(0.0, 0.0, -20.5))

	# Central Gothic Cathedral Hall / Great Nave
	_build_great_hall(Vector3(0.0, 0.5, 1.5))

	# Towering Central Keep (Donjon) rising high behind the nave
	_build_main_keep(Vector3(0.0, 0.5, 12.5))

	# Warm courtyard glow lights for dramatic twilight/night silhouette
	_add_castle_light(Vector3(0.0, 6.5, -24.0), Color(1.0, 0.72, 0.34), 26.0, 2.0)
	_add_castle_light(Vector3(0.0, 14.0, -6.5), Color(1.0, 0.66, 0.28), 32.0, 1.8)
	_add_castle_light(Vector3(0.0, 26.0, 12.5), Color(1.0, 0.76, 0.38), 34.0, 1.7)


func _build_curtain_wall(pos: Vector3, size: Vector3, along_z: bool) -> void:
	_add_box(size, pos, _mat_stone)
	var top_y := pos.y + size.y * 0.5
	var snow_strip := Vector3(size.x * 0.92, 0.32, size.z * 0.92)
	_add_box(snow_strip, Vector3(pos.x, top_y + 0.16, pos.z), _mat_snow)

	# Battlement merlons along the wall top
	var span := size.z if along_z else size.x
	var count := int(span / 3.2)
	for i in range(count):
		var offset := -span * 0.44 + (float(i) / maxf(float(count - 1), 1.0)) * span * 0.88
		var m_pos := pos + (Vector3(0.0, size.y * 0.5 + 0.85, offset) if along_z else Vector3(offset, size.y * 0.5 + 0.85, 0.0))
		var m_size := Vector3(2.4, 1.5, 1.4) if along_z else Vector3(1.4, 1.5, 2.4)
		_add_box(m_size, m_pos, _mat_stone_dark)


func _build_spire_tower(base_pos: Vector3, radius: float, wall_h: float, spire_h: float, add_banner: bool) -> void:
	# Shaft
	_add_cylinder(radius, radius * 1.06, wall_h, 10, base_pos + Vector3(0.0, wall_h * 0.5, 0.0), _mat_stone)
	# Heavy plinth ring
	_add_cylinder(radius * 1.18, radius * 1.28, 3.4, 10, base_pos + Vector3(0.0, 1.7, 0.0), _mat_stone_dark)
	# Corbeled parapet crown
	_add_cylinder(radius * 1.22, radius * 1.05, 1.8, 10, base_pos + Vector3(0.0, wall_h + 0.3, 0.0), _mat_stone_dark)

	# Steep Gothic octagonal spire roof
	_add_cone(radius * 1.38, spire_h, 8, base_pos + Vector3(0.0, wall_h + 1.1 + spire_h * 0.5, 0.0), _mat_roof)
	# Delicate snow collar around spire base
	_add_cone(radius * 1.40, 2.6, 8, base_pos + Vector3(0.0, wall_h + 2.35, 0.0), _mat_snow)

	# Needle finial spire
	_add_cylinder(0.06, 0.14, 3.8, 6, base_pos + Vector3(0.0, wall_h + 1.1 + spire_h + 1.7, 0.0), _mat_stone_dark)

	# Tall glowing lancet windows around the upper tower shaft
	for s in range(4):
		var a := float(s) * PI * 0.5
		var wpos := base_pos + Vector3(sin(a) * (radius + 0.04), wall_h * 0.68, cos(a) * (radius + 0.04))
		var win := _add_box(Vector3(0.68, 2.6, 0.18), wpos, _window_mat)
		win.rotation.y = a

	# Optional fluttering crimson banner
	if add_banner:
		var flag := _add_box(Vector3(0.08, 1.4, 3.2), base_pos + Vector3(0.0, wall_h + spire_h + 2.1, 1.6), _mat_banner)
		_banners.append(flag)


func _build_gatehouse(pos: Vector3) -> void:
	# Twin flanking round gate towers
	_build_spire_tower(pos + Vector3(-5.2, 0.0, 0.0), 2.8, 16.5, 9.2, false)
	_build_spire_tower(pos + Vector3(5.2, 0.0, 0.0), 2.8, 16.5, 9.2, false)

	# Central arch bridge block
	_add_box(Vector3(8.0, 12.5, 5.2), pos + Vector3(0.0, 6.25, 0.0), _mat_stone)
	# Dark recessed pointed archway door
	_add_box(Vector3(4.2, 6.4, 0.8), pos + Vector3(0.0, 3.2, -2.35), _mat_stone_dark)
	# Snow-capped gable over gatehouse
	_add_box(Vector3(8.6, 0.5, 5.6), pos + Vector3(0.0, 12.75, 0.0), _mat_snow)

	# Twin glowing gatehouse braziers flanking the entrance
	for side: float in [-3.1, 3.1]:
		_add_cylinder(0.32, 0.22, 2.8, 6, pos + Vector3(side, 1.4, -3.4), _mat_stone_dark)
		var flame := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.42
		sm.height = 0.88
		flame.mesh = sm
		flame.material_override = _flame_mat
		flame.position = pos + Vector3(side, 3.1, -3.4)
		add_child(flame)


func _build_great_hall(pos: Vector3) -> void:
	# Main gothic nave body
	_add_box(Vector3(14.0, 15.0, 20.0), pos + Vector3(0.0, 7.5, 0.0), _mat_stone)

	# Pitched triangular gothic slate roof
	var roof_mesh := PrismMesh.new()
	roof_mesh.size = Vector3(15.6, 8.8, 21.2)
	var roof := MeshInstance3D.new()
	roof.mesh = roof_mesh
	roof.material_override = _mat_roof
	roof.position = pos + Vector3(0.0, 15.0 + 4.4, 0.0)
	add_child(roof)

	# Crisp ridge beam snow line along cathedral spine
	_add_box(Vector3(0.95, 0.45, 21.0), pos + Vector3(0.0, 23.9, 0.0), _mat_snow)

	# Iconic glowing circular Rose Window facing the lake!
	var rose := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 3.1
	cm.bottom_radius = 3.1
	cm.height = 0.35
	cm.radial_segments = 16
	rose.mesh = cm
	rose.material_override = _rose_mat
	rose.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	rose.position = pos + Vector3(0.0, 11.2, -10.05)
	add_child(rose)

	# Stone tracery ring framing the rose window
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.85
	tm.outer_radius = 3.45
	ring.mesh = tm
	ring.material_override = _mat_stone_dark
	ring.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	ring.position = pos + Vector3(0.0, 11.2, -10.12)
	add_child(ring)

	# Gothic flying buttresses + tall glowing stained-glass lancet windows along both flanks
	for side: float in [-1.0, 1.0]:
		for i in range(4):
			var z_off := -6.6 + float(i) * 4.4
			# Tall exterior buttress pier
			_add_box(Vector3(1.5, 13.5, 1.4), pos + Vector3(side * 9.8, 6.75, z_off), _mat_stone_dark)
			# Pointed pinnacle cap atop each buttress
			_add_cone(0.95, 3.6, 4, pos + Vector3(side * 9.8, 15.2, z_off), _mat_stone)
			# Arched flying buttress strut spanning into the nave wall
			var arch := _add_box(Vector3(3.4, 0.9, 1.0), pos + Vector3(side * 8.1, 11.6, z_off), _mat_stone)
			arch.rotation.z = side * -0.45

			# Glowing lancet window between buttresses
			if i < 3:
				var wz := z_off + 2.2
				_add_box(Vector3(0.24, 6.2, 1.55), pos + Vector3(side * 7.04, 8.6, wz), _window_mat)


func _build_main_keep(pos: Vector3) -> void:
	# Monumental central Gothic keep rising ~46m above the ridge!
	_add_box(Vector3(12.5, 29.0, 12.5), pos + Vector3(0.0, 14.5, 0.0), _mat_stone)
	# Heavy corner pilasters
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add_box(Vector3(2.2, 30.2, 2.2), pos + Vector3(sx * 5.8, 15.1, sz * 5.8), _mat_stone_dark)
			# Flanking bartizan mini-spires at the 4 corners of the keep crown!
			_build_spire_tower(pos + Vector3(sx * 6.0, 22.0, sz * 6.0), 1.6, 9.5, 7.6, false)

	# Soaring central cathedral spire
	_add_cone(8.4, 19.5, 4, pos + Vector3(0.0, 29.0 + 9.75, 0.0), _mat_roof)
	_add_cylinder(0.10, 0.24, 6.8, 6, pos + Vector3(0.0, 29.0 + 19.5 + 3.0, 0.0), _mat_stone_dark)

	var keep_banner := _add_box(Vector3(0.10, 1.8, 4.4), pos + Vector3(0.0, 52.8, 2.2), _mat_banner)
	_banners.append(keep_banner)

	# Tall luminous gothic windows near upper keep chamber
	for s in range(4):
		var a := float(s) * PI * 0.5
		var win_pos := pos + Vector3(sin(a) * 6.32, 22.5, cos(a) * 6.32)
		var w := _add_box(Vector3(2.2, 6.4, 0.25), win_pos, _window_mat)
		w.rotation.y = a


func _add_box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _add_cylinder(top_r: float, bot_r: float, h: float, segs: int, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _add_cone(r: float, h: float, segs: int, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _add_castle_light(pos: Vector3, col: Color, range_m: float, energy: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.omni_range = range_m
	l.omni_attenuation = 1.5
	l.light_energy = energy
	l.shadow_enabled = false
	l.position = pos
	add_child(l)
	_castle_lights.append(l)


func set_glow_factor(factor: float) -> void:
	_glow_factor = clampf(factor, 0.0, 1.2)
	if _window_mat != null:
		_window_mat.emission_energy_multiplier = 0.65 + _glow_factor * 3.4
	if _rose_mat != null:
		_rose_mat.emission_energy_multiplier = 0.85 + _glow_factor * 3.8
	for l in _castle_lights:
		if is_instance_valid(l):
			l.light_energy = 0.35 + _glow_factor * 2.4


func _process(delta: float) -> void:
	_time_acc += delta
	for i in range(_banners.size()):
		var b := _banners[i]
		if is_instance_valid(b):
			b.rotation.y = sin(_time_acc * 2.4 + float(i) * 1.7) * 0.16
