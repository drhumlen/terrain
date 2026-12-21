class_name StartMenu
extends CanvasLayer

signal start_journey(config: Dictionary)
signal preview_world(config: Dictionary)
signal music_config_changed(music_cfg: Dictionary)
signal visual_style_changed(style_cfg: Dictionary)

const SIZE_PRESETS: Array[Dictionary] = [
	{"name": "Compact", "width": 340.0, "length": 1400.0},
	{"name": "Standard", "width": 460.0, "length": 2400.0},
	{"name": "Expedition", "width": 580.0, "length": 3600.0},
	{"name": "Epic", "width": 720.0, "length": 4800.0},
]

const MUSIC_PRESETS: Array[Dictionary] = [
	{"name": "Cozy", "mix_cute": 1.25, "mix_rock": 0.0, "mix_gothic": 0.0, "mix_metal": 0.0, "mix_holiday": 1.0, "max_bpm": 110.0},
	{"name": "Cozy Rock", "mix_cute": 1.0, "mix_rock": 0.75, "mix_gothic": 0.0, "mix_metal": 0.0, "mix_holiday": 1.0, "max_bpm": 122.0},
	{"name": "Castlevania", "mix_cute": 0.25, "mix_rock": 1.0, "mix_gothic": 1.35, "mix_metal": 0.95, "mix_holiday": 0.35, "max_bpm": 146.0},
	{"name": "Holiday Metal", "mix_cute": 0.45, "mix_rock": 1.15, "mix_gothic": 0.85, "mix_metal": 1.30, "mix_holiday": 1.35, "max_bpm": 152.0},
]

const STYLE_MODES: Array[String] = [
	"Natural",
	"Cel Shaded",
	"Pixel Art",
	"CRT Retro",
	"Watercolor",
	"Ink Noir",
]

var _panel: PanelContainer
var _dim_bg: ColorRect
var _seed_input: SpinBox
var _width_slider: HSlider
var _length_slider: HSlider
var _height_slider: HSlider
var _water_slider: HSlider
var _rugged_slider: HSlider
var _snow_slider: HSlider
var _trees_slider: HSlider
var _xmas_slider: HSlider
var _water_feat_slider: HSlider
var _hour_slider: HSlider
var _summary_label: Label
var _mcute_slider: HSlider
var _mrock_slider: HSlider
var _mgoth_slider: HSlider
var _mmetal_slider: HSlider
var _mhol_slider: HSlider
var _mbpm_slider: HSlider
var _suppress_music_sig: bool = false
var _style_mode: int = 0
var _px_scale_slider: HSlider
var _fx_str_slider: HSlider
var _suppress_style_sig: bool = false
var _is_open: bool = true


func _ready() -> void:
	layer = 20
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_ENTER or kc == KEY_KP_ENTER:
			_on_start_pressed()


func is_open() -> bool:
	return _is_open


func show_menu(current_cfg: Dictionary = {}) -> void:
	if not current_cfg.is_empty():
		apply_config(current_cfg)
	_is_open = true
	visible = true


func hide_menu() -> void:
	_is_open = false
	visible = false


func get_config() -> Dictionary:
	return {
		"seed": int(_seed_input.value),
		"world_width": _width_slider.value,
		"world_length": _length_slider.value,
		"height_scale": _height_slider.value,
		"water_level": _water_slider.value,
		"ruggedness": _rugged_slider.value,
		"snow_bias": _snow_slider.value,
		"tree_density": _trees_slider.value,
		"christmas_spirit": _xmas_slider.value,
		"water_features": _water_feat_slider.value,
		"start_hour": _hour_slider.value,
	}


func apply_config(cfg: Dictionary) -> void:
	if cfg.has("seed"):
		_seed_input.value = float(cfg["seed"])
	if cfg.has("world_width"):
		_width_slider.value = float(cfg["world_width"])
	if cfg.has("world_length"):
		_length_slider.value = float(cfg["world_length"])
	if cfg.has("height_scale"):
		_height_slider.value = float(cfg["height_scale"])
	if cfg.has("water_level"):
		_water_slider.value = float(cfg["water_level"])
	if cfg.has("ruggedness"):
		_rugged_slider.value = float(cfg["ruggedness"])
	if cfg.has("snow_bias"):
		_snow_slider.value = float(cfg["snow_bias"])
	if cfg.has("tree_density"):
		_trees_slider.value = float(cfg["tree_density"])
	if cfg.has("christmas_spirit"):
		_xmas_slider.value = float(cfg["christmas_spirit"])
	if cfg.has("water_features"):
		_water_feat_slider.value = float(cfg["water_features"])
	if cfg.has("start_hour"):
		_hour_slider.value = float(cfg["start_hour"])
	_suppress_music_sig = true
	if cfg.has("mix_cute"):
		_mcute_slider.value = float(cfg["mix_cute"])
	if cfg.has("mix_rock"):
		_mrock_slider.value = float(cfg["mix_rock"])
	if cfg.has("mix_gothic"):
		_mgoth_slider.value = float(cfg["mix_gothic"])
	if cfg.has("mix_metal"):
		_mmetal_slider.value = float(cfg["mix_metal"])
	if cfg.has("mix_holiday"):
		_mhol_slider.value = float(cfg["mix_holiday"])
	if cfg.has("max_bpm"):
		_mbpm_slider.value = float(cfg["max_bpm"])
	_suppress_music_sig = false
	_suppress_style_sig = true
	if cfg.has("style_mode"):
		_style_mode = clampi(int(cfg["style_mode"]), 0, STYLE_MODES.size() - 1)
	if cfg.has("pixel_scale"):
		_px_scale_slider.value = float(cfg["pixel_scale"])
	if cfg.has("effect_strength"):
		_fx_str_slider.value = float(cfg["effect_strength"])
	_suppress_style_sig = false
	_update_summary()


func get_visual_style_config() -> Dictionary:
	return {
		"style_mode": _style_mode,
		"pixel_scale": _px_scale_slider.value,
		"effect_strength": _fx_str_slider.value,
	}


func _emit_style_cfg() -> void:
	if not _suppress_style_sig:
		emit_signal("visual_style_changed", get_visual_style_config())


func get_music_config() -> Dictionary:
	return {
		"mix_cute": _mcute_slider.value,
		"mix_rock": _mrock_slider.value,
		"mix_gothic": _mgoth_slider.value,
		"mix_metal": _mmetal_slider.value,
		"mix_holiday": _mhol_slider.value,
		"max_bpm": _mbpm_slider.value,
	}


func _emit_music_cfg() -> void:
	if not _suppress_music_sig:
		emit_signal("music_config_changed", get_music_config())


func _build_ui() -> void:
	_dim_bg = ColorRect.new()
	_dim_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim_bg.color = Color(0.03, 0.05, 0.09, 0.34)
	add_child(_dim_bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(680, 0)
	_panel.add_theme_stylebox_override("panel", _make_card_style())
	center.add_child(_panel)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var max_h := 720.0
	if get_viewport() != null:
		max_h = clampf(get_viewport().get_visible_rect().size.y - 72.0, 460.0, 740.0)
	scroll.custom_minimum_size = Vector2(640, max_h)
	_panel.add_child(scroll)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 8)
	scroll.add_child(root)

	# Title header
	var title := Label.new()
	title.text = "TERRAINVIZ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.56))
	root.add_child(title)

	var sub := Label.new()
	sub.text = "Configure your world and begin the journey to the North Pole"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.80, 0.88, 0.98, 0.88))
	root.add_child(sub)

	root.add_child(HSeparator.new())

	# Seed row
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 8)
	root.add_child(seed_row)

	var seed_lbl := Label.new()
	seed_lbl.text = "World Seed"
	seed_lbl.add_theme_font_size_override("font_size", 13)
	seed_row.add_child(seed_lbl)

	_seed_input = SpinBox.new()
	_seed_input.min_value = 1
	_seed_input.max_value = 99999
	_seed_input.value = 42
	_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_row.add_child(_seed_input)

	var rand_btn := Button.new()
	rand_btn.text = "Random Seed"
	rand_btn.pressed.connect(func() -> void:
		_seed_input.value = randi_range(1, 99999)
	)
	seed_row.add_child(rand_btn)

	# World Size preset pills
	var size_hdr := Label.new()
	size_hdr.text = "WORLD SIZE PRESET"
	size_hdr.add_theme_font_size_override("font_size", 10)
	size_hdr.add_theme_color_override("font_color", Color(0.96, 0.82, 0.52, 0.92))
	root.add_child(size_hdr)

	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 8)
	root.add_child(preset_row)

	for pr: Dictionary in SIZE_PRESETS:
		var btn := Button.new()
		btn.text = "%s\n%dx%dm" % [str(pr["name"]), int(pr["width"]), int(pr["length"])]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pw := float(pr["width"])
		var pl := float(pr["length"])
		btn.pressed.connect(func() -> void:
			_width_slider.value = pw
			_length_slider.value = pl
			_update_summary()
		)
		preset_row.add_child(btn)

	# Two-column sleek parameter grid
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	root.add_child(cols)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 8)
	cols.add_child(left_col)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 8)
	cols.add_child(right_col)

	var w_pair := _make_slider_row("World Width (m)", 300.0, 820.0, 460.0, 20.0, "%.0f m")
	_width_slider = w_pair["slider"]
	_width_slider.value_changed.connect(func(_v: float) -> void: _update_summary())
	left_col.add_child(w_pair["box"])

	var l_pair := _make_slider_row("Corridor Length (m)", 1200.0, 5200.0, 2400.0, 200.0, "%.0f m")
	_length_slider = l_pair["slider"]
	_length_slider.value_changed.connect(func(_v: float) -> void: _update_summary())
	left_col.add_child(l_pair["box"])

	var h_pair := _make_slider_row("Height Scale (m)", 65.0, 240.0, 152.0, 4.0, "%.0f m")
	_height_slider = h_pair["slider"]
	left_col.add_child(h_pair["box"])

	var wl_pair := _make_slider_row("Water Level (m)", -4.0, 22.0, 4.0, 0.5, "%.1f m")
	_water_slider = wl_pair["slider"]
	left_col.add_child(wl_pair["box"])

	var hr_pair := _make_slider_row("Start Time", 0.0, 24.0, 12.0, 0.25, "%.2fh")
	_hour_slider = hr_pair["slider"]
	left_col.add_child(hr_pair["box"])

	var rug_pair := _make_slider_row("Mountain Ruggedness", 0.4, 1.8, 1.0, 0.05, "%.2fx")
	_rugged_slider = rug_pair["slider"]
	right_col.add_child(rug_pair["box"])

	var snow_pair := _make_slider_row("Snow Coverage", -0.25, 0.40, 0.0, 0.02, "%+.2f")
	_snow_slider = snow_pair["slider"]
	right_col.add_child(snow_pair["box"])

	var tr_pair := _make_slider_row("Forest Density", 0.25, 1.8, 1.0, 0.05, "%.2fx")
	_trees_slider = tr_pair["slider"]
	right_col.add_child(tr_pair["box"])

	var xm_pair := _make_slider_row("Christmas Spirit", 0.0, 1.8, 1.0, 0.05, "%.2fx")
	_xmas_slider = xm_pair["slider"]
	right_col.add_child(xm_pair["box"])

	var wf_pair := _make_slider_row("Ponds & Rivers", 0.2, 2.0, 1.0, 0.1, "%.1fx")
	_water_feat_slider = wf_pair["slider"]
	right_col.add_child(wf_pair["box"])

	# Quick Start Time pills
	var time_row := HBoxContainer.new()
	time_row.add_theme_constant_override("separation", 6)
	root.add_child(time_row)
	for tp: Array in [["Dawn", 6.2], ["Noon", 12.0], ["Sunset", 18.2], ["Aurora", 22.8]]:
		var tb := Button.new()
		tb.text = str(tp[0])
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var th: float = float(tp[1])
		tb.pressed.connect(func() -> void:
			_hour_slider.value = th
		)
		time_row.add_child(tb)

	_summary_label = Label.new()
	_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_label.add_theme_font_size_override("font_size", 11)
	_summary_label.add_theme_color_override("font_color", Color(0.76, 0.88, 1.0, 0.85))
	root.add_child(_summary_label)
	_update_summary()

	# --- LIVE SOUNDTRACK MIXER ---
	root.add_child(HSeparator.new())
	var m_hdr := Label.new()
	m_hdr.text = "SOUNDTRACK MIXER  (live preview)"
	m_hdr.add_theme_font_size_override("font_size", 10)
	m_hdr.add_theme_color_override("font_color", Color(0.96, 0.82, 0.52, 0.92))
	root.add_child(m_hdr)

	var mp_row := HBoxContainer.new()
	mp_row.add_theme_constant_override("separation", 6)
	root.add_child(mp_row)
	for mp: Dictionary in MUSIC_PRESETS:
		var mb := Button.new()
		mb.text = str(mp["name"])
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var preset_ref := mp
		mb.pressed.connect(func() -> void:
			_suppress_music_sig = true
			_mcute_slider.value = float(preset_ref["mix_cute"])
			_mrock_slider.value = float(preset_ref["mix_rock"])
			_mgoth_slider.value = float(preset_ref["mix_gothic"])
			_mmetal_slider.value = float(preset_ref["mix_metal"])
			_mhol_slider.value = float(preset_ref["mix_holiday"])
			_mbpm_slider.value = float(preset_ref["max_bpm"])
			_suppress_music_sig = false
			_emit_music_cfg()
		)
		mp_row.add_child(mb)

	var mcols := HBoxContainer.new()
	mcols.add_theme_constant_override("separation", 18)
	root.add_child(mcols)
	var mleft := VBoxContainer.new()
	mleft.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mleft.add_theme_constant_override("separation", 6)
	mcols.add_child(mleft)
	var mright := VBoxContainer.new()
	mright.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mright.add_theme_constant_override("separation", 6)
	mcols.add_child(mright)

	var c_p := _make_slider_row("Cute / Cozy", 0.0, 1.5, 1.0, 0.05, "%.2fx")
	_mcute_slider = c_p["slider"]; _mcute_slider.value_changed.connect(func(_v: float) -> void: _emit_music_cfg()); mleft.add_child(c_p["box"])

	var rk_p := _make_slider_row("Rock Groove", 0.0, 1.5, 0.75, 0.05, "%.2fx")
	_mrock_slider = rk_p["slider"]; _mrock_slider.value_changed.connect(func(_v: float) -> void: _emit_music_cfg()); mleft.add_child(rk_p["box"])

	var gt_p := _make_slider_row("Gothic / Castlevania", 0.0, 1.5, 0.0, 0.05, "%.2fx")
	_mgoth_slider = gt_p["slider"]; _mgoth_slider.value_changed.connect(func(_v: float) -> void: _emit_music_cfg()); mleft.add_child(gt_p["box"])

	var mt_p := _make_slider_row("Metal Drive", 0.0, 1.5, 0.0, 0.05, "%.2fx")
	_mmetal_slider = mt_p["slider"]; _mmetal_slider.value_changed.connect(func(_v: float) -> void: _emit_music_cfg()); mright.add_child(mt_p["box"])

	var hl_p := _make_slider_row("Holiday Sparkle", 0.0, 1.5, 1.0, 0.05, "%.2fx")
	_mhol_slider = hl_p["slider"]; _mhol_slider.value_changed.connect(func(_v: float) -> void: _emit_music_cfg()); mright.add_child(hl_p["box"])

	var bp_p := _make_slider_row("Max Tempo", 100.0, 165.0, 122.0, 2.0, "%.0f BPM")
	_mbpm_slider = bp_p["slider"]; _mbpm_slider.value_changed.connect(func(_v: float) -> void: _emit_music_cfg()); mright.add_child(bp_p["box"])

	# --- LIVE VISUAL / SHADER STYLE ---
	root.add_child(HSeparator.new())
	var v_hdr := Label.new()
	v_hdr.text = "VISUAL SHADER STYLE  (live preview)"
	v_hdr.add_theme_font_size_override("font_size", 10)
	v_hdr.add_theme_color_override("font_color", Color(0.96, 0.82, 0.52, 0.92))
	root.add_child(v_hdr)

	var st_grid := GridContainer.new()
	st_grid.columns = 3
	st_grid.add_theme_constant_override("h_separation", 6)
	st_grid.add_theme_constant_override("v_separation", 6)
	root.add_child(st_grid)
	for si in range(STYLE_MODES.size()):
		var sb := Button.new()
		sb.text = STYLE_MODES[si]
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var mode_idx := si
		sb.pressed.connect(func() -> void:
			_style_mode = mode_idx
			_emit_style_cfg()
		)
		st_grid.add_child(sb)

	var scols := HBoxContainer.new()
	scols.add_theme_constant_override("separation", 18)
	root.add_child(scols)
	var px_p := _make_slider_row("Pixel / Brush Scale", 1.0, 6.0, 2.5, 0.25, "%.2fx")
	_px_scale_slider = px_p["slider"]
	_px_scale_slider.value_changed.connect(func(_v: float) -> void: _emit_style_cfg())
	px_p["box"].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scols.add_child(px_p["box"])

	var fx_p := _make_slider_row("Scanlines / Outline", 0.0, 1.0, 0.45, 0.05, "%.2f")
	_fx_str_slider = fx_p["slider"]
	_fx_str_slider.value_changed.connect(func(_v: float) -> void: _emit_style_cfg())
	fx_p["box"].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scols.add_child(fx_p["box"])

	# Action buttons
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	root.add_child(btn_row)

	var preview_btn := Button.new()
	preview_btn.text = "Preview Live"
	preview_btn.custom_minimum_size = Vector2(140, 42)
	preview_btn.pressed.connect(func() -> void:
		emit_signal("preview_world", get_config())
	)
	btn_row.add_child(preview_btn)

	var start_btn := Button.new()
	start_btn.text = "Start Journey"
	start_btn.custom_minimum_size = Vector2(0, 42)
	start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_btn.add_theme_font_size_override("font_size", 16)
	start_btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	start_btn.pressed.connect(_on_start_pressed)
	btn_row.add_child(start_btn)


func _on_start_pressed() -> void:
	emit_signal("start_journey", get_config())


func _update_summary() -> void:
	if _summary_label == null:
		return
	var w := int(round(_width_slider.value))
	var l := int(round(_length_slider.value))
	var full_km := float(l * 2) / 1000.0
	_summary_label.text = "Leg 1: %d m × %d m  •  Full forward trip (with delivery leg): %.1f km" % [w, l, full_km]


func _make_slider_row(label_text: String, min_v: float, max_v: float, init_v: float, step_v: float, fmt: String) -> Dictionary:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)

	var hdr := HBoxContainer.new()
	box.add_child(hdr)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 12)
	hdr.add_child(lbl)

	var val_lbl := Label.new()
	val_lbl.text = fmt % init_v
	val_lbl.add_theme_font_size_override("font_size", 11)
	val_lbl.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0))
	hdr.add_child(val_lbl)

	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.value = init_v
	slider.value_changed.connect(func(v: float) -> void:
		val_lbl.text = fmt % v
	)
	box.add_child(slider)

	return {"box": box, "slider": slider}


func _make_card_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.13, 0.84)
	sb.border_color = Color(1.0, 0.88, 0.56, 0.34)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = 14
	sb.corner_radius_top_right = 14
	sb.corner_radius_bottom_left = 14
	sb.corner_radius_bottom_right = 14
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb
