class_name FireworkSystem
extends Node3D

signal launch_requested()

const FIREWORK_COST: int = 10

var _terrain: TerrainGenerator
var _player: Node3D
var _audio: AudioSystem
var _rockets: Array[Dictionary] = []
var _stars: Array[Dictionary] = []
var _lights: Array[Dictionary] = []
var _trails: Array[Dictionary] = []
var _star_mesh: SphereMesh
var _flare_mesh: SphereMesh
var _trail_mesh: SphereMesh
var _shell_cycle: int = 0
var _color_cycle: int = 0
var _prev_joy_firework: bool = false


func _ready() -> void:
	_star_mesh = SphereMesh.new()
	_star_mesh.radius = 0.24
	_star_mesh.height = 0.48
	_star_mesh.radial_segments = 6
	_star_mesh.rings = 4

	_flare_mesh = SphereMesh.new()
	_flare_mesh.radius = 0.62
	_flare_mesh.height = 1.24
	_flare_mesh.radial_segments = 8
	_flare_mesh.rings = 6

	_trail_mesh = SphereMesh.new()
	_trail_mesh.radius = 0.14
	_trail_mesh.height = 0.28
	_trail_mesh.radial_segments = 5
	_trail_mesh.rings = 3


func setup(terrain: TerrainGenerator, player: Node3D, audio_sys: AudioSystem) -> void:
	_terrain = terrain
	_player = player
	_audio = audio_sys


func clear_all() -> void:
	for group: Array in [_rockets, _stars, _lights, _trails]:
		for item: Dictionary in group:
			var n: Node = item.get("node")
			if is_instance_valid(n):
				n.queue_free()
		group.clear()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_K:
			emit_signal("launch_requested")


func launch(collected_colors: Array[Color]) -> void:
	if _player == null:
		return

	var default_palette: Array[Color] = [
		Color(0.95, 0.22, 0.34), # Ruby
		Color(0.16, 0.90, 0.50), # Emerald
		Color(0.70, 0.36, 1.0),  # Amethyst
		Color(1.0, 0.80, 0.24),  # Gold
		Color(0.88, 0.94, 1.0),  # Silver
		Color(1.0, 0.50, 0.22),  # Copper
	]
	var palette := collected_colors if not collected_colors.is_empty() else default_palette
	var primary: Color = palette[_color_cycle % palette.size()]
	var secondary: Color = palette[(_color_cycle + 1) % palette.size()]
	if secondary.is_equal_approx(primary):
		secondary = Color(1.0, 0.94, 0.78).lerp(primary, 0.35)
	_color_cycle += 1

	var style := _shell_cycle % 5
	_shell_cycle += 1

	# Launch forward at a dramatic ~50-58° arc so it detonates clearly ahead of the traveler!
	var fwd := Vector3(-sin(_player.rotation.y), 0.0, -cos(_player.rotation.y))
	var start_pos := _player.global_position + fwd * 3.4 + Vector3(0.0, 1.35, 0.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.94, 0.78)
	mat.emission_enabled = true
	mat.emission = primary.lerp(Color(1.0, 0.92, 0.72), 0.48)
	mat.emission_energy_multiplier = 7.5
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var rocket_mi := MeshInstance3D.new()
	rocket_mi.mesh = _star_mesh
	rocket_mi.material_override = mat
	rocket_mi.scale = Vector3(0.95, 2.2, 0.95)
	rocket_mi.position = start_pos
	rocket_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rocket_mi)

	var r_light := OmniLight3D.new()
	r_light.light_color = primary.lerp(Color(1.0, 0.88, 0.65), 0.45)
	r_light.omni_range = 42.0
	r_light.omni_attenuation = 1.15
	r_light.light_energy = 6.0
	r_light.shadow_enabled = false
	rocket_mi.add_child(r_light)

	var forward_spd := randf_range(24.0, 32.0)
	var upward_spd := randf_range(31.0, 39.0)
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var drift := fwd * forward_spd + right * randf_range(-3.2, 3.2) + Vector3(0.0, upward_spd, 0.0)
	_rockets.append({
		"node": rocket_mi,
		"vel": drift,
		"primary": primary,
		"secondary": secondary,
		"style": style,
		"age": 0.0,
		"fuse": randf_range(1.25, 1.65),
		"trail_timer": 0.0,
	})

	if _audio != null:
		_audio.play_firework_launch()


func launch_at(origin: Vector3, collected_colors: Array[Color], quiet: bool = false) -> void:
	# Launches a bright straight-up beacon firework from any world position (e.g. waiting animals!)
	var default_palette: Array[Color] = [
		Color(1.0, 0.24, 0.34),
		Color(1.0, 0.84, 0.30),
		Color(0.24, 0.94, 0.56),
		Color(0.36, 0.78, 1.0),
	]
	var palette := collected_colors if not collected_colors.is_empty() else default_palette
	var primary: Color = palette[_color_cycle % palette.size()]
	var secondary: Color = palette[(_color_cycle + 1) % palette.size()]
	_color_cycle += 1
	var style := _shell_cycle % 5
	_shell_cycle += 1

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.95, 0.82)
	mat.emission_enabled = true
	mat.emission = primary.lerp(Color(1.0, 0.92, 0.76), 0.45)
	mat.emission_energy_multiplier = 8.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var rocket_mi := MeshInstance3D.new()
	rocket_mi.mesh = _star_mesh
	rocket_mi.material_override = mat
	rocket_mi.scale = Vector3(1.1, 2.4, 1.1)
	rocket_mi.position = origin + Vector3(0.0, 1.8, 0.0)
	rocket_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rocket_mi)

	var r_light := OmniLight3D.new()
	r_light.light_color = primary.lerp(Color(1.0, 0.88, 0.65), 0.45)
	r_light.omni_range = 48.0
	r_light.omni_attenuation = 1.1
	r_light.light_energy = 6.5
	r_light.shadow_enabled = false
	rocket_mi.add_child(r_light)

	var drift := Vector3(randf_range(-2.6, 2.6), randf_range(44.0, 56.0), randf_range(-2.6, 2.6))
	_rockets.append({
		"node": rocket_mi,
		"vel": drift,
		"primary": primary,
		"secondary": secondary,
		"style": style,
		"age": 0.0,
		"fuse": randf_range(1.45, 1.85),
		"trail_timer": 0.0,
	})
	if _audio != null and not quiet:
		_audio.play_firework_launch()


func _detonate(pos: Vector3, primary: Color, secondary: Color, style: int) -> void:
	var is_flare := (style == 3)
	if _audio != null:
		_audio.play_firework_burst(is_flare)

	# Massive lingering sky illumination light that vividly paints cliffs, snow, trees, water & clouds!
	var light_node := OmniLight3D.new()
	light_node.position = pos
	light_node.light_color = primary.lerp(Color.WHITE, 0.16)
	light_node.omni_range = 210.0 if is_flare else 185.0
	light_node.omni_attenuation = 0.82
	light_node.light_energy = 22.0 if is_flare else 19.0
	light_node.shadow_enabled = false
	add_child(light_node)

	_lights.append({
		"node": light_node,
		"base_energy": 22.0 if is_flare else 19.0,
		"hold_energy": 10.5 if is_flare else 6.8,
		"fall_speed": 2.6 if is_flare else 2.2,
		"age": 0.0,
		"life": 10.0 if is_flare else 7.6,
		"primary": primary,
		"secondary": secondary,
	})

	var mat_p := _make_star_mat(primary, 9.5)
	var mat_s := _make_star_mat(secondary, 8.8)

	match style:
		0:
			# Starburst Peony: vivid dense sphere of slow-drifting glowing stars
			for i in range(36):
				var dir := _rand_unit_vec()
				var spd := randf_range(11.0, 21.0)
				_spawn_star(pos, dir * spd, mat_p if i % 3 != 0 else mat_s, randf_range(5.8, 8.4), randf_range(0.9, 1.55), 2.1, false)
		1:
			# Weeping Willow: silky slow drooping trails falling gently all the way toward the ground
			for i in range(30):
				var dir := _rand_unit_vec()
				dir.y = dir.y * 0.55 + 0.35
				dir = dir.normalized()
				var spd := randf_range(9.0, 16.5)
				_spawn_star(pos, dir * spd, mat_p if i % 4 != 0 else mat_s, randf_range(7.8, 10.2), randf_range(1.0, 1.6), 2.8, true)
		2:
			# Double Ring: crisp tilted concentric halo rings in primary + secondary gem colors
			var tilt := Basis.from_euler(Vector3(randf_range(-0.6, 0.6), randf_range(0.0, TAU), randf_range(-0.6, 0.6)))
			for i in range(20):
				var a := float(i) / 20.0 * TAU
				var d1 := tilt * Vector3(cos(a), 0.0, sin(a))
				_spawn_star(pos, d1 * 18.0, mat_p, 7.2, 1.35, 1.9, false)
			for i in range(14):
				var a := float(i) / 14.0 * TAU
				var d2 := tilt * Vector3(cos(a), sin(a), 0.0)
				_spawn_star(pos, d2 * 11.5, mat_s, 6.8, 1.15, 1.9, false)
		3:
			# Illumination Sky Flare: bright slow-falling flare hanging high & flooding the whole valley with color!
			var flare_mi := MeshInstance3D.new()
			flare_mi.mesh = _flare_mesh
			flare_mi.material_override = _make_star_mat(primary.lerp(Color.WHITE, 0.35), 14.0)
			flare_mi.position = pos
			flare_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(flare_mi)
			_stars.append({
				"node": flare_mi,
				"vel": Vector3(randf_range(-1.4, 1.4), 1.6, randf_range(-1.4, 1.4)),
				"age": 0.0,
				"life": 10.0,
				"base_scale": 1.35,
				"gravity": 0.85,
				"drag": 1.8,
				"has_trail": true,
				"trail_timer": 0.0,
				"trail_col": primary,
				"pulse_phase": randf_range(0.0, TAU),
				"crackle": false,
			})
			for i in range(20):
				var dir := _rand_unit_vec()
				_spawn_star(pos, dir * randf_range(7.0, 13.5), mat_s, randf_range(5.5, 8.2), randf_range(0.85, 1.25), 1.8, true)
		_:
			# Crackling Cascade: glittering stars that pop and shimmer on the way down!
			for i in range(30):
				var dir := _rand_unit_vec()
				var spd := randf_range(12.0, 22.0)
				_spawn_star(pos, dir * spd, mat_p if i % 2 == 0 else mat_s, randf_range(6.4, 8.8), randf_range(0.95, 1.45), 2.3, true)


func _make_star_mat(col: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col.lerp(Color.WHITE, 0.25)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = energy
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


func _spawn_star(pos: Vector3, vel: Vector3, mat: Material, life: float, scale_val: float, grav: float, has_trail: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _star_mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = Vector3.ONE * scale_val
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

	var emissive_col := Color.WHITE
	if mat is StandardMaterial3D:
		emissive_col = (mat as StandardMaterial3D).emission

	_stars.append({
		"node": mi,
		"vel": vel,
		"age": 0.0,
		"life": life,
		"base_scale": scale_val,
		"gravity": grav,
		"drag": 1.35,
		"has_trail": has_trail,
		"trail_timer": randf_range(0.0, 0.08),
		"trail_col": emissive_col,
		"pulse_phase": randf_range(0.0, TAU),
	})


func _spawn_trail_puff(pos: Vector3, col: Color, scale_val: float, life: float) -> void:
	if _trails.size() > 160:
		var oldest: Dictionary = _trails.pop_front()
		var old_n: Node = oldest["node"]
		if is_instance_valid(old_n):
			old_n.queue_free()

	var mat := StandardMaterial3D.new()
	mat.albedo_color = col.lerp(Color.WHITE, 0.35)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 4.6
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var mi := MeshInstance3D.new()
	mi.mesh = _trail_mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = Vector3.ONE * scale_val
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_trails.append({"node": mi, "age": 0.0, "life": life, "base_scale": scale_val})


func _rand_unit_vec() -> Vector3:
	var z := randf_range(-1.0, 1.0)
	var a := randf_range(0.0, TAU)
	var r := sqrt(maxf(1.0 - z * z, 0.0))
	return Vector3(cos(a) * r, z, sin(a) * r)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)

	# Controller R3 (right stick click) launches a firework cleanly!
	var joy_ids := Input.get_connected_joypads()
	if not joy_ids.is_empty():
		var fw_now := Input.is_joy_button_pressed(joy_ids[0], JOY_BUTTON_RIGHT_STICK)
		if fw_now and not _prev_joy_firework:
			emit_signal("launch_requested")
		_prev_joy_firework = fw_now
	else:
		_prev_joy_firework = false

	# 1. Rising rockets leaving sparkling fuse trails along their forward arc
	var ri := _rockets.size() - 1
	while ri >= 0:
		var r: Dictionary = _rockets[ri]
		var node: MeshInstance3D = r["node"]
		var age: float = float(r["age"]) + delta
		var vel: Vector3 = r["vel"]
		vel.y -= 9.5 * delta
		node.position += vel * delta
		if vel.length_squared() > 0.25:
			node.look_at(node.position + vel, Vector3.UP)
			node.rotate_object_local(Vector3.RIGHT, -PI * 0.5)
		var trail_t: float = float(r["trail_timer"]) - delta
		if trail_t <= 0.0:
			_spawn_trail_puff(node.position, (r["primary"] as Color).lerp(Color(1.0, 0.86, 0.56), 0.5), randf_range(0.7, 1.15), randf_range(0.45, 0.85))
			trail_t = 0.045
		r["trail_timer"] = trail_t
		r["age"] = age
		r["vel"] = vel

		if age >= float(r["fuse"]):
			var burst_pos := node.position
			var p_col: Color = r["primary"]
			var s_col: Color = r["secondary"]
			var st_id: int = r["style"]
			node.queue_free()
			_rockets.remove_at(ri)
			_detonate(burst_pos, p_col, s_col, st_id)
		ri -= 1

	# 2. Slow-falling glittering aerial stars & suspended illumination flares
	var si := _stars.size() - 1
	while si >= 0:
		var s: Dictionary = _stars[si]
		var node: MeshInstance3D = s["node"]
		var age: float = float(s["age"]) + delta
		var life: float = s["life"]
		if age >= life or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_stars.remove_at(si)
			si -= 1
			continue

		var vel: Vector3 = s["vel"]
		var drag: float = s["drag"]
		vel *= exp(-drag * delta)
		vel.y -= float(s["gravity"]) * delta
		var pos := node.position + vel * delta
		# Gentle floating sway as burning stars drift slowly down
		pos.x += sin(age * 1.4 + float(s["pulse_phase"])) * delta * 0.65
		if _terrain != null:
			var floor_y := _terrain.get_height_at(pos.x, pos.z) + 0.35
			if pos.y < floor_y:
				pos.y = floor_y
				vel = Vector3.ZERO
		node.position = pos

		var t := age / life
		var twinkle := 0.78 + 0.28 * sin(age * 13.0 + float(s["pulse_phase"]))
		var fade := 1.0 - smoothstep(0.58, 1.0, t)
		node.scale = Vector3.ONE * (float(s["base_scale"]) * fade * twinkle)

		if s["has_trail"] and t < 0.82:
			var tt: float = float(s["trail_timer"]) - delta
			if tt <= 0.0:
				_spawn_trail_puff(pos, s["trail_col"], randf_range(0.45, 0.78) * fade, randf_range(0.55, 1.05))
				tt = randf_range(0.11, 0.19)
			s["trail_timer"] = tt

		s["age"] = age
		s["vel"] = vel
		si -= 1

	# 3. Vivid wide-area falling OmniLight3D pools painting the whole world!
	var li := _lights.size() - 1
	while li >= 0:
		var l: Dictionary = _lights[li]
		var lnode: OmniLight3D = l["node"]
		var age: float = float(l["age"]) + delta
		var life: float = l["life"]
		if age >= life or not is_instance_valid(lnode):
			if is_instance_valid(lnode):
				lnode.queue_free()
			_lights.remove_at(li)
			li -= 1
			continue

		lnode.position.y -= float(l["fall_speed"]) * delta
		if _terrain != null:
			var min_ly := _terrain.get_height_at(lnode.position.x, lnode.position.z) + 4.0
			if lnode.position.y < min_ly:
				lnode.position.y = min_ly

		var t := age / life
		var flash_blend := exp(-age * 4.5)
		var base_e := lerpf(float(l["hold_energy"]), float(l["base_energy"]), flash_blend)
		var fade := 1.0 - smoothstep(0.55, 1.0, t)
		var shimmer := 0.88 + 0.12 * sin(age * 11.0)
		lnode.light_energy = base_e * fade * shimmer
		lnode.light_color = (l["primary"] as Color).lerp(l["secondary"] as Color, smoothstep(0.15, 0.85, t)).lerp(Color.WHITE, flash_blend * 0.32)

		l["age"] = age
		li -= 1

	# 4. Fade spark trail beads
	var ti := _trails.size() - 1
	while ti >= 0:
		var tr: Dictionary = _trails[ti]
		var tnode: MeshInstance3D = tr["node"]
		var age: float = float(tr["age"]) + delta
		var life: float = tr["life"]
		if age >= life or not is_instance_valid(tnode):
			if is_instance_valid(tnode):
				tnode.queue_free()
			_trails.remove_at(ti)
			ti -= 1
			continue
		var fade := 1.0 - (age / life)
		tnode.scale = Vector3.ONE * (float(tr["base_scale"]) * fade)
		tr["age"] = age
		ti -= 1
