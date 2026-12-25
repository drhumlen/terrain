class_name RainSystem
extends MultiMeshInstance3D

@export var drop_count: int = 5600
@export var splash_count: int = 320
@export_range(0.0, 1.0) var intensity: float = 0.65

var _material: ShaderMaterial
var _quad_mesh: QuadMesh
var _splash_mm: MultiMeshInstance3D
var _splash_mat: ShaderMaterial
var _splash_cursor: int = 0
var _splash_rng := RandomNumberGenerator.new()
var _follow_cam: Camera3D
var _terrain: TerrainGenerator


func _ready() -> void:
	_setup()


func setup(cam: Camera3D, terrain: TerrainGenerator = null) -> void:
	_follow_cam = cam
	_terrain = terrain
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

	if _splash_mm == null:
		_splash_rng.seed = 31337
		_splash_mat = ShaderMaterial.new()
		_splash_mat.shader = load("res://shaders/rain_splash.gdshader") as Shader
		_splash_mat.set_shader_parameter("rain_intensity", intensity)

		var sq := QuadMesh.new()
		sq.size = Vector2(1.0, 1.0)

		var smm := MultiMesh.new()
		smm.transform_format = MultiMesh.TRANSFORM_3D
		smm.use_custom_data = true
		smm.mesh = sq
		smm.instance_count = splash_count
		for i in range(splash_count):
			smm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0.0, -999.0, 0.0)))
			smm.set_instance_custom_data(i, Color(_splash_rng.randf(), _splash_rng.randf(), _splash_rng.randf(), _splash_rng.randf()))

		_splash_mm = MultiMeshInstance3D.new()
		_splash_mm.name = "RainSplashes"
		_splash_mm.multimesh = smm
		_splash_mm.material_override = _splash_mat
		_splash_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_splash_mm.custom_aabb = AABB(Vector3(-10000.0, -10000.0, -10000.0), Vector3(20000.0, 20000.0, 20000.0))
		add_child(_splash_mm)


func set_intensity(val: float) -> void:
	intensity = clampf(val, 0.0, 1.0)
	if _material != null:
		_material.set_shader_parameter("rain_intensity", intensity)
	if _splash_mat != null:
		_splash_mat.set_shader_parameter("rain_intensity", intensity)
	visible = intensity > 0.01


func set_wind_params(wx: float, wz: float, fall_spd: float) -> void:
	if _material != null:
		_material.set_shader_parameter("wind_x", wx)
		_material.set_shader_parameter("wind_z", wz)
		_material.set_shader_parameter("fall_speed", maxf(fall_spd, 12.0))


func set_lightning_flash(flash: float) -> void:
	if _material != null:
		_material.set_shader_parameter("lightning_flash", flash)
	if _splash_mat != null:
		_splash_mat.set_shader_parameter("lightning_flash", flash)


func update_lighting(light_col: Color, horizon_col: Color, light_energy: float, sun_dir: Vector3 = Vector3(0.3, 0.5, 0.8)) -> void:
	if _material == null:
		return
	var tint := horizon_col.lerp(light_col, 0.35).lerp(Color(0.86, 0.92, 1.0), 0.36)
	var brightness := clampf(0.34 + light_energy * 0.44, 0.30, 1.25)
	_material.set_shader_parameter("rain_color", tint * brightness)
	_material.set_shader_parameter("sun_direction", sun_dir)
	if _splash_mat != null:
		_splash_mat.set_shader_parameter("splash_color", tint.lerp(Color.WHITE, 0.42) * clampf(0.45 + light_energy * 0.42, 0.40, 1.35))


func _process(_delta: float) -> void:
	if _follow_cam == null or _material == null:
		return
	var c := _follow_cam.global_position
	_material.set_shader_parameter("box_center", c + Vector3(0.0, 5.5, 0.0))

	# Continuously recycle ground/water splash anchors around the camera while raining
	if _terrain != null and _splash_mm != null and _splash_mm.multimesh != null and intensity > 0.04:
		var smm := _splash_mm.multimesh
		var updates := int(clampf(8.0 + intensity * 18.0, 6.0, 26.0))
		var water_y := _terrain.water_level
		for _u in range(updates):
			var a := _splash_rng.randf() * TAU
			var r := sqrt(_splash_rng.randf()) * 28.0
			var sx := c.x + cos(a) * r
			var sz := c.z + sin(a) * r
			var sy := maxf(_terrain.get_height_at(sx, sz), water_y)
			smm.set_instance_transform(_splash_cursor, Transform3D(Basis.IDENTITY, Vector3(sx, sy + 0.02, sz)))
			_splash_cursor = (_splash_cursor + 1) % splash_count
