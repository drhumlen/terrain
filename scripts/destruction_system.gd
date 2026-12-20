class_name DestructionSystem
extends Node3D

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
var _debris: Array[Dictionary] = []
var _pending_swing_delay: float = -1.0
var _max_debris: int = 240


func _ready() -> void:
	_shard_mesh = BoxMesh.new()
	_shard_mesh.size = Vector3(0.20, 0.42, 0.16)
	_chunk_mesh = SphereMesh.new()
	_chunk_mesh.radius = 0.22
	_chunk_mesh.height = 0.36
	_chunk_mesh.radial_segments = 6
	_chunk_mesh.rings = 4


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

	# 1. Glittering gemstones & metallic ore veins
	if _gemstones != null:
		for g: Dictionary in _gemstones.hit_in_sphere(strike_center, strike_radius):
			var col: Color = g["color"]
			var is_metal: bool = g["is_metal"]
			var is_glow: bool = g["is_glow"]
			var s: float = g["scale"]
			_spawn_burst(
				g["pos"],
				14 if not is_metal else 12,
				col,
				0.75 * s,
				1.35 * s,
				true,
				0.98 if is_metal else 0.72,
				0.06,
				is_glow or is_metal,
				2.8 if is_glow else (0.9 if is_metal else 0.5),
				fwd * 2.2
			)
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

	# 4. Two-hit boulders (crack & chip on hit 1, shatter into rubble on hit 2!)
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
			if not played_sound.has("stone"):
				played_sound["stone"] = true
				_play_sfx("stone", 1.2 if shattered else 0.72)

	# 5. Wildflowers, bushes, moss cushions & small rocks / pebbles
	if _flora != null:
		for f: Dictionary in _flora.hit_in_sphere(strike_center, strike_radius):
			var kind: String = f["kind"]
			var col: Color = f["color"]
			var s: float = f["scale"]
			if kind == "pebble":
				_spawn_burst(f["pos"], 6, col, 0.35 * s, 0.75 * s, true, 0.06, 0.85, false, 0.0, fwd * 1.9)
				if not played_sound.has("stone"):
					played_sound["stone"] = true
					_play_sfx("stone", 0.65)
			else:
				var count := 9 if kind == "bush" else (6 if kind == "flower" else 5)
				_spawn_burst(f["pos"], count, col, 0.28 * s, 0.62 * s, true, 0.0, 0.72, false, 0.0, fwd * 2.0)
				if not played_sound.has("foliage"):
					played_sound["foliage"] = true
					_play_sfx("foliage", 0.95)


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


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)

	if _pending_swing_delay >= 0.0:
		_pending_swing_delay -= delta
		if _pending_swing_delay <= 0.0:
			_pending_swing_delay = -1.0
			_perform_sword_hit()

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
