class_name FireflySystem
extends Node3D

@export var firefly_count: int = 950
@export_range(0.0, 2.0) var intensity_multiplier: float = 1.0

var _multimesh_node: MultiMeshInstance3D
var _material: ShaderMaterial
var _quad_mesh: QuadMesh
var _accent_lights: Array[OmniLight3D] = []
var _accent_light_bases: Array[Vector3] = []
var _accent_light_phases: Array[float] = []
var _current_activity: float = 0.5
var _time_acc: float = 0.0


func _ready() -> void:
	_setup_resources()


func _setup_resources() -> void:
	if _quad_mesh == null:
		_quad_mesh = QuadMesh.new()
		_quad_mesh.size = Vector2(0.48, 0.48)
	if _material == null:
		var shader := load("res://shaders/firefly.gdshader") as Shader
		_material = ShaderMaterial.new()
		_material.shader = shader
	if _multimesh_node == null:
		_multimesh_node = MultiMeshInstance3D.new()
		_multimesh_node.name = "FireflySwarm"
		_multimesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_multimesh_node.material_override = _material
		add_child(_multimesh_node)


func populate(terrain: TerrainGenerator) -> void:
	_setup_resources()
	_clear_accent_lights()

	var rng := RandomNumberGenerator.new()
	rng.seed = terrain.noise_seed * 3571 + 919

	var half_w := terrain.get_half_width() * 0.84
	var half_l := terrain.get_half_length() * 0.88
	var water_y := terrain.water_level
	var max_y := water_y + terrain.height_scale * 0.34

	var positions: Array[Vector3] = []
	var customs: Array[Color] = []

	var attempts := 0
	var max_attempts := firefly_count * 12

	while positions.size() < firefly_count and attempts < max_attempts:
		attempts += 1
		var wx := rng.randf_range(-half_w, half_w)
		# Fireflies glow over the warm southern & mid valleys before the frozen arctic north
		var wz := rng.randf_range(-half_l * 0.18, half_l * 0.92)
		var wy := terrain.get_height_at(wx, wz)

		# Fireflies love low grassy meadows and near the warm lake shoreline
		if wy < water_y - 0.1 or wy > max_y:
			continue

		var normal := terrain.get_normal_at(wx, wz)
		if wy >= water_y + 0.3 and normal.y < 0.78:
			continue

		var hover_h := rng.randf_range(0.65, 3.6)
		var anchor_y := maxf(wy, water_y) + hover_h
		positions.append(Vector3(wx, anchor_y, wz))

		# R = phase, G = pulse speed, B = drift radius, A = scale
		customs.append(Color(
			rng.randf(),
			rng.randf_range(0.65, 1.85),
			rng.randf_range(0.55, 2.2),
			rng.randf_range(0.65, 1.45)
		))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _quad_mesh
	mm.instance_count = positions.size()

	for i in range(positions.size()):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, positions[i]))
		mm.set_instance_custom_data(i, customs[i])

	_multimesh_node.multimesh = mm

	# Add a handful of warm subtle OmniLights so firefly clusters actually kiss nearby grass/water
	var light_count := mini(10, positions.size())
	for i in range(light_count):
		var pick := (i * positions.size()) / maxi(light_count, 1)
		var pos := positions[pick]
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.86, 0.38)
		light.omni_range = 7.5
		light.omni_attenuation = 1.8
		light.light_energy = 0.0
		light.shadow_enabled = false
		light.position = pos
		add_child(light)
		_accent_lights.append(light)
		_accent_light_bases.append(pos)
		_accent_light_phases.append(rng.randf() * TAU)


func _clear_accent_lights() -> void:
	for l in _accent_lights:
		if is_instance_valid(l):
			l.queue_free()
	_accent_lights.clear()
	_accent_light_bases.clear()
	_accent_light_phases.clear()


func set_activity(activity: float) -> void:
	_current_activity = clampf(activity, 0.0, 1.0)
	if _material != null:
		_material.set_shader_parameter("activity", _current_activity * intensity_multiplier)


func set_intensity(multiplier: float) -> void:
	intensity_multiplier = clampf(multiplier, 0.0, 2.0)
	if _material != null:
		_material.set_shader_parameter("activity", _current_activity * intensity_multiplier)


func _process(delta: float) -> void:
	_time_acc += delta
	var eff := _current_activity * intensity_multiplier
	for i in range(_accent_lights.size()):
		var light := _accent_lights[i]
		var phase := _accent_light_phases[i]
		var pulse := 0.55 + 0.45 * sin(_time_acc * 1.45 + phase)
		light.light_energy = eff * pulse * 0.95
		var base := _accent_light_bases[i]
		light.position = base + Vector3(
			sin(_time_acc * 0.45 + phase) * 1.1,
			sin(_time_acc * 0.85 + phase * 1.7) * 0.45,
			cos(_time_acc * 0.38 + phase) * 1.1
		)
