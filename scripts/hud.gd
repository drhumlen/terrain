class_name TerrainHUD
extends CanvasLayer

signal time_slider_changed(hour: float)
signal preset_selected(hour: float)
signal play_toggled(playing: bool)
signal day_speed_changed(speed: float)
signal regenerate_requested(seed_val: int, height_scale: float, water_level: float)
signal water_level_changed(level: float)
signal grass_density_changed(density: float)
signal firefly_intensity_changed(intensity: float)
signal fog_density_changed(multiplier: float)
signal volumetric_beams_changed(multiplier: float)
signal low_clouds_changed(multiplier: float)
signal rain_intensity_changed(intensity: float)
signal snow_intensity_changed(intensity: float)
signal aurora_intensity_changed(intensity: float)
signal wave_height_changed(height: float)
signal volume_changed(val: float)
signal camera_mode_toggled()
signal invert_y_toggled(inverted: bool)
signal place_torch_requested()
signal clear_torches_requested()

var _panel: PanelContainer
var _phase_label: Label
var _clock_label: Label
var _kelvin_label: Label
var _time_slider: HSlider
var _play_button: Button
var _seed_input: SpinBox
var _height_slider: HSlider
var _water_slider: HSlider
var _cam_button: Button
var _pad_label: Label
var _weather_label: Label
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
	status_box.add_child(top_row)

	_clock_label = Label.new()
	_clock_label.text = "18:12"
	_clock_label.add_theme_font_size_override("font_size", 24)
	_clock_label.add_theme_color_override("font_color", Color(0.98, 0.97, 0.94))
	top_row.add_child(_clock_label)

	var info_col := VBoxContainer.new()
	info_col.add_theme_constant_override("separation", 0)
	top_row.add_child(info_col)

	_phase_label = Label.new()
	_phase_label.text = "Golden Hour (Sunset)"
	_phase_label.add_theme_font_size_override("font_size", 13)
	_phase_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.56))
	info_col.add_child(_phase_label)

	_kelvin_label = Label.new()
	_kelvin_label.text = "2450 K color temp"
	_kelvin_label.add_theme_font_size_override("font_size", 11)
	_kelvin_label.add_theme_color_override("font_color", Color(0.74, 0.80, 0.90, 0.88))
	info_col.add_child(_kelvin_label)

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

	# Bottom-left subtle controls hint
	var hint_lbl := Label.new()
	hint_lbl.text = "WASD/L-Stick: Move  |  Space/A (x2): Glide  |  Click/E/B: Sword  |  L2/R2: Time  |  R/R3: Rock  |  T/D-Right: Torch  |  H: Panel"
	hint_lbl.add_theme_font_size_override("font_size", 11)
	hint_lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98, 0.65))
	hint_lbl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint_lbl.offset_left = 18
	hint_lbl.offset_bottom = -14
	hint_lbl.offset_top = -34
	add_child(hint_lbl)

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
	_panel.offset_left = -312
	_panel.offset_right = -18
	_panel.offset_top = 18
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
	_time_slider.value = 18.2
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

	var height_pair := _make_labeled_slider_ref("Height Scale", 35.0, 150.0, 92.0, 1.0)
	_height_slider = height_pair["slider"]
	root.add_child(height_pair["container"])

	var water_pair := _make_labeled_slider_ref("Water Level", -5.0, 22.0, 4.0, 0.2)
	_water_slider = water_pair["slider"]
	_water_slider.value_changed.connect(func(v: float) -> void:
		emit_signal("water_level_changed", v)
	)
	root.add_child(water_pair["container"])

	var regen_btn := Button.new()
	regen_btn.text = "Regenerate Terrain"
	regen_btn.pressed.connect(_emit_regen)
	root.add_child(regen_btn)

	root.add_child(HSeparator.new())

	# --- ATMOSPHERE & DETAIL SECTION ---
	root.add_child(_make_section_header("ATMOSPHERE & NATURE"))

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


func update_camera_mode_label(mode_name: String) -> void:
	_cam_button.text = mode_name


func set_seed_display(seed_val: int) -> void:
	if _seed_input != null:
		_seed_input.value = seed_val


func update_weather_display(label_text: String, cloud_count: int, active_precip: int, wind_label: String = "") -> void:
	if _weather_label == null:
		return
	var extra := ""
	if not wind_label.is_empty():
		var sym := "  •  ⚠ " if wind_label == "Strong Gusts" else "  •  ↑ "
		extra = sym + wind_label
	_weather_label.text = "Weather: %s  (%d clouds, %d raining)%s" % [label_text, cloud_count, active_precip, extra]
	if label_text.contains("Storm") or label_text.contains("Snowstorm"):
		_weather_label.add_theme_color_override("font_color", Color(0.74, 0.84, 1.0, 0.96))
	elif label_text.contains("Rain") or label_text.contains("Snow"):
		_weather_label.add_theme_color_override("font_color", Color(0.62, 0.88, 0.98, 0.94))
	elif label_text.contains("Evaporating"):
		_weather_label.add_theme_color_override("font_color", Color(0.98, 0.88, 0.64, 0.92))
	else:
		_weather_label.add_theme_color_override("font_color", Color(0.80, 0.86, 0.94, 0.82))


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
