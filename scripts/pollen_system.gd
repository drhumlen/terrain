class_name PollenSystem
extends MultiMeshInstance3D

@export var mote_count: int = 1100

var _material: ShaderMaterial
var _quad_mesh: QuadMesh
var _follow_cam: Camera3D
var _intensity: float = 0.0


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
		var shader := load("res://shaders/pollen.gdshader") as Shader
		_material = ShaderMaterial.new()
		_material.shader = shader
		_material.set_shader_parameter("pollen_intensity", _intensity)

	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 36.0
	custom_aabb = AABB(Vector3(-10000.0, -10000.0, -10000.0), Vector3(20000.0, 20000.0, 20000.0))

	if multimesh == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 97531

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _quad_mesh
		mm.instance_count = mote_count

		for i in range(mote_count):
			mm.set_instance_transform(i, Transform3D.IDENTITY)
			mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))

		multimesh = mm


func set_intensity(val: float) -> void:
	_intensity = clampf(val, 0.0, 1.25)
	if _material != null:
		_material.set_shader_parameter("pollen_intensity", _intensity)
	visible = _intensity > 0.01


func update_lighting(light_col: Color, light_energy: float) -> void:
	if _material == null:
		return
	var col := light_col.lerp(Color(1.0, 0.90, 0.62), 0.52)
	_material.set_shader_parameter("mote_color", col * clampf(0.45 + light_energy * 0.45, 0.35, 1.25))


func _process(_delta: float) -> void:
	if _follow_cam != null and _material != null and visible:
		_material.set_shader_parameter("box_center", _follow_cam.global_position + Vector3(0.0, 2.0, 0.0))
