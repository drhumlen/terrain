class_name TerrainHUD
extends CanvasLayer

signal time_slider_changed(hour: float)
signal preset_selected(hour: float)
signal play_toggled(playing: bool)
signal day_speed_changed(speed: float)
signal regenerate_requested(seed_val: int, height_scale: float, water_level: float)
signal start_menu_requested()
signal water_level_changed(level: float)
signal grass_density_changed(density: float)
signal firefly_intensity_changed(intensity: float)
signal fog_density_changed(multiplier: float)
signal volumetric_beams_changed(multiplier: float)
signal low_clouds_changed(multiplier: float)
signal rain_intensity_changed(intensity: float)
signal snow_intensity_changed(intensity: float)
signal weather_mode_selected(mode_id: int)
signal aurora_intensity_changed(intensity: float)
signal wave_height_changed(height: float)
signal volume_changed(val: float)
signal music_volume_changed(val: float)
signal music_rock_changed(val: float)
signal camera_mode_toggled()
signal invert_y_toggled(inverted: bool)
signal place_torch_requested()
signal clear_torches_requested()
signal firework_requested()

var _panel: PanelContainer
var _phase_label: Label
var _clock_label: Label
var _kelvin_label: Label
var _sky_clock: SkyClockDial
var _compass: CompassBar
var _speedometer: SpeedometerGauge
var _time_slider: HSlider
var _play_button: Button
var _seed_input: SpinBox
var _height_slider: HSlider
var _water_slider: HSlider
var _cam_button: Button
var _pad_label: Label
var _weather_label: Label
var _mission_label: Label
var _music_label: Label
var _carats_total: int = 0
var _carats_label: Label
var _carats_flash: float = 0.0
var _carats_gem_icon: GemIcon
var _firework_btn: Button
var _gem_counts: Dictionary = {
	"ruby": 0,
	"emerald": 0,
	"amethyst": 0,
	"gold": 0,
	"silver": 0,
	"copper": 0,
}
var _gem_count_labels: Dictionary = {}
var _fps_label: Label
var _fps_timer: float = 0.0
var _prev_joy_start: bool = false

var _suppress_time_signal: bool = false
var _is_playing: bool = true


func _ready() -> void:
	_build_ui()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_refresh_controller_status()


func _process(delta: float) -> void:
	if _carats_flash > 0.0:
		_carats_flash = maxf(_carats_flash - delta * 3.8, 0.0)
		if _carats_label != null:
			var warm := Color(1.0, 0.96, 0.72).lerp(Color(0.98, 0.97, 0.94), 1.0 - _carats_flash)
			_carats_label.add_theme_color_override("font_color", warm)
		if _carats_gem_icon != null:
			_carats_gem_icon.set_flash(_carats_flash)

	_fps_timer += delta
	if _fps_label != null and _fps_timer >= 0.25:
		_fps_timer = 0.0
		var fps := int(Engine.get_frames_per_second())
		_fps_label.text = "%d FPS" % fps
		if fps >= 55:
			_fps_label.add_theme_color_override("font_color", Color(0.65, 0.95, 0.72, 0.85))
		elif fps >= 30:
			_fps_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.45, 0.88))
		else:
			_fps_label.add_theme_color_override("font_color", Color(1.0, 0.52, 0.46, 0.92))

	var joy_ids := Input.get_connected_joypads()
	if joy_ids.is_empty():
		_prev_joy_start = false
		return
	var start_now := Input.is_joy_button_pressed(joy_ids[0], JOY_BUTTON_START)
	if start_now and not _prev_joy_start:
		_panel.visible = not _panel.visible
	_prev_joy_start = start_now


func _on_joy_connection_changed(_device: int, _connected: bool) -> void:
	_refresh_controller_status()


func _refresh_controller_status() -> void:
	if _pad_label == null:
		return
	var joy_ids := Input.get_connected_joypads()
	if joy_ids.is_empty():
		_pad_label.text = "Controller: Not detected"
		_pad_label.add_theme_color_override("font_color", Color(0.68, 0.72, 0.80, 0.72))
	else:
		var joy_name := Input.get_joy_name(joy_ids[0])
		if joy_name.length() > 22:
			joy_name = joy_name.substr(0, 22) + "..."
		_pad_label.text = "Controller: " + joy_name
		_pad_label.add_theme_color_override("font_color", Color(0.62, 0.94, 0.68, 0.95))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_H:
			_panel.visible = not _panel.visible


func _build_ui() -> void:
	# Top-left compact live atmospheric readout badge
	var status_panel := PanelContainer.new()
	status_panel.position = Vector2(18, 18)
	status_panel.add_theme_stylebox_override("panel", _make_glass_style(12))
	add_child(status_panel)

	var status_box := VBoxContainer.new()
	status_box.add_theme_constant_override("separation", 2)
	status_panel.add_child(status_box)

	var title_lbl := Label.new()
	title_lbl.text = "TERRAINVIZ"
	title_lbl.add_theme_font_size_override("font_size", 11)
	title_lbl.add_theme_color_override("font_color", Color(0.95, 0.78, 0.48, 0.92))
	status_box.add_child(title_lbl)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	status_box.add_child(top_row)

	# Visual 24-hour celestial dial showing horizon, twilight gradient, sun & moon orbit
	_sky_clock = SkyClockDial.new()
	_sky_clock.custom_minimum_size = Vector2(72, 72)
	top_row.add_child(_sky_clock)

	var clock_col := VBoxContainer.new()
	clock_col.add_theme_constant_override("separation", 1)
	clock_col.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_child(clock_col)

	_clock_label = Label.new()
	_clock_label.text = "13:00"
	_clock_label.add_theme_font_size_override("font_size", 26)
	_clock_label.add_theme_color_override("font_color", Color(0.98, 0.97, 0.94))
	clock_col.add_child(_clock_label)

	_phase_label = Label.new()
	_phase_label.text = "Midday"
	_phase_label.add_theme_font_size_override("font_size", 12)
	_phase_label.add_theme_color_override("font_color", Color(0.95, 0.94, 0.88))
	clock_col.add_child(_phase_label)

	_kelvin_label = Label.new()
	_kelvin_label.text = "6200 K color temp"
	_kelvin_label.add_theme_font_size_override("font_size", 10)
	_kelvin_label.add_theme_color_override("font_color", Color(0.74, 0.80, 0.90, 0.88))
	clock_col.add_child(_kelvin_label)

	# Top-center sleek compass bar with cardinal ticks, degree readout & landmark pips
	var compass_panel := PanelContainer.new()
	compass_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	compass_panel.offset_left = -210
	compass_panel.offset_right = 210
	compass_panel.offset_top = 18
	compass_panel.offset_bottom = 74
	compass_panel.add_theme_stylebox_override("panel", _make_glass_style(6))
	add_child(compass_panel)

	_compass = CompassBar.new()
	_compass.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_compass.size_flags_vertical = Control.SIZE_EXPAND_FILL
	compass_panel.add_child(_compass)

	_pad_label = Label.new()
	_pad_label.text = "Controller: Not detected"
	_pad_label.add_theme_font_size_override("font_size", 10)
	_pad_label.add_theme_color_override("font_color", Color(0.68, 0.72, 0.80, 0.72))
	status_box.add_child(_pad_label)

	_weather_label = Label.new()
	_weather_label.text = "Weather: Clear Skies"
	_weather_label.add_theme_font_size_override("font_size", 10)
	_weather_label.add_theme_color_override("font_color", Color(0.76, 0.88, 1.0, 0.88))
	status_box.add_child(_weather_label)

	_mission_label = Label.new()
	_mission_label.text = "Goal: Reach the North Pole Tree"
	_mission_label.add_theme_font_size_override("font_size", 11)
	_mission_label.add_theme_color_override("font_color", Color(0.98, 0.88, 0.52, 0.96))
	status_box.add_child(_mission_label)

	# Sleek gemstone currency pouch (Carats + per-gem breakdown) tucked cleanly inside top-left card
	status_box.add_child(HSeparator.new())
	var pouch_row := HBoxContainer.new()
	pouch_row.add_theme_constant_override("separation", 7)
	pouch_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	status_box.add_child(pouch_row)

	_carats_gem_icon = GemIcon.new()
	_carats_gem_icon.custom_minimum_size = Vector2(20, 20)
	pouch_row.add_child(_carats_gem_icon)

	_carats_label = Label.new()
	_carats_label.text = "0"
	_carats_label.add_theme_font_size_override("font_size", 18)
	_carats_label.add_theme_color_override("font_color", Color(0.98, 0.97, 0.94))
	pouch_row.add_child(_carats_label)

	var unit_lbl := Label.new()
	unit_lbl.text = "CARATS"
	unit_lbl.add_theme_font_size_override("font_size", 10)
	unit_lbl.add_theme_color_override("font_color", Color(0.95, 0.80, 0.46, 0.90))
	pouch_row.add_child(unit_lbl)

	var gem_grid := HBoxContainer.new()
	gem_grid.add_theme_constant_override("separation", 8)
	status_box.add_child(gem_grid)

	var gem_defs := [
		["ruby", Color(0.94, 0.16, 0.30)],
		["emerald", Color(0.14, 0.86, 0.46)],
		["amethyst", Color(0.68, 0.34, 0.96)],
		["gold", Color(1.0, 0.80, 0.20)],
		["silver", Color(0.86, 0.91, 0.96)],
		["copper", Color(0.90, 0.48, 0.24)],
	]
	for gd: Array in gem_defs:
		var g_key: String = gd[0]
		var g_col: Color = gd[1]
		var mini_row := HBoxContainer.new()
		mini_row.add_theme_constant_override("separation", 3)
		var dot := ColorRect.new()
		dot.color = g_col
		dot.custom_minimum_size = Vector2(7, 7)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mini_row.add_child(dot)
		var cnt_lbl := Label.new()
		cnt_lbl.text = "0"
		cnt_lbl.add_theme_font_size_override("font_size", 10)
		cnt_lbl.add_theme_color_override("font_color", Color(0.82, 0.86, 0.94, 0.82))
		mini_row.add_child(cnt_lbl)
		_gem_count_labels[g_key] = cnt_lbl
		gem_grid.add_child(mini_row)

	_firework_btn = Button.new()
	_firework_btn.text = "Launch Firework [K]  •  10 ct"
	_firework_btn.disabled = true
	_firework_btn.add_theme_font_size_override("font_size", 10)
	_firework_btn.pressed.connect(func() -> void:
		emit_signal("firework_requested")
	)
	status_box.add_child(_firework_btn)

	# Bottom-left subtle controls hint
	var hint_lbl := Label.new()
	hint_lbl.text = "WASD/L-Stick: Move  |  Space/X (x2): Glide  |  Click/E/O: Sword  |  L1: Sprint  |  R1/R: Rock  |  R3/K: Firework  |  L2/R2: Time  |  T: Torch  |  H: Panel"
	hint_lbl.add_theme_font_size_override("font_size", 11)
	hint_lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98, 0.65))
	hint_lbl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint_lbl.offset_left = 18
	hint_lbl.offset_bottom = -14
	hint_lbl.offset_top = -34
	add_child(hint_lbl)

	# Bottom-right sleek metric speedometer gauge sitting right above the FPS readout
	var speed_panel := PanelContainer.new()
	speed_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	speed_panel.offset_left = -164
	speed_panel.offset_right = -14
	speed_panel.offset_top = -154
	speed_panel.offset_bottom = -28
	speed_panel.add_theme_stylebox_override("panel", _make_glass_style(6))
	add_child(speed_panel)

	_speedometer = SpeedometerGauge.new()
	_speedometer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speedometer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	speed_panel.add_child(_speedometer)

	# Bottom-right minimal FPS counter (stays visible even when panel is hidden)
	_fps_label = Label.new()
	_fps_label.text = "-- FPS"
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_label.add_theme_font_size_override("font_size", 11)
	_fps_label.add_theme_color_override("font_color", Color(0.75, 0.92, 0.80, 0.82))
	_fps_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_fps_label.offset_left = -84
	_fps_label.offset_right = -10
	_fps_label.offset_bottom = -8
	_fps_label.offset_top = -24
	add_child(_fps_label)

	# Right-side collapsible control drawer
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -312
	_panel.offset_right = -18
	_panel.offset_top = 18
	_panel.offset_bottom = -166
	_panel.custom_minimum_size = Vector2(294, 0)
	_panel.add_theme_stylebox_override("panel", _make_glass_style(14))
	add_child(_panel)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(270, 0)
	_panel.add_child(scroll)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 9)
	scroll.add_child(root)

	# --- LIGHTING SECTION ---
	root.add_child(_make_section_header("LIGHTING & TIME OF DAY"))

	_time_slider = HSlider.new()
	_time_slider.min_value = 0.0
	_time_slider.max_value = 24.0
	_time_slider.step = 0.05
	_time_slider.value = 13.0
	_time_slider.value_changed.connect(func(v: float) -> void:
		if not _suppress_time_signal:
			emit_signal("time_slider_changed", v)
	)
	root.add_child(_time_slider)

	var play_row := HBoxContainer.new()
	play_row.add_theme_constant_override("separation", 8)
	root.add_child(play_row)

	_play_button = Button.new()
	_play_button.text = "Pause Cycle"
	_play_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_button.pressed.connect(func() -> void:
		_is_playing = not _is_playing
		_play_button.text = "Pause Cycle" if _is_playing else "Play Cycle"
		emit_signal("play_toggled", _is_playing)
	)
	play_row.add_child(_play_button)

	_cam_button = Button.new()
	_cam_button.text = "Player"
	_cam_button.custom_minimum_size = Vector2(76, 0)
	_cam_button.pressed.connect(func() -> void:
		emit_signal("camera_mode_toggled")
	)
	play_row.add_child(_cam_button)

	var preset_grid := GridContainer.new()
	preset_grid.columns = 3
	preset_grid.add_theme_constant_override("h_separation", 6)
	preset_grid.add_theme_constant_override("v_separation", 6)
	root.add_child(preset_grid)

	var presets := [
		["Blue AM", 5.3],
		["Gold AM", 6.4],
		["Midday", 12.5],
		["Gold PM", 18.2],
		["Blue PM", 19.6],
		["Night", 22.8],
	]
	for p in presets:
		var btn := Button.new()
		btn.text = p[0]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var target_h: float = p[1]
		btn.pressed.connect(func() -> void:
			emit_signal("preset_selected", target_h)
		)
		preset_grid.add_child(btn)

	var invert_y_cb := CheckBox.new()
	invert_y_cb.text = "Invert Controller Y"
	invert_y_cb.button_pressed = true
	invert_y_cb.toggled.connect(func(pressed: bool) -> void:
		emit_signal("invert_y_toggled", pressed)
	)
	root.add_child(invert_y_cb)

	root.add_child(_make_labeled_slider("Cycle Speed", 0.002, 0.5, 0.022, 0.002, func(v: float) -> void:
		emit_signal("day_speed_changed", v)
	))

	root.add_child(HSeparator.new())

	# --- TERRAIN SECTION ---
	root.add_child(_make_section_header("TERRAIN GENERATION"))

	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 6)
	root.add_child(seed_row)

	var seed_lbl := Label.new()
	seed_lbl.text = "Seed"
	seed_lbl.add_theme_font_size_override("font_size", 12)
	seed_row.add_child(seed_lbl)

	_seed_input = SpinBox.new()
	_seed_input.min_value = 1
	_seed_input.max_value = 99999
	_seed_input.value = 42
	_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_row.add_child(_seed_input)

	var rand_btn := Button.new()
	rand_btn.text = "Random"
	rand_btn.pressed.connect(func() -> void:
		_seed_input.value = randi_range(1, 99999)
		_emit_regen()
	)
	seed_row.add_child(rand_btn)

	var height_pair := _make_labeled_slider_ref("Height Scale", 20.0, 420.0, 152.0, 2.0)
	_height_slider = height_pair["slider"]
	root.add_child(height_pair["container"])

	var water_pair := _make_labeled_slider_ref("Water Level", -15.0, 60.0, 4.0, 0.5)
	_water_slider = water_pair["slider"]
	_water_slider.value_changed.connect(func(v: float) -> void:
		emit_signal("water_level_changed", v)
	)
	root.add_child(water_pair["container"])

	var regen_btn := Button.new()
	regen_btn.text = "Regenerate Terrain"
	regen_btn.pressed.connect(_emit_regen)
	root.add_child(regen_btn)

	var menu_btn := Button.new()
	menu_btn.text = "World Setup / Start Menu"
	menu_btn.pressed.connect(func() -> void:
		emit_signal("start_menu_requested")
	)
	root.add_child(menu_btn)

	root.add_child(HSeparator.new())

	# --- ATMOSPHERE & DETAIL SECTION ---
	root.add_child(_make_section_header("WEATHER & ATMOSPHERE"))

	var weather_grid := GridContainer.new()
	weather_grid.columns = 4
	weather_grid.add_theme_constant_override("h_separation", 4)
	weather_grid.add_theme_constant_override("v_separation", 4)
	root.add_child(weather_grid)

	var w_btns := [
		["Auto", -1],
		["Sunny", WeatherSystem.WeatherType.SUNNY],
		["Cloudy", WeatherSystem.WeatherType.OVERCAST],
		["Foggy", WeatherSystem.WeatherType.FOGGY],
		["Rain", WeatherSystem.WeatherType.RAINY],
		["Storm", WeatherSystem.WeatherType.THUNDERSTORM],
		["Snow", WeatherSystem.WeatherType.SNOWY],
		["Blizzard", WeatherSystem.WeatherType.BLIZZARD],
	]
	for wb in w_btns:
		var wbtn := Button.new()
		wbtn.text = wb[0]
		wbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wbtn.add_theme_font_size_override("font_size", 11)
		var wid: int = wb[1]
		wbtn.pressed.connect(func() -> void:
			emit_signal("weather_mode_selected", wid)
		)
		weather_grid.add_child(wbtn)

	root.add_child(_make_labeled_slider("3D Grass Density", 0.0, 1.0, 0.85, 0.05, func(v: float) -> void:
		emit_signal("grass_density_changed", v)
	))
	root.add_child(_make_labeled_slider("Fireflies Glow", 0.0, 2.0, 1.0, 0.05, func(v: float) -> void:
		emit_signal("firefly_intensity_changed", v)
	))
	root.add_child(_make_labeled_slider("Fog Density", 0.0, 2.5, 1.0, 0.05, func(v: float) -> void:
		emit_signal("fog_density_changed", v)
	))
	root.add_child(_make_labeled_slider("Volumetric Light", 0.0, 2.5, 1.0, 0.05, func(v: float) -> void:
		emit_signal("volumetric_beams_changed", v)
	))
	root.add_child(_make_labeled_slider("Low Clouds", 0.0, 2.0, 1.0, 0.05, func(v: float) -> void:
		emit_signal("low_clouds_changed", v)
	))
	root.add_child(_make_labeled_slider("Rainfall", 0.0, 1.0, 0.65, 0.05, func(v: float) -> void:
		emit_signal("rain_intensity_changed", v)
	))
	root.add_child(_make_labeled_slider("Snow Glitter", 0.0, 2.0, 1.0, 0.05, func(v: float) -> void:
		emit_signal("snow_intensity_changed", v)
	))
	root.add_child(_make_labeled_slider("Aurora", 0.0, 2.2, 1.2, 0.05, func(v: float) -> void:
		emit_signal("aurora_intensity_changed", v)
	))
	root.add_child(_make_labeled_slider("Water Waves", 0.02, 0.72, 0.34, 0.02, func(v: float) -> void:
		emit_signal("wave_height_changed", v)
	))
	root.add_child(_make_labeled_slider("Sound Volume", 0.0, 1.0, 0.65, 0.05, func(v: float) -> void:
		emit_signal("volume_changed", v)
	))
	root.add_child(_make_labeled_slider("Music Volume", 0.0, 1.0, 0.60, 0.05, func(v: float) -> void:
		emit_signal("music_volume_changed", v)
	))
	root.add_child(_make_labeled_slider("Music Liveliness", 0.0, 1.5, 0.95, 0.05, func(v: float) -> void:
		emit_signal("music_rock_changed", v)
	))
	_music_label = Label.new()
	_music_label.text = "♪ Morning Path • 98 BPM"
	_music_label.add_theme_font_size_override("font_size", 10)
	_music_label.add_theme_color_override("font_color", Color(0.76, 0.88, 1.0, 0.85))
	root.add_child(_music_label)

	var torch_row := HBoxContainer.new()
	torch_row.add_theme_constant_override("separation", 6)
	root.add_child(torch_row)

	var place_torch_btn := Button.new()
	place_torch_btn.text = "Place Torch (T)"
	place_torch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	place_torch_btn.pressed.connect(func() -> void:
		emit_signal("place_torch_requested")
	)
	torch_row.add_child(place_torch_btn)

	var clear_torch_btn := Button.new()
	clear_torch_btn.text = "Clear"
	clear_torch_btn.pressed.connect(func() -> void:
		emit_signal("clear_torches_requested")
	)
	torch_row.add_child(clear_torch_btn)


func _emit_regen() -> void:
	emit_signal("regenerate_requested", int(_seed_input.value), _height_slider.value, _water_slider.value)


func update_time_display(hour: float, phase_name: String, kelvin: int) -> void:
	var h_int := int(floor(hour)) % 24
	var m_int := int(floor((hour - floor(hour)) * 60.0)) % 60
	_clock_label.text = "%02d:%02d" % [h_int, m_int]
	_phase_label.text = phase_name
	_kelvin_label.text = "%d K color temp" % kelvin

	# Tint phase badge to subtly match temperature feel
	if phase_name.contains("Golden"):
		_phase_label.add_theme_color_override("font_color", Color(1.0, 0.74, 0.42))
	elif phase_name.contains("Blue"):
		_phase_label.add_theme_color_override("font_color", Color(0.58, 0.76, 1.0))
	elif phase_name == "Night":
		_phase_label.add_theme_color_override("font_color", Color(0.68, 0.76, 0.96))
	else:
		_phase_label.add_theme_color_override("font_color", Color(0.95, 0.94, 0.88))

	_suppress_time_signal = true
	_time_slider.value = hour
	_suppress_time_signal = false
	if _sky_clock != null:
		_sky_clock.set_hour(hour)


func update_compass(heading_rad: float, origin_pos: Vector3, torch_pts: Array[Vector3], north_pole_pos: Vector3 = Vector3.ZERO, has_north_pole: bool = false) -> void:
	var targets: Array[Dictionary] = []
	if has_north_pole:
		targets.append({"pos": north_pole_pos, "label": "N-POLE", "color": Color(1.0, 0.90, 0.36)})
	update_compass_targets(heading_rad, origin_pos, torch_pts, targets)


func update_compass_targets(heading_rad: float, origin_pos: Vector3, torch_pts: Array[Vector3], targets: Array[Dictionary]) -> void:
	if _compass != null:
		_compass.update_targets(heading_rad, origin_pos, torch_pts, targets)


func update_mission_display(text: String, col: Color) -> void:
	if _mission_label != null:
		_mission_label.text = text
		_mission_label.add_theme_color_override("font_color", col)


func update_speedometer(speed_ms: float, altitude_m: float, mode_label: String, is_stalling: bool) -> void:
	if _speedometer != null:
		_speedometer.update_state(speed_ms, altitude_m, mode_label, is_stalling)


func add_gem_carats(kind: String, value: int, color: Color) -> void:
	_carats_total += value
	_carats_flash = 1.0
	if _carats_label != null:
		_carats_label.text = "%d" % _carats_total
	if _carats_gem_icon != null:
		_carats_gem_icon.set_tint(color)
	if _gem_counts.has(kind):
		_gem_counts[kind] = int(_gem_counts[kind]) + 1
		var lbl: Label = _gem_count_labels.get(kind)
		if lbl != null:
			lbl.text = "%d" % int(_gem_counts[kind])
			lbl.add_theme_color_override("font_color", color.lerp(Color.WHITE, 0.35))
	_refresh_firework_button()


func _refresh_firework_button() -> void:
	if _firework_btn != null:
		_firework_btn.disabled = _carats_total < 10
		if _carats_total >= 10:
			_firework_btn.add_theme_color_override("font_color", Color(1.0, 0.88, 0.48))
		else:
			_firework_btn.add_theme_color_override("font_color", Color(0.70, 0.74, 0.82, 0.65))


func spend_carats(amount: int) -> bool:
	if _carats_total < amount:
		if _carats_label != null:
			_carats_label.add_theme_color_override("font_color", Color(1.0, 0.48, 0.42))
			_carats_flash = 0.6
		return false
	_carats_total -= amount
	if _carats_label != null:
		_carats_label.text = "%d" % _carats_total
	_carats_flash = 0.85
	_refresh_firework_button()
	return true


func get_collected_mineral_palette() -> Array[Color]:
	var color_map := {
		"ruby": Color(0.95, 0.18, 0.32),
		"emerald": Color(0.14, 0.90, 0.48),
		"amethyst": Color(0.68, 0.34, 1.0),
		"gold": Color(1.0, 0.80, 0.22),
		"silver": Color(0.88, 0.94, 1.0),
		"copper": Color(0.94, 0.48, 0.20),
	}
	var out: Array[Color] = []
	for k: String in _gem_counts.keys():
		if int(_gem_counts[k]) > 0:
			out.append(color_map[k])
	return out


func update_camera_mode_label(mode_name: String) -> void:
	_cam_button.text = mode_name


func set_seed_display(seed_val: int) -> void:
	if _seed_input != null:
		_seed_input.value = seed_val


func set_panel_visible(vis: bool) -> void:
	if _panel != null:
		_panel.visible = vis


func update_music_display(label_text: String) -> void:
	if _music_label != null and _music_label.text != label_text:
		_music_label.text = label_text


func update_weather_display(label_text: String, is_auto: bool = true, wind_label: String = "") -> void:
	if _weather_label == null:
		return
	var extra := ""
	if not wind_label.is_empty():
		var sym := "  •  ⚠ " if (wind_label == "Strong Gusts" or wind_label.contains("Gale")) else "  •  ↗ "
		extra = sym + wind_label
	var tag := " (Auto)" if is_auto else ""
	_weather_label.text = "Weather: %s%s%s" % [label_text, tag, extra]
	if label_text.contains("Thunderstorm") or label_text.contains("Blizzard"):
		_weather_label.add_theme_color_override("font_color", Color(0.74, 0.84, 1.0, 0.98))
	elif label_text.contains("Rain") or label_text.contains("Snow"):
		_weather_label.add_theme_color_override("font_color", Color(0.62, 0.88, 0.98, 0.94))
	elif label_text.contains("Fog"):
		_weather_label.add_theme_color_override("font_color", Color(0.84, 0.89, 0.94, 0.92))
	elif label_text.contains("Clear"):
		_weather_label.add_theme_color_override("font_color", Color(0.98, 0.88, 0.64, 0.92))
	else:
		_weather_label.add_theme_color_override("font_color", Color(0.80, 0.86, 0.94, 0.86))


func _make_glass_style(pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.12, 0.68)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.14)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


func _make_section_header(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(0.95, 0.82, 0.56, 0.90))
	return lbl


func _make_labeled_slider(label_text: String, min_v: float, max_v: float, init_v: float, step_v: float, callback: Callable) -> Control:
	var pair := _make_labeled_slider_ref(label_text, min_v, max_v, init_v, step_v)
	var slider: HSlider = pair["slider"]
	slider.value_changed.connect(callback)
	return pair["container"]


func _make_labeled_slider_ref(label_text: String, min_v: float, max_v: float, init_v: float, step_v: float) -> Dictionary:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)

	var header := HBoxContainer.new()
	box.add_child(header)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(lbl)

	var val_lbl := Label.new()
	var fmt := "%.3f" if step_v < 0.01 else ("%.2f" if step_v < 0.5 else "%.0f")
	val_lbl.text = fmt % init_v
	val_lbl.add_theme_font_size_override("font_size", 11)
	val_lbl.add_theme_color_override("font_color", Color(0.76, 0.82, 0.92))
	header.add_child(val_lbl)

	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.value = init_v
	slider.value_changed.connect(func(v: float) -> void:
		val_lbl.text = fmt % v
	)
	box.add_child(slider)

	return {"container": box, "slider": slider}


# ---------------------------------------------------------------------------
# Visual 24-hour celestial dial (sunrise left, noon top, sunset right, midnight bottom)
# ---------------------------------------------------------------------------
class SkyClockDial extends Control:
	var _hour: float = 12.0

	func set_hour(h: float) -> void:
		var wrapped := fposmod(h, 24.0)
		if absf(wrapped - _hour) > 0.002:
			_hour = wrapped
			queue_redraw()

	func _hour_angle(h: float) -> float:
		return (h / 24.0) * TAU + PI * 0.5

	func _phase_ring_color(h: float) -> Color:
		if h < 4.5 or h >= 21.0:
			return Color(0.24, 0.34, 0.64, 0.92) # Deep starry night
		elif h < 5.75:
			return Color(0.36, 0.56, 0.96, 0.95) # Dawn blue hour
		elif h < 7.6:
			return Color(1.0, 0.68, 0.32, 0.98) # Sunrise golden hour
		elif h < 16.4:
			return Color(0.56, 0.84, 1.0, 0.95) # Bright day sky
		elif h < 18.9:
			return Color(1.0, 0.60, 0.28, 0.98) # Sunset golden hour
		else:
			return Color(0.38, 0.54, 0.92, 0.95) # Dusk blue hour

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 3.0
		var orbit_r := r - 7.5
		var font := ThemeDB.fallback_font

		# Deep sky backdrop split softly into day dome (top) and night dome (bottom)
		draw_circle(c, r - 1.5, Color(0.05, 0.08, 0.14, 0.92))
		var is_day := _hour >= 6.0 and _hour <= 18.0
		var top_col := Color(0.18, 0.34, 0.56, 0.52) if is_day else Color(0.09, 0.14, 0.28, 0.55)
		if (_hour >= 5.2 and _hour <= 7.8) or (_hour >= 16.5 and _hour <= 19.3):
			top_col = Color(0.54, 0.30, 0.16, 0.45)
		draw_arc(c, r * 0.52, PI, TAU, 24, top_col, r * 0.72)

		# 24-segment celestial gradient ring around the edge
		for i in range(24):
			var a0 := _hour_angle(float(i))
			var a1 := _hour_angle(float(i + 1))
			draw_arc(c, r - 1.8, a0, a1, 4, _phase_ring_color(float(i) + 0.5), 3.0, true)

		# Subtle horizon line separating day arc (upper) from night arc (lower)
		draw_line(Vector2(c.x - r + 5.0, c.y), Vector2(c.x + r - 5.0, c.y), Color(1.0, 1.0, 1.0, 0.24), 1.0)

		# 24 hour tick marks (major ticks every 6h)
		for h in range(24):
			var a := _hour_angle(float(h))
			var dir := Vector2(cos(a), sin(a))
			var major := (h % 6 == 0)
			var mid := (h % 3 == 0)
			var inner := r - (7.2 if major else (5.2 if mid else 4.0))
			var col := Color(1.0, 1.0, 1.0, 0.80 if major else (0.42 if mid else 0.22))
			draw_line(c + dir * inner, c + dir * (r - 3.0), col, 1.4 if major else 1.0)

		# Tiny 24h cardinal labels (12 top, 18 right, 00 bottom, 06 left)
		var labels := [[12, "12", Vector2(0, -orbit_r + 8.5)], [0, "00", Vector2(0, orbit_r - 2.0)], [6, "06", Vector2(-orbit_r + 6.5, 3.0)], [18, "18", Vector2(orbit_r - 6.5, 3.0)]]
		for item: Array in labels:
			var txt: String = item[1]
			var off: Vector2 = item[2]
			var ts := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 8)
			draw_string(font, c + off - Vector2(ts.x * 0.5, 0.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.84, 0.88, 0.96, 0.72))

		# Orbiting Sun & Moon discs
		var sun_a := _hour_angle(_hour)
		var moon_a := sun_a + PI
		var sun_pos := c + Vector2(cos(sun_a), sin(sun_a)) * (orbit_r - 3.5)
		var moon_pos := c + Vector2(cos(moon_a), sin(moon_a)) * (orbit_r - 3.5)

		# Hand pointing toward the active time on the 24-hour ring
		var hand_col := _phase_ring_color(_hour)
		draw_line(c, sun_pos, Color(hand_col.r, hand_col.g, hand_col.b, 0.82), 1.6, true)

		# Moon (soft silvery crescent)
		var moon_alpha := 0.95 if not is_day else 0.35
		draw_circle(moon_pos, 4.0, Color(0.76, 0.86, 1.0, moon_alpha))
		draw_circle(moon_pos + Vector2(1.6, -1.0), 3.3, Color(0.06, 0.09, 0.16, moon_alpha))

		# Sun (warm glowing core + soft halo)
		var sun_alpha := 1.0 if is_day else 0.38
		draw_circle(sun_pos, 6.2, Color(1.0, 0.78, 0.32, 0.28 * sun_alpha))
		draw_circle(sun_pos, 3.8, Color(1.0, 0.90, 0.52, sun_alpha))

		# Center pivot pin
		draw_circle(c, 2.2, Color(0.98, 0.97, 0.94, 0.95))


# ---------------------------------------------------------------------------
# Top-center horizontal compass tape with landmarks (North Pole & placed torches)
# ---------------------------------------------------------------------------
class CompassBar extends Control:
	var _heading: float = 0.0
	var _origin: Vector3 = Vector3.ZERO
	var _torches: Array[Vector3] = []
	var _targets: Array[Dictionary] = []

	func update_targets(heading_rad: float, origin_pos: Vector3, torch_pts: Array[Vector3], targets: Array[Dictionary]) -> void:
		_heading = heading_rad
		_origin = origin_pos
		_torches = torch_pts
		_targets = targets
		queue_redraw()

	func _cardinal_name(deg: int) -> String:
		var idx := int(round(float(deg) / 45.0)) % 8
		var names := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
		return names[idx]

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var cx := w * 0.5
		var half_fov := deg_to_rad(92.0)
		var px_per_rad := (w * 0.46) / half_fov
		var font := ThemeDB.fallback_font

		# Subtle base rail
		draw_line(Vector2(14.0, 22.0), Vector2(w - 14.0, 22.0), Color(1.0, 1.0, 1.0, 0.14), 1.0)

		# Degree ticks every 15°, labels at N/NE/E/SE/S/SW/W/NW
		var card_map := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
		for deg in range(0, 360, 15):
			var a := deg_to_rad(float(deg))
			var diff := wrapf(a - _heading, -PI, PI)
			if absf(diff) > half_fov:
				continue
			var x := cx + diff * px_per_rad
			var edge_fade := 1.0 - smoothstep(0.68, 1.0, absf(diff) / half_fov)
			if card_map.has(deg):
				var lbl: String = card_map[deg]
				var is_n := (deg == 0)
				var is_card := (deg % 90 == 0)
				var tick_col := Color(1.0, 0.54, 0.40, 0.95 * edge_fade) if is_n else Color(0.94, 0.96, 1.0, (0.85 if is_card else 0.55) * edge_fade)
				draw_line(Vector2(x, 19.0), Vector2(x, 26.0 if is_card else 24.0), tick_col, 1.8 if is_card else 1.2)
				var fsize := 13 if is_card else 10
				var ts := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
				draw_string(font, Vector2(x - ts.x * 0.5, 16.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, tick_col)
			else:
				var tick_h := 4.5 if (deg % 30 == 0) else 2.5
				draw_line(Vector2(x, 22.0 - tick_h * 0.5), Vector2(x, 22.0 + tick_h * 0.5), Color(0.86, 0.90, 0.98, 0.34 * edge_fade), 1.0)

		# Landmark pips: Placed torches (cozy golden circles)
		for tp: Vector3 in _torches:
			var to_t := Vector2(tp.x - _origin.x, tp.z - _origin.z)
			if to_t.length_squared() < 2.0:
				continue
			var ta := atan2(to_t.x, -to_t.y)
			var diff := wrapf(ta - _heading, -PI, PI)
			if absf(diff) > half_fov:
				continue
			var x := cx + diff * px_per_rad
			var ef := 1.0 - smoothstep(0.72, 1.0, absf(diff) / half_fov)
			draw_circle(Vector2(x, 28.5), 3.0, Color(1.0, 0.80, 0.30, 0.95 * ef))

		# Landmark pips: Dynamic goal markers (North Pole Tree or remaining gift delivery stops!)
		var target_txt := ""
		var nearest_dist := 999999.0
		var nearest_lbl := ""
		for tgt: Dictionary in _targets:
			var tpos: Vector3 = tgt["pos"]
			var tcol: Color = tgt["color"]
			var tlbl: String = str(tgt["label"])
			var to_t := Vector2(tpos.x - _origin.x, tpos.z - _origin.z)
			var td := to_t.length()
			if td < nearest_dist:
				nearest_dist = td
				nearest_lbl = tlbl
			var ta := atan2(to_t.x, -to_t.y)
			var t_diff := clampf(wrapf(ta - _heading, -PI, PI), -half_fov * 0.92, half_fov * 0.92)
			var tx := cx + t_diff * px_per_rad
			var pts := PackedVector2Array([Vector2(tx, 22.0), Vector2(tx + 5.2, 28.0), Vector2(tx, 34.0), Vector2(tx - 5.2, 28.0)])
			draw_colored_polygon(pts, tcol)
			draw_circle(Vector2(tx, 28.0), 2.1, Color(1.0, 0.96, 0.86, 0.96))
		if not nearest_lbl.is_empty():
			target_txt = "  •  %s %dm" % [nearest_lbl, int(round(nearest_dist))]

		# Center hairline indicator triangle
		var caret := PackedVector2Array([Vector2(cx, 22.0), Vector2(cx - 4.0, 14.0), Vector2(cx + 4.0, 14.0)])
		draw_colored_polygon(caret, Color(0.98, 0.86, 0.56, 0.92))

		# Compact numeric degree heading + nearest mission target distance below the tape
		var heading_deg := int(round(fposmod(rad_to_deg(_heading), 360.0))) % 360
		var h_txt := "%03d° %s%s" % [heading_deg, _cardinal_name(heading_deg), target_txt]
		var hs := font.get_string_size(h_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 10)
		draw_string(font, Vector2(cx - hs.x * 0.5, h - 3.0), h_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.92, 0.94, 0.98, 0.86))


# ---------------------------------------------------------------------------
# Bottom-right metric radial speedometer (km/h, m/s, mode badge & altitude)
# ---------------------------------------------------------------------------
class SpeedometerGauge extends Control:
	var _speed_ms: float = 0.0
	var _alt_m: float = 0.0
	var _mode: String = "WALK"
	var _stalling: bool = false
	var _pulse_t: float = 0.0

	func update_state(speed_ms: float, altitude_m: float, mode_label: String, is_stalling: bool) -> void:
		_speed_ms = lerpf(_speed_ms, maxf(speed_ms, 0.0), 0.28)
		_alt_m = altitude_m
		_mode = mode_label
		_stalling = is_stalling
		queue_redraw()

	func _process(delta: float) -> void:
		if _stalling:
			_pulse_t += delta * 10.0
			queue_redraw()

	func _speed_color(kmh: float) -> Color:
		if _stalling:
			return Color(1.0, 0.36, 0.30, 0.98)
		if kmh < 26.0:
			return Color(0.56, 0.90, 0.98, 0.95)
		elif kmh < 50.0:
			return Color(0.46, 0.94, 0.68, 0.95)
		elif kmh < 78.0:
			return Color(0.98, 0.82, 0.36, 0.96)
		else:
			return Color(1.0, 0.46, 0.28, 0.98)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var c := Vector2(w * 0.5, h * 0.58)
		var r := minf(w * 0.42, h * 0.52)
		var max_kmh := 120.0
		var kmh := _speed_ms * 3.6
		var frac := clampf(kmh / max_kmh, 0.0, 1.0)
		var start_a := deg_to_rad(145.0)
		var end_a := deg_to_rad(395.0) # 250° sweep across the top
		var sweep := end_a - start_a
		var cur_a := start_a + sweep * frac
		var accent := _speed_color(kmh)
		var font := ThemeDB.fallback_font

		# Track background arc
		draw_arc(c, r, start_a, end_a, 42, Color(1.0, 1.0, 1.0, 0.14), 6.0, true)

		# Subtle scale ticks (every 20 km/h)
		for i in range(7):
			var tf := float(i) / 6.0
			var ta := start_a + sweep * tf
			var dir := Vector2(cos(ta), sin(ta))
			var major := (i % 2 == 0)
			draw_line(c + dir * (r - (9.5 if major else 7.0)), c + dir * (r - 3.5), Color(1.0, 1.0, 1.0, 0.55 if major else 0.28), 1.3 if major else 1.0)

		# Active colored speed arc + glowing indicator tip dot
		if frac > 0.005:
			draw_arc(c, r, start_a, cur_a, 42, Color(accent.r, accent.g, accent.b, 0.22), 11.0, true)
			draw_arc(c, r, start_a, cur_a, 42, accent, 6.0, true)
		var tip := c + Vector2(cos(cur_a), sin(cur_a)) * r
		draw_circle(tip, 4.2, Color(1.0, 1.0, 1.0, 0.96))

		# Primary bold metric readout (km/h)
		var kmh_txt := "%d" % int(round(kmh))
		var ks := font.get_string_size(kmh_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 26)
		draw_string(font, Vector2(c.x - ks.x * 0.5, c.y + 4.0), kmh_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.98, 0.98, 1.0, 0.98))

		var unit_txt := "km/h"
		var us := font.get_string_size(unit_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 10)
		draw_string(font, Vector2(c.x - us.x * 0.5, c.y + 17.0), unit_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.76, 0.84, 0.94, 0.82))

		# Sub-readout: m/s + altitude above water
		var sub_txt := "%.1f m/s  •  ALT %dm" % [_speed_ms, int(round(_alt_m))]
		var ss := font.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 9)
		draw_string(font, Vector2(c.x - ss.x * 0.5, h - 5.0), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.74, 0.82, 0.92, 0.78))

		# Mode pill at bottom center of arc (flashes red on stall!)
		var mode_txt := "STALL" if _stalling else _mode
		var mode_col := Color(1.0, 0.36, 0.30, 0.65 + 0.35 * sin(_pulse_t)) if _stalling else accent
		var ms := font.get_string_size(mode_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 10)
		draw_string(font, Vector2(c.x - ms.x * 0.5, c.y + 30.0), mode_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, mode_col)


# ---------------------------------------------------------------------------
# Crisp glowing faceted diamond icon for the Carats gemstone pouch
# ---------------------------------------------------------------------------
class GemIcon extends Control:
	var _tint: Color = Color(0.95, 0.80, 0.46)
	var _flash: float = 0.0

	func set_tint(col: Color) -> void:
		_tint = col
		queue_redraw()

	func set_flash(f: float) -> void:
		_flash = clampf(f, 0.0, 1.0)
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var s := minf(size.x, size.y) * 0.44 * (1.0 + _flash * 0.24)
		if _flash > 0.02:
			draw_circle(c, s * 1.45, Color(_tint.r, _tint.g, _tint.b, _flash * 0.35))
		var top := c + Vector2(0.0, -s)
		var bot := c + Vector2(0.0, s)
		var lft := c + Vector2(-s * 0.78, -s * 0.1)
		var rgt := c + Vector2(s * 0.78, -s * 0.1)
		var body := PackedVector2Array([top, rgt, bot, lft])
		draw_colored_polygon(body, _tint)
		var facet := PackedVector2Array([top, rgt, c + Vector2(0.0, s * 0.1)])
		draw_colored_polygon(facet, _tint.lerp(Color.WHITE, 0.48))
		var shine := PackedVector2Array([top, c + Vector2(0.0, s * 0.1), lft])
		draw_colored_polygon(shine, _tint.lerp(Color.WHITE, 0.22))
