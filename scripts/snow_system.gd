class_name SnowSystem
extends MultiMeshInstance3D

@export var flake_count: int = 3200
@export_range(0.0, 2.0) var intensity: float = 1.0

var _material: ShaderMaterial
var _quad_mesh: QuadMesh
var _follow_cam: Camera3D
var _snow_line_y: float = 42.0


func _ready() -> void:
	_setup()


func setup(cam: Camera3D) -> void:
	_follow_cam = cam
	_setup()


func _setup() -> void:
	if _quad_mesh == null:
		_quad_mesh = QuadMesh.new()
		_quad_mesh.size = Vector2(1.0, 1.0)

	if _material == null:
		var shader := load("res://shaders/snow.gdshader") as Shader
		_material = ShaderMaterial.new()
		_material.shader = shader
		_material.set_shader_parameter("snow_intensity", intensity)
		_material.set_shader_parameter("snow_line_y", _snow_line_y)

	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 45.0
	# Prevent frustum culling at any camera position or look angle in the 900m world
	custom_aabb = AABB(Vector3(-10000.0, -10000.0, -10000.0), Vector3(20000.0, 20000.0, 20000.0))

	if multimesh == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 65537

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _quad_mesh
		mm.instance_count = flake_count

		for i in range(flake_count):
			mm.set_instance_transform(i, Transform3D.IDENTITY)
			mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))

		multimesh = mm


func sync_to_terrain(water_level: float, height_scale: float) -> void:
	_snow_line_y = water_level + height_scale * 0.44
	if _material != null:
		_material.set_shader_parameter("snow_line_y", _snow_line_y)


func get_snow_factor_at_y(world_y: float) -> float:
	return smoothstep(_snow_line_y - 14.0, _snow_line_y + 4.0, world_y)


func set_intensity(val: float) -> void:
	intensity = clampf(val, 0.0, 2.0)
	if _material != null:
		_material.set_shader_parameter("snow_intensity", intensity)
	visible = intensity > 0.01


func set_wind_params(wx: float, wz: float, fall_spd: float) -> void:
	if _material != null:
		_material.set_shader_parameter("wind_x", wx)
		_material.set_shader_parameter("wind_z", wz)
		_material.set_shader_parameter("fall_speed", maxf(fall_spd, 1.6))


func update_lighting(light_col: Color, horizon_col: Color, light_energy: float) -> void:
	if _material == null:
		return
	var base := horizon_col.lerp(Color(0.92, 0.96, 1.0), 0.55)
	var brightness := clampf(0.45 + light_energy * 0.38, 0.42, 1.35)
	_material.set_shader_parameter("snow_color", base * brightness)
	_material.set_shader_parameter("glint_color", light_col.lerp(Color(1.0, 1.0, 1.0), 0.48) * clampf(0.9 + light_energy * 0.5, 0.85, 2.2))


func _process(_delta: float) -> void:
	if _follow_cam != null and _material != null:
		var c := _follow_cam.global_position
		_material.set_shader_parameter("box_center", c + Vector3(0.0, 4.0, 0.0))
