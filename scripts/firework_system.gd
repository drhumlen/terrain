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

	var style := randi() % 7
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
		_audio.play_firework_launch(start_pos.distance_to(_player.global_position))


func launch_at(origin: Vector3, collected_colors: Array[Color], quiet: bool = false) -> void:
	# Launches a unique, bright straight-up beacon firework from any world position (e.g. waiting animals!)
	var default_palette: Array[Color] = [
		Color(1.0, 0.22, 0.34),
		Color(1.0, 0.84, 0.28),
		Color(0.20, 0.94, 0.54),
		Color(0.32, 0.78, 1.0),
		Color(0.76, 0.38, 1.0),
		Color(1.0, 0.54, 0.20),
	]
	var palette := collected_colors if not collected_colors.is_empty() else default_palette
	var primary: Color = palette[randi() % palette.size()]
	var secondary: Color = palette[randi() % palette.size()]
	if secondary.is_equal_approx(primary):
		secondary = Color(1.0, 0.92, 0.68).lerp(default_palette[randi() % default_palette.size()], 0.65)
	var style := randi() % 7
	_shell_cycle += 1

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.95, 0.82)
	mat.emission_enabled = true
	mat.emission = primary.lerp(Color(1.0, 0.92, 0.76), 0.45)
	mat.emission_energy_multiplier = 8.5
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var rocket_mi := MeshInstance3D.new()
	rocket_mi.mesh = _star_mesh
	rocket_mi.material_override = mat
	rocket_mi.scale = Vector3(1.15, 2.5, 1.15)
	rocket_mi.position = origin + Vector3(0.0, 1.8, 0.0)
	rocket_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rocket_mi)

	var r_light := OmniLight3D.new()
	r_light.light_color = primary.lerp(Color(1.0, 0.88, 0.65), 0.45)
	r_light.omni_range = 52.0
	r_light.omni_attenuation = 1.1
	r_light.light_energy = 7.0
	r_light.shadow_enabled = false
	rocket_mi.add_child(r_light)

	var drift := Vector3(randf_range(-3.5, 3.5), randf_range(44.0, 58.0), randf_range(-3.5, 3.5))
	_rockets.append({
		"node": rocket_mi,
		"vel": drift,
		"primary": primary,
		"secondary": secondary,
		"style": style,
		"age": 0.0,
		"fuse": randf_range(1.40, 1.90),
		"trail_timer": 0.0,
	})
	if _audio != null and not quiet:
		var dist := origin.distance_to(_player.global_position) if _player != null else 0.0
		_audio.play_firework_launch(dist)


func _detonate(pos: Vector3, primary: Color, secondary: Color, style: int) -> void:
	var is_flare := (style == 3)
	var dist_to_player := pos.distance_to(_player.global_position) if _player != null else 0.0
	if _audio != null:
		_audio.play_firework_burst(is_flare, dist_to_player)

	# Give every single shell its own unique accent hue, burst scale & phase timing!
	var accent := Color.from_hsv(fposmod(primary.h + randf_range(0.18, 0.45), 1.0), 0.82, 1.0)
	var burst_mult := randf_range(0.86, 1.28)

	# Massive lingering sky illumination light with realistic hot-white flash -> vivid color phases!
	var light_node := OmniLight3D.new()
	light_node.position = pos
	light_node.light_color = primary.lerp(Color.WHITE, 0.35)
	light_node.omni_range = 240.0 if is_flare else 210.0
	light_node.omni_attenuation = 0.78
	light_node.light_energy = 28.0 if is_flare else 25.0
	light_node.shadow_enabled = false
	add_child(light_node)

	_lights.append({
		"node": light_node,
		"base_energy": 28.0 if is_flare else 25.0,
		"hold_energy": 12.0 if is_flare else 8.2,
		"fall_speed": 2.4 if is_flare else 2.0,
		"age": 0.0,
		"life": 10.5 if is_flare else 8.4,
		"primary": primary,
		"secondary": secondary,
		"accent": accent,
	})

	match style:
		0:
			# Grand Chrysanthemum: dense blazing sphere with long shimmering trails & color-change phase!
			var count := randi_range(68, 86)
			for i in range(count):
				var dir := _rand_unit_vec()
				var spd := randf_range(13.0, 26.0) * burst_mult
				var c0 := primary if (i % 4 != 0) else secondary
				var c1 := secondary if (i % 4 != 0) else accent
				_spawn_star(pos, dir * spd, c0, c1, randf_range(6.2, 9.0), randf_range(0.95, 1.65), 2.0, true, false, randf() < 0.35)
		1:
			# Golden Weeping Willow: silky slow drooping gold & accent trails falling all the way down!
			var gold := Color(1.0, 0.84, 0.36).lerp(primary, 0.25)
			var count := randi_range(58, 72)
			for i in range(count):
				var dir := _rand_unit_vec()
				dir.y = dir.y * 0.52 + 0.42
				dir = dir.normalized()
				var spd := randf_range(10.0, 20.5) * burst_mult
				_spawn_star(pos, dir * spd, gold if i % 4 != 0 else primary, secondary, randf_range(8.2, 11.2), randf_range(1.05, 1.65), 2.75, true, false, randf() < 0.28)
		2:
			# Triple-Ring Saturn: 3 crisp tilted concentric rings + bright glowing core burst!
			var tilt := Basis.from_euler(Vector3(randf_range(-0.75, 0.75), randf_range(0.0, TAU), randf_range(-0.75, 0.75)))
			for i in range(30):
				var a := float(i) / 30.0 * TAU
				_spawn_star(pos, (tilt * Vector3(cos(a), 0.0, sin(a))) * (22.0 * burst_mult), primary, secondary, 7.8, 1.35, 1.85, true, false, false)
			for i in range(22):
				var a := float(i) / 22.0 * TAU
				_spawn_star(pos, (tilt * Vector3(cos(a), sin(a), 0.0)) * (14.5 * burst_mult), secondary, accent, 7.2, 1.2, 1.85, true, false, false)
			for i in range(16):
				var d3 := _rand_unit_vec()
				_spawn_star(pos, d3 * randf_range(4.0, 9.5) * burst_mult, Color(1.0, 0.96, 0.80), accent, 6.2, 1.0, 1.9, false, false, true)
		3:
			# Illumination Sky Flare + Shimmering Ember Halo
			var flare_mi := MeshInstance3D.new()
			flare_mi.mesh = _flare_mesh
			flare_mi.material_override = _make_star_mat(primary.lerp(Color.WHITE, 0.35), 16.0)
			flare_mi.position = pos
			flare_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(flare_mi)
			_stars.append({
				"node": flare_mi,
				"mat": flare_mi.material_override,
				"vel": Vector3(randf_range(-1.4, 1.4), 1.8, randf_range(-1.4, 1.4)),
				"age": 0.0,
				"life": 10.5,
				"base_scale": 1.45,
				"gravity": 0.82,
				"drag": 1.75,
				"has_trail": true,
				"trail_timer": 0.0,
				"col_a": primary,
				"col_b": secondary,
				"pulse_phase": randf_range(0.0, TAU),
				"splits": false,
				"strobe": false,
			})
			for i in range(44):
				_spawn_star(pos, _rand_unit_vec() * randf_range(8.0, 17.0) * burst_mult, secondary if i % 2 == 0 else accent, primary, randf_range(5.8, 8.6), randf_range(0.85, 1.3), 1.8, true, false, i % 3 == 0)
		4:
			# Crossette Multi-Break: 26 thick comets that SPLIT mid-air into 3 shimmering mini-bursts each!
			for i in range(26):
				var dir := _rand_unit_vec()
				var spd := randf_range(12.0, 21.0) * burst_mult
				_spawn_star(pos, dir * spd, primary if i % 2 == 0 else secondary, accent, randf_range(2.6, 3.6), randf_range(1.35, 1.85), 2.1, true, true, false)
		5:
			# Royal Star / Heart Silhouette Burst facing the sky!
			var tilt := Basis.from_euler(Vector3(randf_range(-0.35, 0.35), randf_range(0.0, TAU), randf_range(-0.25, 0.25)))
			var is_heart := randf() < 0.55
			var pts := 44
			for i in range(pts):
				var u := float(i) / float(pts) * TAU
				var v := Vector3.ZERO
				if is_heart:
					var hx := 16.0 * pow(sin(u), 3.0)
					var hy := 13.0 * cos(u) - 5.0 * cos(2.0 * u) - 2.0 * cos(3.0 * u) - cos(4.0 * u)
					v = Vector3(hx, hy, 0.0) * 1.18
				else:
					var r := 20.0 if (i % 4 == 0 or i % 4 == 2) else 9.0
					if i % 2 == 1:
						r = 14.5
					v = Vector3(cos(u) * r, sin(u) * r, 0.0)
				_spawn_star(pos, (tilt * v) * burst_mult, primary, secondary, 7.6, 1.32, 1.55, true, false, i % 2 == 0)
			for i in range(18):
				_spawn_star(pos, _rand_unit_vec() * randf_range(4.0, 10.0), Color(1.0, 0.94, 0.72), accent, 5.8, 0.95, 1.9, false, false, true)
		_:
			# Strobe Crackling Palm: vivid rising fronds flashing brilliantly through 3 color phases!
			var count := randi_range(58, 74)
			for i in range(count):
				var dir := _rand_unit_vec()
				var spd := randf_range(12.0, 25.0) * burst_mult
				_spawn_star(pos, dir * spd, primary if i % 3 != 0 else accent, secondary, randf_range(6.6, 9.2), randf_range(0.95, 1.55), 2.3, true, false, true)


func _make_star_mat(col: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col.lerp(Color.WHITE, 0.25)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = energy
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


func _spawn_star(pos: Vector3, vel: Vector3, col_a: Color, col_b: Color, life: float, scale_val: float, grav: float, has_trail: bool, splits: bool = false, strobe: bool = false) -> void:
	var mat := _make_star_mat(col_a.lerp(Color.WHITE, 0.75), 16.0) # Phase 1: hot-white ignition!
	var mi := MeshInstance3D.new()
	mi.mesh = _star_mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = Vector3.ONE * (scale_val * 1.35)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

	_stars.append({
		"node": mi,
		"mat": mat,
		"vel": vel,
		"age": 0.0,
		"life": life,
		"base_scale": scale_val,
		"gravity": grav,
		"drag": 1.35,
		"has_trail": has_trail,
		"trail_timer": randf_range(0.0, 0.08),
		"col_a": col_a,
		"col_b": col_b,
		"pulse_phase": randf_range(0.0, TAU),
		"splits": splits,
		"strobe": strobe,
	})


func _spawn_trail_puff(pos: Vector3, col: Color, scale_val: float, life: float) -> void:
	if _trails.size() > 360:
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
			# Crossette multi-break stars split cleanly into 3 sparkling mini-bursts!
			if bool(s.get("splits", false)) and is_instance_valid(node):
				var sp_pos := node.position
				var sp_col: Color = s["col_b"]
				for k in range(3):
					_spawn_star(sp_pos, _rand_unit_vec() * randf_range(7.0, 12.5), sp_col, Color(1.0, 0.94, 0.72), randf_range(2.6, 3.8), 0.78, 2.2, true, false, true)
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
		pos.x += sin(age * 1.4 + float(s["pulse_phase"])) * delta * 0.65
		if _terrain != null:
			var floor_y := _terrain.get_height_at(pos.x, pos.z) + 0.35
			if pos.y < floor_y:
				pos.y = floor_y
				vel = Vector3.ZERO
		node.position = pos

		# Multi-phase pyrotechnic color & glow evolution:
		# Phase 1 (0..0.10): hot-white ignition flash
		# Phase 2 (0.10..0.55): vivid primary hue burn
		# Phase 3 (0.55..1.0): smooth shift into secondary hue + strobe/ember fade!
		var t := age / life
		var col_a: Color = s["col_a"]
		var col_b: Color = s["col_b"]
		var hot_t := 1.0 - smoothstep(0.0, 0.14, t)
		var shift_t := smoothstep(0.32, 0.78, t)
		var cur_col := col_a.lerp(col_b, shift_t).lerp(Color.WHITE, hot_t * 0.78)
		var fade := 1.0 - smoothstep(0.58, 1.0, t)
		var twinkle := 0.78 + 0.28 * sin(age * 13.0 + float(s["pulse_phase"]))
		if bool(s.get("strobe", false)) and t > 0.25:
			twinkle = 0.28 + 1.05 * (0.5 + 0.5 * sin(age * 26.0 + float(s["pulse_phase"])))
		var mat_s: StandardMaterial3D = s.get("mat")
		if mat_s != null:
			mat_s.albedo_color = cur_col.lerp(Color.WHITE, 0.22)
			mat_s.emission = cur_col
			mat_s.emission_energy_multiplier = lerpf(8.5, 16.5, hot_t) * fade * clampf(twinkle, 0.2, 1.35)
		node.scale = Vector3.ONE * (float(s["base_scale"]) * fade * clampf(twinkle, 0.35, 1.25) * (1.0 + hot_t * 0.35))

		if s["has_trail"] and t < 0.84:
			var tt: float = float(s["trail_timer"]) - delta
			if tt <= 0.0:
				_spawn_trail_puff(pos, cur_col, randf_range(0.45, 0.80) * fade, randf_range(0.55, 1.05))
				tt = randf_range(0.09, 0.17)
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
		var l_col: Color = (l["primary"] as Color).lerp(l["secondary"] as Color, smoothstep(0.10, 0.55, t))
		if l.has("accent"):
			l_col = l_col.lerp(l["accent"] as Color, smoothstep(0.55, 0.92, t))
		lnode.light_color = l_col.lerp(Color.WHITE, flash_blend * 0.42)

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
