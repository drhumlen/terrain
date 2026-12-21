class_name DestructionSystem
extends Node3D

signal shard_collected(kind: String, value: int, color: Color)

var _terrain: TerrainGenerator
var _player: PlayerController
var _gemstones: GemstoneSystem
var _snowmen: SnowmanSystem
var _torches: TorchSystem
var _flora: FloraSystem
var _props: EnvironmentProps
var _audio: AudioSystem

var _shard_mesh: BoxMesh
var _chunk_mesh: SphereMesh
var _gem_pickup_mesh: ArrayMesh
var _debris: Array[Dictionary] = []
var _pickups: Array[Dictionary] = []
var _pending_swing_delay: float = -1.0
var _max_debris: int = 240
var _pickup_combo_step: int = 0
var _pickup_combo_timer: float = 0.0


func _ready() -> void:
	_shard_mesh = BoxMesh.new()
	_shard_mesh.size = Vector3(0.20, 0.42, 0.16)
	_chunk_mesh = SphereMesh.new()
	_chunk_mesh.radius = 0.22
	_chunk_mesh.height = 0.36
	_chunk_mesh.radial_segments = 6
	_chunk_mesh.rings = 4
	_gem_pickup_mesh = _create_gem_diamond_mesh()


func _create_gem_diamond_mesh() -> ArrayMesh:
	# Crisp faceted octahedron crystal shard for magnetized pickups
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.0, 0.26, 0.0)
	var bot := Vector3(0.0, -0.26, 0.0)
	var ring := [
		Vector3(0.14, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.14),
		Vector3(-0.14, 0.0, 0.0),
		Vector3(0.0, 0.0, -0.14),
	]
	for i in range(4):
		var p0: Vector3 = ring[i]
		var p1: Vector3 = ring[(i + 1) % 4]
		st.add_vertex(p0); st.add_vertex(top); st.add_vertex(p1)
		st.add_vertex(p1); st.add_vertex(bot); st.add_vertex(p0)
	st.generate_normals()
	return st.commit()


func setup(
	terrain: TerrainGenerator,
	player: PlayerController,
	gemstones: GemstoneSystem,
	snowmen: SnowmanSystem,
	torches: TorchSystem,
	flora: FloraSystem,
	props: EnvironmentProps,
	audio_sys: AudioSystem
) -> void:
	_terrain = terrain
	_player = player
	_gemstones = gemstones
	_snowmen = snowmen
	_torches = torches
	_flora = flora
	_props = props
	_audio = audio_sys
	if _player != null and not _player.sword_swung.is_connected(_on_sword_swung):
		_player.sword_swung.connect(_on_sword_swung)


func clear_debris() -> void:
	for d: Dictionary in _debris:
		var n: Node = d["node"]
		if is_instance_valid(n):
			n.queue_free()
	_debris.clear()
	for p: Dictionary in _pickups:
		var pn: Node = p["node"]
		if is_instance_valid(pn):
			pn.queue_free()
	_pickups.clear()
	_pending_swing_delay = -1.0


func _on_sword_swung() -> void:
	# Strike check lands right as the blade arcs forward through the target!
	_pending_swing_delay = 0.065


func _perform_sword_hit() -> void:
	if _player == null or _terrain == null:
		return

	var fwd := Vector3(-sin(_player.rotation.y), 0.0, -cos(_player.rotation.y))
	var strike_center := _player.global_position + Vector3(0.0, 1.05, 0.0) + fwd * 1.95
	var strike_radius := 2.75

	var played_sound: Dictionary = {}

	# 1. Glittering gemstones & metallic ore veins -> shatter + magnetized glowing shard pickups!
	if _gemstones != null:
		for g: Dictionary in _gemstones.hit_in_sphere(strike_center, strike_radius):
			var col: Color = g["color"]
			var kind: String = g.get("kind", "ruby")
			var is_metal: bool = g["is_metal"]
			var is_glow: bool = g["is_glow"]
			var s: float = g["scale"]
			# Decorative outer chips
			_spawn_burst(
				g["pos"],
				6,
				col,
				0.48 * s,
				0.95 * s,
				true,
				0.98 if is_metal else 0.72,
				0.06,
				is_glow or is_metal,
				2.4 if is_glow else 0.7,
				fwd * 2.1
			)
			# Collectible glowing diamond shards that scatter briefly, then magnetize right into you!
			var shard_count := 6
			var unit_val := 2
			match kind:
				"ruby":
					shard_count = 6; unit_val = 3
				"emerald":
					shard_count = 6; unit_val = 2
				"amethyst":
					shard_count = 5; unit_val = 2
				"gold":
					shard_count = 6; unit_val = 4
				"silver":
					shard_count = 5; unit_val = 2
				"copper":
					shard_count = 5; unit_val = 1
			if is_glow:
				unit_val += 1
			_spawn_magnet_shards(g["pos"], shard_count, kind, unit_val, col, is_metal, is_glow, fwd * 1.4)

			var sk := "metal" if is_metal else "crystal"
			if not played_sound.has(sk):
				played_sound[sk] = true
				_play_sfx(sk, 1.1)

	# 2. Snowmen (explosive snowball + carrot + coal + scarf burst!)
	if _snowmen != null:
		for sm: Dictionary in _snowmen.hit_in_sphere(strike_center, strike_radius):
			var pos: Vector3 = sm["pos"]
			var s: float = sm["scale"]
			var wear_col: Color = sm["wear_color"]
			_spawn_burst(pos, 14, Color(0.95, 0.97, 1.0), 0.85 * s, 1.45 * s, false, 0.05, 0.58, false, 0.0, fwd * 2.8)
			_spawn_burst(pos + Vector3(0.0, 0.35 * s, 0.0), 4, Color(0.10, 0.10, 0.12), 0.30 * s, 0.55 * s, false, 0.08, 0.65, false, 0.0, fwd * 2.6)
			_spawn_burst(pos + Vector3(0.0, 0.55 * s, 0.0), 2, Color(0.98, 0.44, 0.10), 0.38 * s, 0.68 * s, true, 0.0, 0.62, false, 0.0, fwd * 3.1)
			_spawn_burst(pos + Vector3(0.0, 0.30 * s, 0.0), 3, wear_col, 0.42 * s, 0.78 * s, true, 0.0, 0.85, false, 0.0, fwd * 2.2)
			if not played_sound.has("snow"):
				played_sound["snow"] = true
				_play_sfx("snow", 1.15)

	# 3. Ground torches (wood splinters + fiery glowing ember sparks!)
	if _torches != null:
		for t: Dictionary in _torches.hit_in_sphere(strike_center, strike_radius):
			var pos: Vector3 = t["pos"]
			_spawn_burst(pos, 7, Color(0.36, 0.24, 0.14), 0.48, 0.95, true, 0.0, 0.88, false, 0.0, fwd * 2.4)
			_spawn_burst(pos + Vector3(0.0, 0.65, 0.0), 10, Color(1.0, 0.62, 0.14), 0.24, 0.50, false, 0.0, 0.4, true, 4.2, fwd * 1.4 + Vector3.UP * 2.2)
			if not played_sound.has("wood"):
				played_sound["wood"] = true
				_play_sfx("wood", 1.05)

	# 4. Two-hit boulders (crack & chip on hit 1, shatter into rubble + chance of rare mineral crystals on hit 2!)
	if _props != null:
		for b: Dictionary in _props.hit_boulders_in_sphere(strike_center, strike_radius):
			var s: float = b["scale"]
			var shattered: bool = b["shattered"]
			_spawn_burst(
				b["pos"],
				16 if shattered else 6,
				Color(0.50, 0.49, 0.46),
				0.75 * s if shattered else 0.35 * s,
				1.65 * s if shattered else 0.75 * s,
				true,
				0.08,
				0.86,
				false,
				0.0,
				fwd * 2.0
			)
			if shattered and randf() < 0.45:
				_drop_bonus_mineral(b["pos"], randi_range(2, 3), fwd * 1.8)
				if not played_sound.has("crystal"):
					played_sound["crystal"] = true
					_play_sfx("crystal", 0.78)
			if not played_sound.has("stone"):
				played_sound["stone"] = true
				_play_sfx("stone", 1.2 if shattered else 0.72)

	# 5. Wildflowers, bushes, moss cushions & small rocks / pebbles (with rare hidden mineral drops!)
	if _flora != null:
		for f: Dictionary in _flora.hit_in_sphere(strike_center, strike_radius):
			var kind: String = f["kind"]
			var col: Color = f["color"]
			var s: float = f["scale"]
			if kind == "pebble":
				_spawn_burst(f["pos"], 6, col, 0.35 * s, 0.75 * s, true, 0.06, 0.85, false, 0.0, fwd * 1.9)
				if randf() < 0.16:
					_drop_bonus_mineral(f["pos"], randi_range(1, 2), fwd * 1.5)
					if not played_sound.has("crystal"):
						played_sound["crystal"] = true
						_play_sfx("crystal", 0.68)
				if not played_sound.has("stone"):
					played_sound["stone"] = true
					_play_sfx("stone", 0.65)
			else:
				var count := 9 if kind == "bush" else (6 if kind == "flower" else 5)
				_spawn_burst(f["pos"], count, col, 0.28 * s, 0.62 * s, true, 0.0, 0.72, false, 0.0, fwd * 2.0)
				if kind == "bush" and randf() < 0.20:
					_drop_bonus_mineral(f["pos"], randi_range(1, 2), fwd * 1.4)
					if not played_sound.has("crystal"):
						played_sound["crystal"] = true
						_play_sfx("crystal", 0.66)
				if not played_sound.has("foliage"):
					played_sound["foliage"] = true
					_play_sfx("foliage", 0.95)


func _drop_bonus_mineral(origin: Vector3, count: int, bias_vel: Vector3) -> void:
	# Rare surprise mineral crystal drops hidden inside boulders, rocks & wild bushes!
	var table: Array[Dictionary] = [
		{"kind": "ruby", "val": 3, "col": Color(0.92, 0.11, 0.27), "metal": false},
		{"kind": "emerald", "val": 2, "col": Color(0.09, 0.80, 0.41), "metal": false},
		{"kind": "amethyst", "val": 2, "col": Color(0.62, 0.26, 0.94), "metal": false},
		{"kind": "gold", "val": 4, "col": Color(1.0, 0.79, 0.18), "metal": true},
		{"kind": "silver", "val": 2, "col": Color(0.86, 0.91, 0.96), "metal": true},
		{"kind": "copper", "val": 1, "col": Color(0.88, 0.46, 0.22), "metal": true},
	]
	var pick: Dictionary = table[randi() % table.size()]
	var is_glow := (not bool(pick["metal"])) and randf() < 0.55
	var val := int(pick["val"]) + (1 if is_glow else 0)
	_spawn_magnet_shards(origin, count, pick["kind"], val, pick["col"], pick["metal"], is_glow, bias_vel)


func _play_sfx(kind: String, intensity: float) -> void:
	if _audio != null:
		_audio.play_object_break(kind, intensity)


func _spawn_burst(
	origin: Vector3,
	count: int,
	color: Color,
	min_s: float,
	max_s: float,
	use_shard: bool,
	metallic: float,
	roughness: float,
	emissive: bool,
	emission_energy: float,
	bias_vel: Vector3
) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	if emissive:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission_energy

	for _i in range(count):
		if _debris.size() >= _max_debris:
			var oldest: Dictionary = _debris.pop_front()
			var old_n: Node = oldest["node"]
			if is_instance_valid(old_n):
				old_n.queue_free()

		var mi := MeshInstance3D.new()
		mi.mesh = _shard_mesh if use_shard else _chunk_mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var s := randf_range(min_s, max_s)
		mi.scale = Vector3(s, s * randf_range(0.65, 1.35), s)
		mi.position = origin + Vector3(randf_range(-0.35, 0.35), randf_range(-0.15, 0.40), randf_range(-0.35, 0.35))
		mi.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU))
		add_child(mi)

		var ang := randf_range(0.0, TAU)
		var spd := randf_range(2.2, 6.8)
		var vel := Vector3(cos(ang) * spd, randf_range(3.6, 8.8), sin(ang) * spd) + bias_vel
		var spin := Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
		_debris.append({
			"node": mi,
			"vel": vel,
			"spin": spin,
			"base_scale": mi.scale,
			"age": 0.0,
			"life": randf_range(1.15, 2.25),
		})


func _spawn_magnet_shards(
	origin: Vector3,
	count: int,
	kind: String,
	unit_value: int,
	color: Color,
	is_metal: bool,
	is_glow: bool,
	bias_vel: Vector3
) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 1.0 if is_metal else 0.72
	mat.roughness = 0.05
	mat.emission_enabled = true
	mat.emission = color.lerp(Color.WHITE, 0.22)
	var base_energy := 8.5 if is_glow else (5.0 if is_metal else 6.4)
	mat.emission_energy_multiplier = base_energy

	for idx in range(count):
		var mi := MeshInstance3D.new()
		mi.mesh = _gem_pickup_mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sc := randf_range(0.86, 1.32)
		mi.scale = Vector3.ONE * sc
		mi.position = origin + Vector3(randf_range(-0.28, 0.28), randf_range(0.08, 0.48), randf_range(-0.28, 0.28))
		mi.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU))
		add_child(mi)

		# Cast a vivid jewel-colored light pool onto surrounding rock/snow around resting shards
		var glow_light: OmniLight3D = null
		if idx % 2 == 0:
			glow_light = OmniLight3D.new()
			glow_light.light_color = color.lerp(Color.WHITE, 0.16)
			glow_light.omni_range = 4.5
			glow_light.omni_attenuation = 1.6
			glow_light.light_energy = 2.0 if is_glow else 1.35
			glow_light.shadow_enabled = false
			mi.add_child(glow_light)

		var ang := randf_range(0.0, TAU)
		var spd := randf_range(3.2, 6.8)
		var vel := Vector3(cos(ang) * spd, randf_range(4.4, 8.4), sin(ang) * spd) + bias_vel
		var spin := Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
		_pickups.append({
			"node": mi,
			"light": glow_light,
			"base_light": 2.0 if is_glow else 1.35,
			"kind": kind,
			"value": unit_value,
			"color": color,
			"is_metal": is_metal,
			"vel": vel,
			"spin": spin,
			"base_scale": sc,
			"age": 0.0,
			"life": 10.0,
			"settled": false,
			"magnetized": false,
			"pulse_phase": randf_range(0.0, TAU),
		})


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)

	if _pickup_combo_timer > 0.0:
		_pickup_combo_timer = maxf(_pickup_combo_timer - delta, 0.0)
		if _pickup_combo_timer <= 0.0:
			_pickup_combo_step = 0

	if _pending_swing_delay >= 0.0:
		_pending_swing_delay -= delta
		if _pending_swing_delay <= 0.0:
			_pending_swing_delay = -1.0
			_perform_sword_hit()

	# Update glowing shard pickups: bounce & settle glowing intensely, magnetize when close, or despawn at 10s!
	if not _pickups.is_empty():
		var target_pos := (_player.global_position + Vector3(0.0, 1.05, 0.0)) if _player != null else Vector3.ZERO
		var magnet_radius := 3.8
		var pi := _pickups.size() - 1
		while pi >= 0:
			var p: Dictionary = _pickups[pi]
			var node: MeshInstance3D = p["node"]
			if not is_instance_valid(node):
				_pickups.remove_at(pi)
				pi -= 1
				continue
			var age: float = float(p["age"]) + delta
			var life: float = p["life"]
			var vel: Vector3 = p["vel"]
			var base_scale: float = p["base_scale"]
			var glow_light: OmniLight3D = p["light"]
			var pulse_phase: float = p["pulse_phase"]
			var magnetized: bool = p["magnetized"]
			var settled: bool = p["settled"]

			var to_player := target_pos - node.position
			var dist := to_player.length()

			# Despawn gracefully after 10 seconds if never picked up
			if not magnetized and age >= life:
				node.queue_free()
				_pickups.remove_at(pi)
				pi -= 1
				continue

			# Once briefly scattered (0.85s), walking within magnet_radius pulls the shard straight into you!
			if not magnetized and age >= 0.85 and dist <= magnet_radius:
				magnetized = true
				p["magnetized"] = true

			if magnetized:
				# Curve smoothly & rapidly into the traveler's chest
				var pull_speed := 24.0
				if dist > 0.001:
					var desired_vel := (to_player / dist) * pull_speed
					vel = vel.lerp(desired_vel, clampf(delta * 12.0, 0.0, 1.0))
				node.position += vel * delta
				node.rotation += (p["spin"] as Vector3) * delta * 1.4
				var shrink := clampf(dist / 2.0, 0.32, 1.0)
				node.scale = Vector3.ONE * (base_scale * shrink)

				if dist <= 0.78:
					var p_kind: String = p["kind"]
					var p_val: int = p["value"]
					var p_col: Color = p["color"]
					var p_metal: bool = p["is_metal"]
					if _audio != null:
						_audio.play_shard_pickup(_pickup_combo_step, p_metal)
					_pickup_combo_step = mini(_pickup_combo_step + 1, 7)
					_pickup_combo_timer = 0.85
					emit_signal("shard_collected", p_kind, p_val, p_col)
					node.queue_free()
					_pickups.remove_at(pi)
					pi -= 1
					continue
			else:
				if not settled:
					# Bounce naturally off rock & slopes until coming to rest
					vel.y -= 17.0 * delta
					var pos := node.position + vel * delta
					if _terrain != null:
						var gy := _terrain.get_height_at(pos.x, pos.z) + 0.16 * base_scale
						if pos.y <= gy:
							pos.y = gy
							if absf(vel.y) < 1.35:
								vel = Vector3.ZERO
								settled = true
								p["settled"] = true
							else:
								vel.y = absf(vel.y) * 0.48
								vel.x *= 0.72
								vel.z *= 0.72
					node.position = pos
					node.rotation += (p["spin"] as Vector3) * delta
				else:
					# Rest softly on the ground with a subtle intense breathing pulse
					var breath := 1.0 + 0.08 * sin(age * 4.5 + pulse_phase)
					node.scale = Vector3.ONE * (base_scale * breath)

				# Despawn warning pulse + shrink in the final 2 seconds (8s..10s)
				var rem := life - age
				var light_scale := 0.82 + 0.28 * sin(age * 5.2 + pulse_phase)
				if rem < 2.0:
					var fade_t := clampf(rem / 2.0, 0.0, 1.0)
					var blink := 0.45 + 0.55 * sin(age * 22.0)
					node.scale = Vector3.ONE * (base_scale * fade_t * (0.75 + 0.25 * blink))
					light_scale *= fade_t * blink
				if glow_light != null and is_instance_valid(glow_light):
					glow_light.light_energy = float(p["base_light"]) * light_scale

			p["age"] = age
			p["vel"] = vel
			pi -= 1

	if _debris.is_empty():
		return

	var i := _debris.size() - 1
	while i >= 0:
		var d: Dictionary = _debris[i]
		var age: float = float(d["age"]) + delta
		var life: float = d["life"]
		var node: MeshInstance3D = d["node"]
		if age >= life or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_debris.remove_at(i)
			i -= 1
			continue

		var vel: Vector3 = d["vel"]
		vel.y -= 17.5 * delta
		var pos := node.position + vel * delta

		# Bounce playfully off the ground & slopes
		if _terrain != null:
			var gy := _terrain.get_height_at(pos.x, pos.z) + 0.08
			if pos.y < gy:
				pos.y = gy
				vel.y = absf(vel.y) * 0.34
				vel.x *= 0.68
				vel.z *= 0.68

		node.position = pos
		var spin: Vector3 = d["spin"]
		node.rotation += spin * delta
		# Shrink smoothly away during the final 35% of life
		var t := age / life
		var fade := 1.0 - smoothstep(0.65, 1.0, t)
		node.scale = (d["base_scale"] as Vector3) * maxf(fade, 0.001)

		d["age"] = age
		d["vel"] = vel
		i -= 1
