extends Node3D

var terrain: TerrainGenerator
var water_mesh: MeshInstance3D
var water_material: ShaderMaterial
var grass: GrassSystem
var fireflies: FireflySystem
var props: EnvironmentProps
var time_ctrl: TimeOfDayController
var cam: CameraController
var hud: TerrainHUD
var sun_light: DirectionalLight3D
var world_env: WorldEnvironment


func _ready() -> void:
	_build_scene()
	_connect_signals()

	# Initial world generation (starts at Golden Hour Sunset 18:12!)
	terrain.generate(42, 34.0, 2.0)
	_sync_all_lighting()


func _build_scene() -> void:
	# Environment & Sun/Moon light
	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.name = "SunLight"
	sun_light.shadow_enabled = true
	sun_light.shadow_blur = 1.4
	sun_light.directional_shadow_max_distance = 220.0
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	add_child(sun_light)

	# Terrain
	terrain = TerrainGenerator.new()
	terrain.name = "Terrain"
	add_child(terrain)

	# Refractive water plane (subdivided for smooth rolling waves)
	var plane := PlaneMesh.new()
	plane.size = Vector2(360.0, 360.0)
	plane.subdivide_width = 128
	plane.subdivide_depth = 128

	water_material = ShaderMaterial.new()
	water_material.shader = load("res://shaders/water.gdshader") as Shader

	water_mesh = MeshInstance3D.new()
	water_mesh.name = "Water"
	water_mesh.mesh = plane
	water_mesh.material_override = water_material
	water_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water_mesh.position = Vector3(0.0, terrain.water_level, 0.0)
	add_child(water_mesh)

	# 3D Grass blades
	grass = GrassSystem.new()
	grass.name = "Grass3D"
	add_child(grass)

	# Fireflies
	fireflies = FireflySystem.new()
	fireflies.name = "Fireflies"
	add_child(fireflies)

	# Rocks & Pine Trees
	props = EnvironmentProps.new()
	props.name = "EnvironmentProps"
	add_child(props)

	# Time-of-day lighting controller
	time_ctrl = TimeOfDayController.new()
	time_ctrl.name = "TimeOfDay"
	add_child(time_ctrl)
	time_ctrl.setup(sun_light, world_env)

	# Camera
	cam = CameraController.new()
	cam.name = "MainCamera"
	cam.terrain = terrain
	cam.current = true
	add_child(cam)

	# HUD
	hud = TerrainHUD.new()
	hud.name = "HUD"
	add_child(hud)


func _connect_signals() -> void:
	terrain.terrain_generated.connect(_on_terrain_generated)
	time_ctrl.time_updated.connect(_on_time_updated)

	hud.time_slider_changed.connect(func(h: float) -> void:
		time_ctrl.set_hour(h)
	)
	hud.preset_selected.connect(func(h: float) -> void:
		time_ctrl.set_hour(h)
	)
	hud.play_toggled.connect(func(playing: bool) -> void:
		time_ctrl.auto_advance = playing
	)
	hud.day_speed_changed.connect(func(spd: float) -> void:
		time_ctrl.day_speed_hours_per_sec = spd
	)
	hud.regenerate_requested.connect(func(seed_val: int, height_scale: float, water_lvl: float) -> void:
		terrain.generate(seed_val, height_scale, water_lvl)
	)
	hud.water_level_changed.connect(func(lvl: float) -> void:
		water_mesh.position.y = lvl
		terrain.set_water_level(lvl)
	)
	hud.grass_density_changed.connect(func(d: float) -> void:
		grass.density_factor = d
		grass.populate(terrain)
	)
	hud.firefly_intensity_changed.connect(func(intensity: float) -> void:
		fireflies.set_intensity(intensity)
	)
	hud.fog_density_changed.connect(func(mult: float) -> void:
		time_ctrl.fog_density_multiplier = mult
		time_ctrl.apply_time(time_ctrl.time_of_day)
	)
	hud.wave_height_changed.connect(func(wh: float) -> void:
		water_material.set_shader_parameter("wave_height", wh)
	)
	hud.camera_mode_toggled.connect(func() -> void:
		var is_orbit := cam.toggle_mode()
		hud.update_camera_mode_label(is_orbit)
	)


func _on_terrain_generated() -> void:
	water_mesh.position.y = terrain.water_level
	grass.populate(terrain)
	fireflies.populate(terrain)
	props.populate(terrain)


func _on_time_updated(hour: float, phase_name: String, kelvin: int) -> void:
	hud.update_time_display(hour, phase_name, kelvin)
	_sync_all_lighting()


func _sync_all_lighting() -> void:
	var sun_dir := time_ctrl.current_sun_dir
	var light_col := time_ctrl.current_light_color
	var light_energy := time_ctrl.current_light_energy

	if terrain.terrain_material != null:
		terrain.terrain_material.set_shader_parameter("sun_direction", sun_dir)
		terrain.terrain_material.set_shader_parameter("sun_color", light_col)

	if water_material != null:
		water_material.set_shader_parameter("sun_direction", sun_dir)
		water_material.set_shader_parameter("sun_color", light_col)
		water_material.set_shader_parameter("sun_energy", light_energy)
		water_material.set_shader_parameter("sky_horizon_color", time_ctrl.current_horizon_color)
		water_material.set_shader_parameter("sky_zenith_color", time_ctrl.current_zenith_color)

	grass.set_sun_parameters(sun_dir, light_col, light_energy)
	fireflies.set_activity(time_ctrl.current_firefly_activity)
