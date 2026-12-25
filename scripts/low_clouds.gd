class_name LowCloudSystem
extends Node3D

@export_range(0.0, 2.0) var density_multiplier: float = 1.0

var _layers: Array[MeshInstance3D] = []
var _materials: Array[ShaderMaterial] = []
var _base_heights: Array[float] = [6.4, 15.8, 28.5, 58.0]
var _base_densities: Array[float] = [0.22, 0.20, 0.16, 0.13]


func _ready() -> void:
	_build_layers()


func _build_layers() -> void:
	var shader := load("res://shaders/low_clouds.gdshader") as Shader

	var configs := [
		{"size": 3200.0, "scale": 0.011, "speed": 0.014, "coverage": 0.40, "soft": 7.5, "near": 7.0},
		{"size": 3400.0, "scale": 0.0085, "speed": 0.012, "coverage": 0.44, "soft": 10.0, "near": 8.5},
		{"size": 3600.0, "scale": 0.0068, "speed": 0.010, "coverage": 0.48, "soft": 13.0, "near": 10.5},
		{"size": 3800.0, "scale": 0.0052, "speed": 0.008, "coverage": 0.52, "soft": 16.0, "near": 12.0},
	]

	for i in range(configs.size()):
		var cfg: Dictionary = configs[i]
		var plane := PlaneMesh.new()
		plane.size = Vector2(float(cfg["size"]), float(cfg["size"]) * 1.4)
		plane.subdivide_width = 1
		plane.subdivide_depth = 1

		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("noise_scale", cfg["scale"])
		mat.set_shader_parameter("drift_speed", cfg["speed"])
		mat.set_shader_parameter("coverage", cfg["coverage"])
		mat.set_shader_parameter("soft_depth_distance", cfg["soft"])
		mat.set_shader_parameter("near_fade_distance", cfg["near"])
		mat.set_shader_parameter("density_multiplier", _base_densities[i] * density_multiplier)

		var mi := MeshInstance3D.new()
		mi.name = "CloudDeck_%d" % i
		mi.mesh = plane
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0.0, _base_heights[i], -400.0)
		add_child(mi)

		_layers.append(mi)
		_materials.append(mat)


func sync_to_water_level(water_level: float) -> void:
	for i in range(_layers.size()):
		_layers[i].position.y = water_level + _base_heights[i]


func sync_to_world_size(world_width: float, world_length: float) -> void:
	var span_x := maxf(3200.0, world_width * 2.8)
	var span_z := maxf(4600.0, world_length * 2.8 + 1400.0)
	var center_z := -world_length * 0.5
	for i in range(_layers.size()):
		var mi := _layers[i]
		if mi.mesh is PlaneMesh:
			(mi.mesh as PlaneMesh).size = Vector2(span_x, span_z)
		mi.position.z = center_z
		_materials[i].set_shader_parameter("fade_center_z", center_z)
		_materials[i].set_shader_parameter("fade_radius_x", span_x * 0.34)
		_materials[i].set_shader_parameter("fade_radius_z", span_z * 0.36)


func set_density_multiplier(mult: float) -> void:
	density_multiplier = clampf(mult, 0.0, 2.0)
	for i in range(_materials.size()):
		_materials[i].set_shader_parameter("density_multiplier", _base_densities[i] * density_multiplier)


func update_lighting(sun_dir: Vector3, sun_col: Color, sun_energy: float, cloud_lit: Color, cloud_shadow: Color) -> void:
	for i in range(_materials.size()):
		var mat := _materials[i]
		mat.set_shader_parameter("sun_direction", sun_dir)
		mat.set_shader_parameter("sun_color", sun_col)
		mat.set_shader_parameter("sun_energy", sun_energy)
		mat.set_shader_parameter("cloud_lit_color", cloud_lit)
		mat.set_shader_parameter("cloud_shadow_color", cloud_shadow)
		mat.set_shader_parameter("density_multiplier", _base_densities[i] * density_multiplier)
