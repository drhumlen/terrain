extends Node3D

var terrain: TerrainGenerator
var water_mesh: MeshInstance3D
var water_material: ShaderMaterial
var grass: GrassSystem
var fireflies: FireflySystem
var props: EnvironmentProps
var flora: FloraSystem
var wildlife: WildlifeSystem
var islands: IslandSystem
var rivers: RiverSystem
var corals: CoralSystem
var snowmen: SnowmanSystem
var gemstones: GemstoneSystem
var wind_sys: WindSystem
var low_clouds: LowCloudSystem
var weather: WeatherSystem
var rain: RainSystem
var snow: SnowSystem
var autumn_leaves: AutumnLeavesSystem
var pollen: PollenSystem
var cozy_autumn: CozyAutumnProps
var player: PlayerController
var torches: TorchSystem
var rock_throws: RockThrowSystem
var footprints: FootprintSystem
var destruction: DestructionSystem
var fireworks: FireworkSystem
var delivery: DeliveryMissionSystem
var audio_sys: AudioSystem
var music_sys: MusicSystem
var _rain_mult: float = 1.0
var _snow_mult: float = 1.0
var _rain_wetness: float = 0.0
var _low_cloud_base_mult: float = 1.0
var _base_wave_height: float = 0.34
var _weather_ui_timer: float = 0.0
var _prev_joy_weather_left: bool = false
var _prev_joy_weather_right: bool = false
var _slide_puff_timer: float = 0.0
var _prev_cam_pos: Vector3 = Vector3.ZERO
var _has_prev_cam_pos: bool = false
var time_ctrl: TimeOfDayController
var cam: CameraController
var hud: TerrainHUD
var start_menu: StartMenu
var sun_light: DirectionalLight3D
var moon_light: DirectionalLight3D
var world_env: WorldEnvironment


func _ready() -> void:
	_build_scene()
	_connect_signals()

	# Parse optional --seed=<num> / --seed <num> / --random-seed / --skip-menu from CLI
	var start_seed := _parse_seed_from_cmdline(42)
	hud.set_seed_display(start_seed)
	print("TerrainViz world seed: %d" % start_seed)

	# Initial world generation
	terrain.generate(start_seed, 152.0, 4.0)
	_sync_all_lighting()

	# Drop straight into the world on launch; the World Setup menu stays available via the H/Start panel
	var init_cfg := terrain.get_world_config()
	init_cfg["start_hour"] = time_ctrl.time_of_day
	init_cfg.merge(music_sys.get_music_config(), true)
	start_menu.apply_config(init_cfg)
	var open_menu := _has_cmdline_flag("--show-menu") and DisplayServer.get_name() != "headless"
	if open_menu:
		start_menu.show_menu(init_cfg)
		player.controls_enabled = false
		hud.set_panel_visible(false)
	else:
		start_menu.hide_menu()
		player.controls_enabled = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_BRACKETRIGHT or kc == KEY_PAGEUP or kc == KEY_EQUAL or kc == KEY_KP_ADD:
			_step_seed(1)
		elif kc == KEY_BRACKETLEFT or kc == KEY_PAGEDOWN or kc == KEY_MINUS or kc == KEY_KP_SUBTRACT:
			_step_seed(-1)


func _step_seed(delta_val: int) -> void:
	var next_seed := clampi(terrain.noise_seed + delta_val, 1, 99999)
	if next_seed == terrain.noise_seed:
		return
	hud.set_seed_display(next_seed)
	print("TerrainViz world seed: %d" % next_seed)
	terrain.generate(next_seed, terrain.height_scale, terrain.water_level)


func _parse_seed_from_cmdline(default_seed: int) -> int:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		args = OS.get_cmdline_args()
	for i in range(args.size()):
		var a: String = args[i]
		if a == "--random-seed":
			return randi_range(1, 99999)
		elif a.begins_with("--seed="):
			var raw := a.substr(7)
			if raw.is_valid_int():
				return clampi(raw.to_int(), 1, 99999)
		elif a == "--seed" and i + 1 < args.size():
			var next_a: String = args[i + 1]
			if next_a.is_valid_int():
				return clampi(next_a.to_int(), 1, 99999)
	return default_seed


func _has_cmdline_flag(flag: String) -> bool:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		args = OS.get_cmdline_args()
	return args.has(flag)


func _apply_and_generate_config(cfg: Dictionary) -> void:
	terrain.apply_world_config(cfg)
	var s := int(cfg.get("seed", terrain.noise_seed))
	hud.set_seed_display(s)
	if cfg.has("start_hour") and time_ctrl != null:
		time_ctrl.set_hour(float(cfg["start_hour"]))
	print("TerrainViz world seed: %d (%dx%dm)" % [s, int(terrain.terrain_width), int(terrain.terrain_length)])
	terrain.generate(s, terrain.height_scale, terrain.water_level)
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
	sun_light.directional_shadow_max_distance = 420.0
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	add_child(sun_light)

	# Dedicated MoonLight so sun & moon crossfade smoothly without spinning shadows 180 deg!
	moon_light = DirectionalLight3D.new()
	moon_light.name = "MoonLight"
	moon_light.light_color = Color(0.56, 0.72, 1.0)
	moon_light.light_energy = 0.0
	moon_light.shadow_enabled = false
	moon_light.shadow_blur = 1.8
	moon_light.directional_shadow_max_distance = 360.0
	moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(moon_light)

	# Terrain
	terrain = TerrainGenerator.new()
	terrain.name = "Terrain"
	add_child(terrain)

	# Refractive water plane stretching cleanly across both Leg 1 and the forward Delivery Leg
	var plane := PlaneMesh.new()
	plane.size = Vector2(2200.0, 8400.0)
	plane.subdivide_width = 110
	plane.subdivide_depth = 260

	water_material = ShaderMaterial.new()
	water_material.shader = load("res://shaders/water.gdshader") as Shader

	water_mesh = MeshInstance3D.new()
	water_mesh.name = "Water"
	water_mesh.mesh = plane
	water_mesh.material_override = water_material
	water_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water_mesh.position = Vector3(0.0, terrain.water_level, -1200.0)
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

	# Wildflowers, bushes, small rocks, moss cushions & old dried-out dead trees
	flora = FloraSystem.new()
	flora.name = "Flora"
	add_child(flora)

	# Shy crows, soaring songbirds & hopping rabbits
	wildlife = WildlifeSystem.new()
	wildlife.name = "Wildlife"
	add_child(wildlife)

	# Distant archipelago islands out in the surrounding ocean
	islands = IslandSystem.new()
	islands.name = "OceanIslands"
	add_child(islands)

	# Flowing alpine rivers running down the hills into the central lake
	rivers = RiverSystem.new()
	rivers.name = "Rivers"
	add_child(rivers)

	# Glowing bioluminescent corals across lake and pond beds
	corals = CoralSystem.new()
	corals.name = "GlowingCorals"
	add_child(corals)

	# Unique procedural snowmen scattered in the snowy mountain areas
	snowmen = SnowmanSystem.new()
	snowmen.name = "Snowmen"
	add_child(snowmen)

	# Glittering mountain gemstones (rubies, emeralds, amethyst) & metallic ores (gold, silver, copper)
	gemstones = GemstoneSystem.new()
	gemstones.name = "Gemstones"
	add_child(gemstones)

	# Local wind, ridge turbulence & rising thermal updrafts
	wind_sys = WindSystem.new()
	wind_sys.name = "WindSystem"
	add_child(wind_sys)

	# Low drifting valley clouds & mist decks
	low_clouds = LowCloudSystem.new()
	low_clouds.name = "LowClouds"
	add_child(low_clouds)

	# Closed-loop hydrological Weather & 3D Cloud Formation System
	weather = WeatherSystem.new()
	weather.name = "WeatherClouds"
	add_child(weather)

	# Playable 3rd-person traveler (Keyboard + Mouse + Gamepad support)
	player = PlayerController.new()
	player.name = "Player"
	player.terrain = terrain
	add_child(player)

	# Placeable ground torches with flickering flame, embers & warm light
	torches = TorchSystem.new()
	torches.name = "GroundTorches"
	add_child(torches)
	torches.setup(terrain, player)

	# Throwable rocks + dynamic water ripples & splash droplets
	rock_throws = RockThrowSystem.new()
	rock_throws.name = "RockThrows"
	add_child(rock_throws)
	rock_throws.setup(terrain, player, water_material)

	# Snow footprints & landing/running dust & snow puffs
	footprints = FootprintSystem.new()
	footprints.name = "FootprintsAndPuffs"
	add_child(footprints)
	footprints.setup(terrain, player)

	# Dynamic procedural soundscape (wind, rain, shore waves, crickets, footsteps, sword, splashes)
	audio_sys = AudioSystem.new()
	audio_sys.name = "AudioSystem"
	add_child(audio_sys)

	# Interactive procedural soundtrack (Meadow -> Arctic Christmas, Flight swell, EMA tempo)
	music_sys = MusicSystem.new()
	music_sys.name = "MusicSystem"
	add_child(music_sys)

	# Sword destruction & flying debris for gems, ores, snowmen, torches, rocks & flora
	destruction = DestructionSystem.new()
	destruction.name = "DestructionSystem"
	add_child(destruction)
	destruction.setup(terrain, player, gemstones, snowmen, torches, flora, props, audio_sys)

	# Aerial fireworks & slow-falling sky flares powered by collected mineral Carats
	fireworks = FireworkSystem.new()
	fireworks.name = "Fireworks"
	add_child(fireworks)
	fireworks.setup(terrain, player, audio_sys)

	# North Pole giant Christmas tree, collectible presents & return delivery mission
	delivery = DeliveryMissionSystem.new()
	delivery.name = "DeliveryMission"
	add_child(delivery)
	delivery.setup(terrain, player, audio_sys, fireworks)

	# Time-of-day lighting controller
	time_ctrl = TimeOfDayController.new()
	time_ctrl.name = "TimeOfDay"
	add_child(time_ctrl)
	time_ctrl.setup(sun_light, world_env, moon_light)

	# Camera
	cam = CameraController.new()
	cam.name = "MainCamera"
	cam.terrain = terrain
	cam.player = player
	cam.current = true
	add_child(cam)
	weather.setup_camera(cam)

	# Dynamic rainfall streaks & splashes anchored around the camera
	rain = RainSystem.new()
	rain.name = "Rainfall"
	add_child(rain)
	rain.setup(cam, terrain)

	# Glittering alpine snowfall on the high snowy mountains
	snow = SnowSystem.new()
	snow.name = "MountainSnow"
	add_child(snow)
	snow.setup(cam)

	# Drifting golden & crimson falling autumn leaves inside the autumn zone
	autumn_leaves = AutumnLeavesSystem.new()
	autumn_leaves.name = "AutumnLeaves"
	add_child(autumn_leaves)
	autumn_leaves.setup(cam)

	# Sunlit golden dust & afternoon pollen motes floating lazily in warm summer, autumn & spring
	pollen = PollenSystem.new()
	pollen.name = "GoldenPollen"
	add_child(pollen)
	pollen.setup(cam)

	# Cozy stone-ringed campfires, wooden trail lanterns, harvest pumpkins & leaf mounds
	cozy_autumn = CozyAutumnProps.new()
	cozy_autumn.name = "CozyAutumnProps"
	add_child(cozy_autumn)

	# HUD
	hud = TerrainHUD.new()
	hud.name = "HUD"
	add_child(hud)

	# Start Menu overlay (world size presets + rich world generation parameters)
	start_menu = StartMenu.new()
	start_menu.name = "StartMenu"
	add_child(start_menu)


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
	hud.start_menu_requested.connect(func() -> void:
		var cur_cfg := terrain.get_world_config()
		cur_cfg["start_hour"] = time_ctrl.time_of_day
		cur_cfg.merge(music_sys.get_music_config(), true)
		start_menu.show_menu(cur_cfg)
		player.controls_enabled = false
	)
	start_menu.music_config_changed.connect(func(mcfg: Dictionary) -> void:
		music_sys.apply_music_config(mcfg)
	)
	start_menu.preview_world.connect(func(cfg: Dictionary) -> void:
		_apply_and_generate_config(cfg)
	)
	start_menu.start_journey.connect(func(cfg: Dictionary) -> void:
		var cur_cfg := terrain.get_world_config()
		var changed := (
			int(cfg["seed"]) != terrain.noise_seed
			or absf(float(cfg["world_width"]) - float(cur_cfg["world_width"])) > 0.5
			or absf(float(cfg["world_length"]) - float(cur_cfg["world_length"])) > 0.5
			or absf(float(cfg["height_scale"]) - float(cur_cfg["height_scale"])) > 0.5
			or absf(float(cfg["water_level"]) - float(cur_cfg["water_level"])) > 0.05
			or absf(float(cfg["ruggedness"]) - float(cur_cfg["ruggedness"])) > 0.01
			or absf(float(cfg["snow_bias"]) - float(cur_cfg["snow_bias"])) > 0.005
			or absf(float(cfg["tree_density"]) - float(cur_cfg["tree_density"])) > 0.01
			or absf(float(cfg["christmas_spirit"]) - float(cur_cfg["christmas_spirit"])) > 0.01
			or absf(float(cfg["water_features"]) - float(cur_cfg["water_features"])) > 0.01
		)
		if changed:
			_apply_and_generate_config(cfg)
		elif cfg.has("start_hour"):
			time_ctrl.set_hour(float(cfg["start_hour"]))
		start_menu.hide_menu()
		player.controls_enabled = true
	)
	hud.water_level_changed.connect(func(lvl: float) -> void:
		water_mesh.position.y = lvl
		terrain.set_water_level(lvl)
		low_clouds.sync_to_water_level(lvl)
		snow.sync_to_terrain(lvl, terrain.height_scale)
		footprints.sync_to_terrain(lvl, terrain.height_scale)
		weather.sync_to_terrain(lvl, terrain.height_scale)
		corals.populate(terrain)
	)
	hud.grass_density_changed.connect(func(d: float) -> void:
		grass.density_factor = d
		grass.populate(terrain, 0, Vector2(player.global_position.x, player.global_position.z))
	)
	hud.firefly_intensity_changed.connect(func(intensity: float) -> void:
		fireflies.set_intensity(intensity)
	)
	hud.fog_density_changed.connect(func(mult: float) -> void:
		time_ctrl.fog_density_multiplier = mult
		time_ctrl.apply_time(time_ctrl.time_of_day)
	)
	hud.volumetric_beams_changed.connect(func(mult: float) -> void:
		time_ctrl.volumetric_multiplier = mult
		time_ctrl.apply_time(time_ctrl.time_of_day)
	)
	hud.low_clouds_changed.connect(func(mult: float) -> void:
		_low_cloud_base_mult = mult
		low_clouds.set_density_multiplier(mult)
	)
	hud.rain_intensity_changed.connect(func(val: float) -> void:
		_rain_mult = val * 1.45
	)
	hud.snow_intensity_changed.connect(func(val: float) -> void:
		_snow_mult = val
		if terrain.terrain_material != null:
			terrain.terrain_material.set_shader_parameter("snow_glitter_intensity", val)
		props.set_snow_glitter_intensity(val)
	)
	hud.weather_mode_selected.connect(func(mode_id: int) -> void:
		if mode_id < 0:
			weather.set_auto_cycle(true)
		else:
			weather.set_auto_cycle(false)
			weather.set_weather(mode_id as WeatherSystem.WeatherType, false)
	)
	weather.lightning_struck.connect(func(intensity: float, dist_m: float, _bolt_dir: Vector3) -> void:
		if audio_sys != null:
			audio_sys.play_thunder(dist_m, intensity)
	)
	hud.aurora_intensity_changed.connect(func(val: float) -> void:
		time_ctrl.aurora_intensity = val
		time_ctrl.apply_time(time_ctrl.time_of_day)
	)
	hud.wave_height_changed.connect(func(wh: float) -> void:
		_base_wave_height = wh
		water_material.set_shader_parameter("wave_height", wh)
	)
	hud.volume_changed.connect(func(vol: float) -> void:
		audio_sys.set_volume(vol)
	)
	hud.music_volume_changed.connect(func(vol: float) -> void:
		music_sys.set_volume(vol)
	)
	hud.music_rock_changed.connect(func(drive: float) -> void:
		music_sys.set_rock_drive(drive)
	)
	footprints.footstep_triggered.connect(func(surface: String, intensity: float) -> void:
		audio_sys.play_footstep(surface, intensity)
	)
	player.sword_swung.connect(func() -> void:
		audio_sys.play_sword_whoosh()
		if player.is_grounded:
			var s := "snow" if player.global_position.y >= (terrain.water_level + terrain.height_scale * 0.40) else "grass"
			footprints.spawn_puff_burst(player.global_position, s, 3, 0.85)
	)
	player.glider_opened.connect(func() -> void:
		audio_sys.play_glider_open()
	)
	rock_throws.water_splashed.connect(func(strength: float) -> void:
		audio_sys.play_splash(strength)
	)
	torches.torch_count_changed.connect(func(count: int) -> void:
		if count > 0:
			audio_sys.play_torch_ignite()
	)
	wildlife.crow_cawed.connect(func(intensity: float) -> void:
		audio_sys.play_crow_caw(intensity)
	)
	destruction.shard_collected.connect(func(kind: String, value: int, color: Color) -> void:
		hud.add_gem_carats(kind, value, color)
	)
	fireworks.launch_requested.connect(_try_launch_firework)
	delivery.mission_completed.connect(func() -> void:
		print("Mission complete! Advancing to next world seed...")
		_step_seed(1)
	)
	hud.firework_requested.connect(_try_launch_firework)
	hud.camera_mode_toggled.connect(func() -> void:
		cam.cycle_mode()
	)
	hud.invert_y_toggled.connect(func(inverted: bool) -> void:
		cam.invert_y = inverted
	)
	hud.place_torch_requested.connect(func() -> void:
		torches.place_torch_at_player()
	)
	hud.clear_torches_requested.connect(func() -> void:
		torches.clear_all()
	)
	cam.mode_changed.connect(func(mode_name: String, _mode_id: int) -> void:
		hud.update_camera_mode_label(mode_name)
	)


func _process(delta: float) -> void:
	var cur_eff_rain := 0.0
	var cur_eff_snow := 0.0
	var cur_storm := 0.0
	var cur_alt_norm := 0.0
	var cur_shore_prox := 0.0
	# Global weather state machine: Sunny, Overcast, Dense Fog, Rain, Thunderstorm, Snow, Blizzard
	if cam != null and rain != null and snow != null and weather != null:
		# Controller D-Pad Left / Right cycles weather states directly
		var joy_ids_w := Input.get_connected_joypads()
		if not joy_ids_w.is_empty():
			var jw := joy_ids_w[0]
			var wl_now := Input.is_joy_button_pressed(jw, JOY_BUTTON_DPAD_LEFT)
			var wr_now := Input.is_joy_button_pressed(jw, JOY_BUTTON_DPAD_RIGHT)
			if wr_now and not _prev_joy_weather_right:
				weather.cycle_weather(1)
				_weather_ui_timer = 0.25
			elif wl_now and not _prev_joy_weather_left:
				weather.cycle_weather(-1)
				_weather_ui_timer = 0.25
			_prev_joy_weather_left = wl_now
			_prev_joy_weather_right = wr_now
		else:
			_prev_joy_weather_left = false
			_prev_joy_weather_right = false

		var w_pos := player.global_position if (player != null and cam.mode == CameraController.MODE_PLAYER) else cam.global_position
		var w_nt := terrain.get_north_progress(w_pos.z) if terrain != null else 0.0
		var local_snow_y := terrain.get_snow_line_at(w_pos.z) if terrain != null else NAN
		weather.update_weather(delta, w_pos, w_nt, local_snow_y)
		var sample := weather.get_sample()
		if time_ctrl != null:
			time_ctrl.set_weather_overrides(weather.get_environment_overrides())
		var eff_rain := clampf(float(sample["rain"]) * _rain_mult, 0.0, 1.0)
		var eff_snow := clampf(float(sample["snow"]) * _snow_mult, 0.0, 2.0)
		cur_eff_rain = eff_rain
		cur_eff_snow = eff_snow
		cur_storm = float(sample["storm"])
		rain.set_intensity(eff_rain)
		rain.set_wind_params(float(sample["wind_x"]), float(sample["wind_z"]), float(sample["rain_speed"]))
		rain.set_lightning_flash(float(sample["lightning_flash"]))
		# Smoothly soak & slowly dry terrain during/after rainfall
		var wet_rate := 0.26 if eff_rain > _rain_wetness else 0.055
		_rain_wetness = lerpf(_rain_wetness, clampf(eff_rain * 1.15, 0.0, 1.0), clampf(delta * wet_rate, 0.0, 1.0))
		if terrain != null and terrain.terrain_material != null:
			terrain.terrain_material.set_shader_parameter("rain_wetness", _rain_wetness)
		snow.set_intensity(eff_snow)
		snow.set_wind_params(float(sample["wind_x"]), float(sample["wind_z"]), float(sample["snow_speed"]))
		if low_clouds != null:
			low_clouds.set_density_multiplier(_low_cloud_base_mult * float(sample["low_cloud_mult"]))
		if water_material != null:
			water_material.set_shader_parameter("rain_intensity", eff_rain)
			water_material.set_shader_parameter("wave_height", clampf(_base_wave_height * float(sample["wave_mult"]), 0.02, 0.95))

		var wind_label := ""
		var wind_turb := 0.0
		if wind_sys != null and player != null:
			wind_sys.update_weather(time_ctrl.current_sun_dir.y, float(sample["storm"]))
			var w := wind_sys.sample_wind_at(player.global_position)
			player.external_wind = w["velocity"]
			player.external_turbulence = float(w["turbulence"])
			wind_label = w["label"]
			wind_turb = float(w["turbulence"])
			if player.boundary_gale_strength > 0.14:
				wind_label = "Coastal Gale ↑"
				wind_turb = maxf(wind_turb, clampf(player.boundary_gale_strength * 0.85, 0.0, 1.0))

		if audio_sys != null and player != null:
			var alt_norm := clampf((player.global_position.y - terrain.water_level) / maxf(terrain.height_scale * 0.6, 1.0), 0.0, 1.0)
			var ground_y := terrain.get_height_at(player.global_position.x, player.global_position.z)
			var shore_prox := 1.0 - smoothstep(0.0, 26.0, absf(ground_y - terrain.water_level))
			cur_alt_norm = alt_norm
			cur_shore_prox = shore_prox
			var h_rel := ground_y - terrain.water_level
			var meadow_factor := smoothstep(0.8, 3.2, h_rel) * (1.0 - smoothstep(terrain.height_scale * 0.34, terrain.height_scale * 0.46, h_rel))
			var b_info := wildlife.get_bird_density_at(player.global_position) if wildlife != null else {"songbird_density": 0.4}
			var wind_audio := clampf(alt_norm + wind_turb * 0.55 + cur_storm * 0.42, 0.0, 1.0)
			audio_sys.update_environment(eff_rain, wind_audio, shore_prox, player.is_gliding, time_ctrl.current_firefly_activity, float(b_info["songbird_density"]), meadow_factor)

		_weather_ui_timer += delta
		if _weather_ui_timer >= 0.25:
			_weather_ui_timer = 0.0
			hud.update_weather_display(sample["label"], bool(sample["auto"]), wind_label)

	# Live Compass Bar, Mission status & Metric Speedometer updates every frame
	if time_ctrl != null and player != null and terrain != null:
		var p_nt := terrain.get_north_progress(player.global_position.z)
		var on_leg1 := player.global_position.z >= -terrain.get_half_length()
		# Compact autumn chapter (0.18..0.38) giving way early to sprawling snowy Christmas hills!
		var leaf_w := 0.0
		if on_leg1 and p_nt > 0.18 and p_nt < 0.38:
			leaf_w = sin(clampf((p_nt - 0.18) / 0.20, 0.0, 1.0) * PI)
		var aut_w := 0.0
		if on_leg1 and p_nt > 0.17 and p_nt < 0.40:
			aut_w = sin(clampf((p_nt - 0.17) / 0.23, 0.0, 1.0) * PI)
		time_ctrl.set_latitude(p_nt)
		time_ctrl.set_autumn_warmth(aut_w)
		if autumn_leaves != null:
			autumn_leaves.set_intensity(leaf_w * 1.15)
		if pollen != null:
			# Sunlit floating pollen motes in daytime summer/early-autumn/spring (fade out at night & in winter!)
			var day_vis := clampf(1.0 - time_ctrl.current_firefly_activity * 1.25, 0.0, 1.0)
			var season_vis := 1.0 - smoothstep(0.28, 0.42, p_nt)
			pollen.set_intensity(day_vis * season_vis * 0.95)

	if hud != null and cam != null:
		var fwd := Vector3(-cam.global_basis.z.x, 0.0, -cam.global_basis.z.z)
		var heading := atan2(fwd.x, -fwd.z) if fwd.length_squared() > 0.001 else 0.0
		var origin_pos := player.global_position if (player != null and cam.mode == CameraController.MODE_PLAYER) else cam.global_position
		var t_pts: Array[Vector3] = torches.get_positions() if torches != null else []
		var targets: Array[Dictionary] = delivery.get_compass_targets() if delivery != null else []
		hud.update_compass_targets(heading, origin_pos, t_pts, targets)
		if delivery != null:
			var ms := delivery.get_mission_status()
			hud.update_mission_display(str(ms["text"]), ms["color"])

		var spd_ms := 0.0
		var alt_m := 0.0
		var mode_lbl := "IDLE"
		var stalling := false
		if cam.mode == CameraController.MODE_FLY:
			if _has_prev_cam_pos and delta > 0.0001:
				spd_ms = cam.global_position.distance_to(_prev_cam_pos) / delta
			alt_m = maxf(cam.global_position.y - terrain.water_level, 0.0)
			mode_lbl = "FLY"
		elif player != null:
			var hv := Vector2(player.velocity.x, player.velocity.z)
			spd_ms = hv.length()
			alt_m = maxf(player.global_position.y - terrain.water_level, 0.0)
			stalling = player.is_stalling
			if player.is_swimming:
				mode_lbl = "SWIM"
			elif player.is_gliding:
				if player.is_diving:
					mode_lbl = "DIVE"
				elif player.is_flaring:
					mode_lbl = "FLARE"
				else:
					mode_lbl = "GLIDE"
			elif player.is_sliding:
				mode_lbl = "SLIDE"
				_slide_puff_timer -= delta
				if _slide_puff_timer <= 0.0 and footprints != null:
					var s := "snow" if player.global_position.y >= terrain.get_snow_line_at(player.global_position.z) else "rock"
					footprints.spawn_puff_burst(player.global_position, s, 2, clampf(spd_ms / 14.0, 0.65, 1.35))
					_slide_puff_timer = 0.08
			elif player.is_sprinting:
				mode_lbl = "SPRINT"
			elif spd_ms > 0.4:
				mode_lbl = "WALK"
			else:
				mode_lbl = "IDLE"
		hud.update_speedometer(spd_ms, alt_m, mode_lbl, stalling)
		if music_sys != null:
			var np_prog := terrain.get_north_progress(origin_pos.z)
			var is_fly_cam := (cam.mode == CameraController.MODE_FLY)
			var music_spd := spd_ms if is_fly_cam else player.velocity.length()
			var music_glide := is_fly_cam or player.is_gliding
			var music_grounded := false if is_fly_cam else player.is_grounded
			var music_swim := false if is_fly_cam else player.is_swimming
			var music_boost := is_fly_cam or (player != null and (player.is_sprinting or player.is_sliding or player.is_diving))
			var gale_f := clampf(player.boundary_gale_strength, 0.0, 1.0) if player != null else 0.0
			var deliver_f := 1.0 if (delivery != null and delivery.phase == DeliveryMissionSystem.Phase.DELIVER) else 0.0
			music_sys.update_environment_fx(time_ctrl.current_firefly_activity, cur_eff_rain, cur_eff_snow, cur_storm, cur_alt_norm, cur_shore_prox, gale_f, deliver_f)
			music_sys.update_state(np_prog, music_spd, music_glide, music_grounded, music_swim, delta, music_boost)
			hud.update_music_display(music_sys.get_status_label())
		_prev_cam_pos = cam.global_position
		_has_prev_cam_pos = true


func _try_launch_firework() -> void:
	if hud == null or fireworks == null:
		return
	var pal := hud.get_collected_mineral_palette()
	if hud.spend_carats(FireworkSystem.FIREWORK_COST):
		fireworks.launch(pal)


func _on_terrain_generated() -> void:
	# Dynamically size ocean plane to cover both Leg 1 and Leg 2 for ANY configured world size!
	if water_mesh != null and water_mesh.mesh is PlaneMesh:
		var pm := water_mesh.mesh as PlaneMesh
		var w_span := maxf(2200.0, terrain.terrain_width * 3.8)
		var l_span := maxf(6800.0, terrain.terrain_length * 3.2 + 1200.0)
		pm.size = Vector2(w_span, l_span)
		water_mesh.position = Vector3(0.0, terrain.water_level, -terrain.terrain_length * 0.5)
	water_mesh.position.y = terrain.water_level
	fireflies.populate(terrain)
	props.populate(terrain)
	flora.populate(terrain)
	wildlife.set_player(player)
	wildlife.populate(terrain)
	islands.populate(terrain)
	rivers.populate(terrain)
	corals.populate(terrain)
	snowmen.populate(terrain)
	gemstones.populate(terrain)
	cozy_autumn.populate(terrain)
	wind_sys.populate(terrain)
	torches.clear_all()
	destruction.clear_debris()
	fireworks.clear_all()
	low_clouds.sync_to_water_level(terrain.water_level)
	low_clouds.sync_to_world_size(terrain.terrain_width, terrain.terrain_length)
	snow.sync_to_terrain(terrain.water_level, terrain.height_scale)
	footprints.sync_to_terrain(terrain.water_level, terrain.height_scale)
	footprints.clear_all()
	weather.populate(terrain)
	player.spawn_on_scenic_bank()
	grass.set_follow_target(player)
	grass.populate(terrain, 0, Vector2(player.global_position.x, player.global_position.z))
	delivery.populate(terrain)
	if music_sys != null:
		music_sys.set_world_seed(terrain.noise_seed)
	cam.snap_to_player()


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
	player.set_lantern_env_factor(time_ctrl.current_firefly_activity)
	props.set_festive_glow(clampf(0.28 + time_ctrl.current_firefly_activity * 0.82, 0.25, 1.15))
	if cozy_autumn != null:
		cozy_autumn.set_glow_factor(clampf(0.32 + time_ctrl.current_firefly_activity * 0.88, 0.30, 1.25))
	props.update_snow_lighting(sun_dir, light_col)
	if delivery != null:
		delivery.update_lighting(sun_dir, light_col, clampf(0.28 + time_ctrl.current_firefly_activity * 0.82, 0.25, 1.15))
	corals.set_glow_factor(clampf(0.22 + time_ctrl.current_firefly_activity * 0.98, 0.20, 1.25))
	low_clouds.update_lighting(
		sun_dir,
		light_col,
		light_energy,
		time_ctrl.current_cloud_lit_color,
		time_ctrl.current_cloud_shadow_color
	)
	rain.update_lighting(light_col, time_ctrl.current_horizon_color, light_energy, sun_dir)
	snow.update_lighting(light_col, time_ctrl.current_horizon_color, light_energy)
	if autumn_leaves != null:
		autumn_leaves.update_lighting(sun_dir, light_col, light_energy)
	if pollen != null:
		pollen.update_lighting(light_col, light_energy)
	rivers.update_lighting(sun_dir, light_col, light_energy)
	gemstones.update_lighting(sun_dir, light_col, light_energy, time_ctrl.current_firefly_activity, time_ctrl.current_horizon_color)
