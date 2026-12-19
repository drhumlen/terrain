class_name RainSystem
extends MultiMeshInstance3D

@export var drop_count: int = 2600
@export_range(0.0, 1.0) var intensity: float = 0.65

var _material: ShaderMaterial
var _quad_mesh: QuadMesh
var _follow_cam: Camera3D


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
		var shader := load("res://shaders/rain.gdshader") as Shader
		_material = ShaderMaterial.new()
		_material.shader = shader
		_material.set_shader_parameter("rain_intensity", intensity)

	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 40.0
	# Prevent frustum culling at any camera position or look angle in the 900m world
	custom_aabb = AABB(Vector3(-10000.0, -10000.0, -10000.0), Vector3(20000.0, 20000.0, 20000.0))

	if multimesh == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 8191

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _quad_mesh
		mm.instance_count = drop_count

		for i in range(drop_count):
			mm.set_instance_transform(i, Transform3D.IDENTITY)
			mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))

		multimesh = mm


func set_intensity(val: float) -> void:
	intensity = clampf(val, 0.0, 1.0)
	if _material != null:
		_material.set_shader_parameter("rain_intensity", intensity)
	visible = intensity > 0.01


func update_lighting(light_col: Color, horizon_col: Color, light_energy: float) -> void:
	if _material == null:
		return
	var tint := horizon_col.lerp(light_col, 0.35).lerp(Color(0.84, 0.90, 0.98), 0.32)
	var brightness := clampf(0.32 + light_energy * 0.42, 0.28, 1.15)
	_material.set_shader_parameter("rain_color", tint * brightness)


func _process(_delta: float) -> void:
	if _follow_cam != null and _material != null:
		var c := _follow_cam.global_position
		_material.set_shader_parameter("box_center", c + Vector3(0.0, 5.0, 0.0))
