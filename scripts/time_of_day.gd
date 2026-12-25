class_name TimeOfDayController
extends Node

signal time_updated(hour: float, phase_name: String, kelvin: int)

@export_range(0.0, 24.0) var time_of_day: float = 15.0
@export var auto_advance: bool = true
@export var day_speed_hours_per_sec: float = 0.022
@export var fog_density_multiplier: float = 1.0
@export var volumetric_multiplier: float = 1.0
@export var aurora_intensity: float = 1.2

var sun_light: DirectionalLight3D
var moon_light: DirectionalLight3D
var world_env: WorldEnvironment
var sky_material: ShaderMaterial
var environment: Environment

var current_sun_dir: Vector3 = Vector3(0.4, 0.2, 0.8).normalized()
var current_light_color: Color = Color(1.0, 0.72, 0.42)
var current_light_energy: float = 1.6
var current_horizon_color: Color = Color(0.95, 0.55, 0.32)
var current_zenith_color: Color = Color(0.16, 0.28, 0.58)
var current_cloud_lit_color: Color = Color(1.0, 0.64, 0.40)
var current_cloud_shadow_color: Color = Color(0.28, 0.24, 0.38)
var current_firefly_activity: float = 0.4
var current_phase_name: String = "Golden Hour"
var current_kelvin: int = 2900
var latitude_north: float = 0.0
var autumn_warmth: float = 0.0

# Smooth weather modifiers driven by WeatherSystem
var _w_cloud_coverage: float = 0.30
var _w_storm_darkness: float = 0.0
var _w_fog_mult: float = 1.0
var _w_vol_mult: float = 1.0
var _w_fog_depth_scale: float = 1.0
var _w_fog_tint: Color = Color(0.68, 0.76, 0.86)
var _w_fog_tint_blend: float = 0.0
var _w_light_mult: float = 1.0
var _w_ambient_mult: float = 1.0
var _w_star_vis: float = 1.0
var _w_lightning_flash: float = 0.0
var _w_lightning_dir_xz: Vector2 = Vector2(0.0, -1.0)

# Keyframe table: [hour, zenith_rgb, horizon_rgb, light_rgb, light_energy, ambient_energy, fog_rgb, fog_density, cloud_lit, cloud_shadow, kelvin, firefly_activity, star_vis]
var _keyframes: Array[Dictionary] = [
	{
		"hour": 0.0,
		"zenith": Color(0.015, 0.025, 0.068),
		"horizon": Color(0.045, 0.075, 0.165),
		"light": Color(0.56, 0.70, 0.98),
		"light_energy": 0.28,
		"ambient": 0.16,
		"fog": Color(0.04, 0.065, 0.14),
		"fog_density": 0.0042,
		"cloud_lit": Color(0.14, 0.20, 0.34),
		"cloud_shadow": Color(0.03, 0.05, 0.10),
		"kelvin": 8800.0,
		"firefly": 1.0,
		"stars": 1.0,
	},
	{
		"hour": 4.4,
		"zenith": Color(0.02, 0.038, 0.105),
		"horizon": Color(0.08, 0.14, 0.28),
		"light": Color(0.52, 0.68, 1.0),
		"light_energy": 0.26,
		"ambient": 0.18,
		"fog": Color(0.07, 0.12, 0.24),
		"fog_density": 0.0052,
		"cloud_lit": Color(0.20, 0.28, 0.48),
		"cloud_shadow": Color(0.06, 0.09, 0.18),
		"kelvin": 11500.0,
		"firefly": 1.0,
		"stars": 0.85,
	},
	# Dawn Blue Hour
	{
		"hour": 5.3,
		"zenith": Color(0.055, 0.115, 0.295),
		"horizon": Color(0.26, 0.35, 0.64),
		"light": Color(0.56, 0.72, 1.0),
		"light_energy": 0.48,
		"ambient": 0.30,
		"fog": Color(0.20, 0.29, 0.52),
		"fog_density": 0.0062,
		"cloud_lit": Color(0.46, 0.48, 0.72),
		"cloud_shadow": Color(0.11, 0.16, 0.32),
		"kelvin": 15500.0,
		"firefly": 0.92,
		"stars": 0.42,
	},
	# Sunrise Golden Hour
	{
		"hour": 6.4,
		"zenith": Color(0.16, 0.30, 0.60),
		"horizon": Color(0.98, 0.62, 0.38),
		"light": Color(1.0, 0.66, 0.34),
		"light_energy": 1.85,
		"ambient": 0.36,
		"fog": Color(0.86, 0.60, 0.42),
		"fog_density": 0.0058,
		"cloud_lit": Color(1.0, 0.74, 0.52),
		"cloud_shadow": Color(0.30, 0.30, 0.44),
		"kelvin": 2700.0,
		"firefly": 0.36,
		"stars": 0.02,
	},
	# Crisp Morning
	{
		"hour": 8.5,
		"zenith": Color(0.16, 0.38, 0.76),
		"horizon": Color(0.68, 0.80, 0.94),
		"light": Color(1.0, 0.92, 0.80),
		"light_energy": 1.65,
		"ambient": 0.34,
		"fog": Color(0.68, 0.78, 0.90),
		"fog_density": 0.0030,
		"cloud_lit": Color(1.0, 0.97, 0.93),
		"cloud_shadow": Color(0.55, 0.64, 0.78),
		"kelvin": 5200.0,
		"firefly": 0.0,
		"stars": 0.0,
	},
	# Bright Midday
	{
		"hour": 12.5,
		"zenith": Color(0.13, 0.36, 0.78),
		"horizon": Color(0.62, 0.79, 0.96),
		"light": Color(1.0, 0.97, 0.93),
		"light_energy": 1.82,
		"ambient": 0.36,
		"fog": Color(0.66, 0.80, 0.94),
		"fog_density": 0.0024,
		"cloud_lit": Color(1.0, 1.0, 1.0),
		"cloud_shadow": Color(0.58, 0.68, 0.82),
		"kelvin": 6200.0,
		"firefly": 0.0,
		"stars": 0.0,
	},
	# Late Afternoon
	{
		"hour": 16.0,
		"zenith": Color(0.16, 0.35, 0.72),
		"horizon": Color(0.78, 0.76, 0.78),
		"light": Color(1.0, 0.88, 0.70),
		"light_energy": 1.60,
		"ambient": 0.32,
		"fog": Color(0.78, 0.76, 0.78),
		"fog_density": 0.0034,
		"cloud_lit": Color(1.0, 0.92, 0.82),
		"cloud_shadow": Color(0.48, 0.54, 0.68),
		"kelvin": 4600.0,
		"firefly": 0.0,
		"stars": 0.0,
	},
	# Sunset Golden Hour
	{
		"hour": 18.2,
		"zenith": Color(0.14, 0.25, 0.54),
		"horizon": Color(0.98, 0.50, 0.26),
		"light": Color(1.0, 0.58, 0.26),
		"light_energy": 1.95,
		"ambient": 0.34,
		"fog": Color(0.84, 0.52, 0.36),
		"fog_density": 0.0060,
		"cloud_lit": Color(1.0, 0.64, 0.40),
		"cloud_shadow": Color(0.28, 0.24, 0.38),
		"kelvin": 2450.0,
		"firefly": 0.48,
		"stars": 0.08,
	},
	# Dusk Blue Hour
	{
		"hour": 19.6,
		"zenith": Color(0.045, 0.095, 0.275),
		"horizon": Color(0.22, 0.28, 0.58),
		"light": Color(0.48, 0.66, 1.0),
		"light_energy": 0.46,
		"ambient": 0.28,
		"fog": Color(0.16, 0.23, 0.46),
		"fog_density": 0.0064,
		"cloud_lit": Color(0.38, 0.40, 0.66),
		"cloud_shadow": Color(0.09, 0.13, 0.28),
		"kelvin": 14800.0,
		"firefly": 0.95,
		"stars": 0.52,
	},
	# Early Night
	{
		"hour": 21.0,
		"zenith": Color(0.018, 0.032, 0.082),
		"horizon": Color(0.052, 0.088, 0.195),
		"light": Color(0.56, 0.70, 0.98),
		"light_energy": 0.30,
		"ambient": 0.17,
		"fog": Color(0.045, 0.075, 0.16),
		"fog_density": 0.0044,
		"cloud_lit": Color(0.15, 0.22, 0.38),
		"cloud_shadow": Color(0.035, 0.055, 0.12),
		"kelvin": 9200.0,
		"firefly": 1.0,
		"stars": 0.96,
	},
	{
		"hour": 24.0,
		"zenith": Color(0.015, 0.025, 0.068),
		"horizon": Color(0.045, 0.075, 0.165),
		"light": Color(0.56, 0.70, 0.98),
		"light_energy": 0.28,
		"ambient": 0.16,
		"fog": Color(0.04, 0.065, 0.14),
		"fog_density": 0.0042,
		"cloud_lit": Color(0.14, 0.20, 0.34),
		"cloud_shadow": Color(0.03, 0.05, 0.10),
		"kelvin": 8800.0,
		"firefly": 1.0,
		"stars": 1.0,
	},
]


func setup(p_sun: DirectionalLight3D, p_world_env: WorldEnvironment, p_moon: DirectionalLight3D = null) -> void:
	sun_light = p_sun
	moon_light = p_moon
	world_env = p_world_env

	if world_env.environment == null:
		environment = Environment.new()
		world_env.environment = environment
	else:
		environment = world_env.environment

	var sky_shader := load("res://shaders/sky.gdshader") as Shader
	sky_material = ShaderMaterial.new()
	sky_material.shader = sky_shader

	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_256

	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.05

	# Glow / Bloom so fireflies and golden sun highlights shimmer naturally
	environment.glow_enabled = true
	environment.glow_intensity = 0.48
	environment.glow_strength = 0.85
	environment.glow_bloom = 0.18
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Distance-based atmospheric horizon fog: keeps foreground razor sharp while smoothly
	# dissolving distant map edges and far coastlines into the sky horizon!
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_depth_begin = 110.0
	environment.fog_depth_end = 620.0
	environment.fog_depth_curve = 1.35
	environment.fog_aerial_perspective = 0.52
	environment.fog_sky_affect = 0.06
	environment.fog_sun_scatter = 0.58

	# True Forward+ Volumetric Fog & God Rays scaled for the vast 900m world
	environment.volumetric_fog_enabled = true
	environment.volumetric_fog_density = 0.006
	environment.volumetric_fog_anisotropy = 0.68
	environment.volumetric_fog_length = 380.0
	environment.volumetric_fog_detail_spread = 1.8
	environment.volumetric_fog_ambient_inject = 0.36
	environment.volumetric_fog_sky_affect = 0.20
	environment.volumetric_fog_temporal_reprojection_enabled = true

	# Soft contact SSAO for richer rock & terrain crevices
	environment.ssao_enabled = true
	environment.ssao_intensity = 1.35
	environment.ssao_radius = 1.6

	apply_time(time_of_day)


func _process(delta: float) -> void:
	var scrub := 0.0
	var joy_ids := Input.get_connected_joypads()
	if not joy_ids.is_empty():
		var j := joy_ids[0]
		var r2 := Input.get_joy_axis(j, JOY_AXIS_TRIGGER_RIGHT)
		var l2 := Input.get_joy_axis(j, JOY_AXIS_TRIGGER_LEFT)
		# Analog deadzone & gentle curve so light squeezes fine-tune sunrise/sunset
		if r2 > 0.08:
			var t := (r2 - 0.08) / 0.92
			scrub += t * t * 3.8
		if l2 > 0.08:
			var t := (l2 - 0.08) / 0.92
			scrub -= t * t * 3.8

	if absf(scrub) > 0.0001:
		time_of_day = fposmod(time_of_day + delta * scrub, 24.0)
	elif auto_advance:
		time_of_day = fposmod(time_of_day + delta * day_speed_hours_per_sec, 24.0)
	apply_time(time_of_day)


func set_hour(hour: float) -> void:
	time_of_day = fposmod(hour, 24.0)
	apply_time(time_of_day)


func set_latitude(north_t: float) -> void:
	latitude_north = clampf(north_t, 0.0, 1.0)


func set_autumn_warmth(w: float) -> void:
	autumn_warmth = clampf(w, 0.0, 1.0)


func set_weather_overrides(ovr: Dictionary) -> void:
	_w_cloud_coverage = float(ovr.get("cloud_coverage", 0.32))
	_w_storm_darkness = clampf(float(ovr.get("storm_darkness", 0.0)), 0.0, 1.0)
	_w_fog_mult = float(ovr.get("fog_mult", 1.0))
	_w_vol_mult = float(ovr.get("vol_mult", 1.0))
	_w_fog_depth_scale = float(ovr.get("fog_depth_scale", 1.0))
	_w_fog_tint = ovr.get("fog_tint", _w_fog_tint)
	_w_fog_tint_blend = clampf(float(ovr.get("fog_tint_blend", 0.0)), 0.0, 1.0)
	_w_light_mult = float(ovr.get("light_mult", 1.0))
	_w_ambient_mult = float(ovr.get("ambient_mult", 1.0))
	_w_star_vis = clampf(float(ovr.get("star_vis", 1.0)), 0.0, 1.0)
	_w_lightning_flash = maxf(float(ovr.get("lightning_flash", 0.0)), 0.0)
	_w_lightning_dir_xz = ovr.get("lightning_dir_xz", _w_lightning_dir_xz)


func apply_time(hour: float) -> void:
	if sun_light == null or environment == null or sky_material == null:
		return

	var h := fposmod(hour, 24.0)

	# Find surrounding keyframes
	var kf0: Dictionary = _keyframes[0]
	var kf1: Dictionary = _keyframes[1]
	for i in range(_keyframes.size() - 1):
		if h >= _keyframes[i]["hour"] and h <= _keyframes[i + 1]["hour"]:
			kf0 = _keyframes[i]
			kf1 = _keyframes[i + 1]
			break

	var span := maxf(float(kf1["hour"]) - float(kf0["hour"]), 0.0001)
	var t := clampf((h - float(kf0["hour"])) / span, 0.0, 1.0)
	# Smooth ease for silky lighting transitions
	var st := t * t * (3.0 - 2.0 * t)

	current_zenith_color = (kf0["zenith"] as Color).lerp(kf1["zenith"] as Color, st)
	current_horizon_color = (kf0["horizon"] as Color).lerp(kf1["horizon"] as Color, st)
	current_light_color = (kf0["light"] as Color).lerp(kf1["light"] as Color, st)
	current_light_energy = lerpf(kf0["light_energy"], kf1["light_energy"], st)
	var ambient_energy := lerpf(kf0["ambient"], kf1["ambient"], st)
	var fog_col := (kf0["fog"] as Color).lerp(kf1["fog"] as Color, st)
	var fog_dens := lerpf(kf0["fog_density"], kf1["fog_density"], st) * fog_density_multiplier
	var cloud_lit := (kf0["cloud_lit"] as Color).lerp(kf1["cloud_lit"] as Color, st)
	var cloud_shadow := (kf0["cloud_shadow"] as Color).lerp(kf1["cloud_shadow"] as Color, st)
	current_cloud_lit_color = cloud_lit
	current_cloud_shadow_color = cloud_shadow
	current_kelvin = int(round(lerpf(kf0["kelvin"], kf1["kelvin"], st)))
	current_firefly_activity = lerpf(kf0["firefly"], kf1["firefly"], st)
	var star_vis := lerpf(kf0["stars"], kf1["stars"], st)

	# Latitude-aware solar arc:
	# - Even in the south, keep the sun gracefully angled (~40° max) so snow & grass hold rich color.
	# - Moving north lowers the arc & shortens daylight dramatically (grazing polar sun & long aurora nights!).
	var day_angle := ((h - 6.0) / 24.0) * TAU
	var sun_amp := lerpf(0.64, 0.46, latitude_north)
	var sun_offset := lerpf(0.0, -0.30, latitude_north)
	var sun_elev := sin(day_angle) * sun_amp + sun_offset
	var sun_azim := cos(day_angle) * lerpf(0.92, 0.72, latitude_north)
	var south_tilt := lerpf(0.72, 0.96, latitude_north)
	var sun_dir := Vector3(sun_azim, sun_elev, south_tilt).normalized()
	var moon_dir := Vector3(-sun_azim, -sun_elev * 0.85, -south_tilt).normalized()

	current_sun_dir = sun_dir

	# Crossfade energy smoothly between separate SunLight and MoonLight
	# so shadows NEVER whip 180 degrees around the world!
	var sun_fade := smoothstep(-0.08, 0.14, sun_elev)
	var moon_fade := smoothstep(0.06, -0.14, sun_elev)

	# Keep arctic midday slightly tinted warm-gold when the sun skims the southern horizon,
	# and bathe the autumn zone in cozy honey-amber afternoon warmth instead of gray gloom!
	var low_arctic_warm := clampf(1.0 - smoothstep(0.02, 0.34, sun_elev), 0.0, 1.0) * sun_fade
	var eff_light_col := current_light_color.lerp(Color(1.0, 0.74, 0.46), low_arctic_warm * 0.48)
	eff_light_col = eff_light_col.lerp(Color(1.0, 0.76, 0.44), autumn_warmth * sun_fade * 0.46)
	eff_light_col = eff_light_col.lerp(Color(0.76, 0.84, 0.98), _w_storm_darkness * 0.55)
	var eff_ambient := lerpf(minf(ambient_energy, 0.24), ambient_energy, sun_fade) * _w_ambient_mult
	var eff_light_energy := lerpf(current_light_energy * 0.72, current_light_energy, smoothstep(0.0, 0.42, sun_elev)) * _w_light_mult

	# Lightning illuminates the whole 3D landscape with a crisp blue-white flash!
	if _w_lightning_flash > 0.01:
		eff_ambient += _w_lightning_flash * 1.15
		eff_light_energy += _w_lightning_flash * 1.85
		eff_light_col = eff_light_col.lerp(Color(0.78, 0.90, 1.0), clampf(_w_lightning_flash * 0.75, 0.0, 0.85))
	current_light_energy = eff_light_energy

	sun_light.basis = Basis.looking_at(-sun_dir, Vector3.UP)
	sun_light.light_color = eff_light_col
	sun_light.light_energy = eff_light_energy * sun_fade
	sun_light.shadow_opacity = lerpf(0.0, 0.92, sun_fade) * lerpf(1.0, 0.35, _w_storm_darkness)
	sun_light.shadow_enabled = sun_fade > 0.02

	if moon_light != null:
		moon_light.basis = Basis.looking_at(-moon_dir, Vector3.UP)
		moon_light.light_color = Color(0.56, 0.72, 1.0)
		moon_light.light_energy = (maxf(eff_light_energy, 0.28) * moon_fade * 0.95) + _w_lightning_flash * 1.4
		moon_light.shadow_opacity = lerpf(0.0, 0.58, moon_fade) * lerpf(1.0, 0.35, _w_storm_darkness)
		moon_light.shadow_enabled = moon_fade > 0.02

	# Update environment distance fog & volumetric lighting god rays
	environment.ambient_light_energy = eff_ambient
	# Blend fog color toward sky horizon, autumn honey warmth, and active weather tint (slate storm / whiteout blizzard / dense fog)
	var warm_fog_tint := Color(0.94, 0.68, 0.40) if sun_fade > 0.25 else Color(0.32, 0.24, 0.34)
	var horizon_fog := fog_col.lerp(current_horizon_color, 0.38).lerp(warm_fog_tint, autumn_warmth * 0.36)
	var weather_fog_lit := _w_fog_tint * clampf(0.30 + sun_fade * 0.75, 0.24, 1.1)
	horizon_fog = horizon_fog.lerp(weather_fog_lit, _w_fog_tint_blend)
	if _w_lightning_flash > 0.01:
		horizon_fog = horizon_fog.lerp(Color(0.76, 0.88, 1.0), clampf(_w_lightning_flash * 0.62, 0.0, 0.72))
	environment.fog_light_color = horizon_fog
	var dist_scale := _w_fog_depth_scale / clampf(fog_density_multiplier, 0.25, 3.0)
	environment.fog_depth_begin = clampf(110.0 * dist_scale, 8.0, 260.0)
	environment.fog_depth_end = clampf(620.0 * dist_scale, 72.0, 1400.0)
	environment.fog_density = clampf((0.55 + fog_density_multiplier * 0.45) * lerpf(1.0, 1.25, _w_fog_tint_blend), 0.0, 1.0)

	var vol_base := lerpf(0.0038, 0.0078, clampf(fog_dens / maxf(0.006 * maxf(fog_density_multiplier, 0.1), 0.0001), 0.0, 1.0))
	environment.volumetric_fog_density = clampf(vol_base * fog_density_multiplier * volumetric_multiplier * _w_vol_mult * (1.0 + autumn_warmth * 0.28), 0.0, 0.048)
	environment.volumetric_fog_albedo = fog_col.lerp(Color(1.0, 1.0, 1.0), 0.35).lerp(Color(1.0, 0.78, 0.48), autumn_warmth * 0.38).lerp(weather_fog_lit, _w_fog_tint_blend * 0.75)
	environment.volumetric_fog_emission = fog_col.lerp(warm_fog_tint, autumn_warmth * 0.42).lerp(weather_fog_lit, _w_fog_tint_blend * 0.65) * 0.18
	environment.volumetric_fog_emission_energy = lerpf(0.18, 0.55, 1.0 - sun_fade) + _w_lightning_flash * 0.75
	environment.volumetric_fog_anisotropy = lerpf(0.45, 0.78, clampf(sun_fade * 0.8 + 0.2, 0.0, 1.0))
	sun_light.light_volumetric_fog_energy = lerpf(0.0, 2.2, sun_fade * smoothstep(0.02, 0.45, 1.0 - absf(sun_elev - 0.16))) * lerpf(1.0, 0.45, _w_storm_darkness)
	if moon_light != null:
		moon_light.light_volumetric_fog_energy = lerpf(0.0, 0.85, moon_fade)

	# Update sky shader uniforms
	sky_material.set_shader_parameter("sun_direction", sun_dir)
	sky_material.set_shader_parameter("moon_direction", moon_dir)
	sky_material.set_shader_parameter("zenith_color", current_zenith_color)
	sky_material.set_shader_parameter("horizon_color", current_horizon_color)
	sky_material.set_shader_parameter("sun_tint", current_light_color)
	sky_material.set_shader_parameter("cloud_lit_color", cloud_lit)
	sky_material.set_shader_parameter("cloud_shadow_color", cloud_shadow)
	sky_material.set_shader_parameter("cloud_coverage", _w_cloud_coverage)
	sky_material.set_shader_parameter("storm_darkness", _w_storm_darkness)
	sky_material.set_shader_parameter("lightning_flash", _w_lightning_flash)
	sky_material.set_shader_parameter("lightning_dir_xz", _w_lightning_dir_xz)
	# Keep northern skies & aurora softly active during the long low-sun polar twilight/night!
	var arctic_aurora_boost := clampf(latitude_north * (1.0 - sun_fade) * 0.65, 0.0, 0.65)
	sky_material.set_shader_parameter("sun_visibility", smoothstep(-0.14, 0.08, sun_elev))
	sky_material.set_shader_parameter("star_visibility", maxf(star_vis, (1.0 - sun_fade) * latitude_north * 0.9) * _w_star_vis)
	sky_material.set_shader_parameter("aurora_intensity", (aurora_intensity + arctic_aurora_boost) * lerpf(0.15, 1.0, _w_star_vis))

	current_phase_name = _classify_phase(h)
	emit_signal("time_updated", h, current_phase_name, current_kelvin)


func _classify_phase(h: float) -> String:
	if h >= 4.7 and h < 5.8:
		return "Blue Hour (Dawn)"
	elif h >= 5.8 and h < 7.4:
		return "Golden Hour (Sunrise)"
	elif h >= 7.4 and h < 10.5:
		return "Morning"
	elif h >= 10.5 and h < 15.5:
		return "Midday"
	elif h >= 15.5 and h < 17.3:
		return "Afternoon"
	elif h >= 17.3 and h < 19.0:
		return "Golden Hour (Sunset)"
	elif h >= 19.0 and h < 20.4:
		return "Blue Hour (Dusk)"
	else:
		return "Night"
