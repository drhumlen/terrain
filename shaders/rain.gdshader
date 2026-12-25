shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;

uniform vec3 box_center = vec3(0.0, 12.0, 0.0);
uniform vec3 box_size = vec3(58.0, 34.0, 58.0);
uniform float fall_speed = 26.0;
uniform float wind_x = 3.2;
uniform float wind_z = 1.4;
uniform float rain_intensity = 0.65;
uniform float lightning_flash = 0.0;
uniform vec3 rain_color : source_color = vec3(0.76, 0.84, 0.94);
uniform vec3 sun_direction = vec3(0.3, 0.5, 0.8);

varying float v_alpha;
varying float v_y_uv;
varying float v_x_uv;
varying float v_layer;
varying float v_glint;

void vertex() {
	float seed_a = INSTANCE_CUSTOM.r;
	float seed_b = INSTANCE_CUSTOM.g;
	float seed_c = INSTANCE_CUSTOM.b;
	float seed_d = INSTANCE_CUSTOM.a;

	// 3 depth strata for rich parallax & sweeping storm curtains:
	//   0 = crisp foreground glossy drops (45%)
	//   1 = midground dense streaks (35%)
	//   2 = wide hazy distant rain sheets rolling over hills (20%)
	float layer = step(0.45, seed_d) + step(0.80, seed_d);
	v_layer = layer;
	v_y_uv = UV.y;
	v_x_uv = UV.x;

	vec3 eff_box = (layer < 0.5)
		? box_size * vec3(0.58, 0.82, 0.58)
		: ((layer < 1.5) ? box_size * vec3(1.18, 1.15, 1.18) : box_size * vec3(2.45, 1.95, 2.45));

	float speed_mul = mix(mix(1.06, 0.84, step(0.5, layer)), 0.58, step(1.5, layer)) * (0.82 + seed_c * 0.42);
	float streak_len = mix(mix(0.85, 1.45, step(0.5, layer)), 3.8, step(1.5, layer)) * (0.78 + seed_c * 0.72);
	float streak_w = mix(mix(0.026, 0.044, step(0.5, layer)), 0.22, step(1.5, layer)) * (0.78 + seed_b * 0.52);

	// Slight organic curtain wave swaying slowly with storm gusts
	float gust_sway = sin(TIME * 0.65 + seed_a * 12.0 + seed_b * 7.0) * (0.45 + layer * 0.75);

	// Continuous seamless wrap inside a camera-centered world box
	vec3 offset;
	offset.x = fract(seed_a + (TIME * wind_x * 0.018 / (1.0 + layer * 0.45))) * eff_box.x - eff_box.x * 0.5 + gust_sway;
	offset.z = fract(seed_b + (TIME * wind_z * 0.018 / (1.0 + layer * 0.45))) * eff_box.z - eff_box.z * 0.5;
	float y_norm = fract(seed_c - (TIME * fall_speed * speed_mul / eff_box.y));
	offset.y = y_norm * eff_box.y - eff_box.y * 0.44;

	vec3 drop_center = box_center + offset;

	// Velocity-aligned billboard so wind genuinely slants rain sheets in 3D
	vec3 drop_dir = normalize(vec3(wind_x * (0.95 + seed_c * 0.25), -fall_speed * speed_mul, wind_z * (0.95 + seed_c * 0.25)));
	vec3 to_cam_raw = CAMERA_POSITION_WORLD - drop_center;
	float cam_dist = length(to_cam_raw);
	vec3 to_cam = to_cam_raw / max(cam_dist, 0.001);

	vec3 raw_cross = cross(drop_dir, to_cam);
	if (length(raw_cross) < 0.001) {
		raw_cross = cross(drop_dir, vec3(0.0, 0.0, 1.0));
	}
	vec3 right_vec = normalize(raw_cross);

	// Subtle forward-scatter glint when looking past rain toward the sun/moon
	float backlight = pow(max(dot(-to_cam, normalize(sun_direction)), 0.0), 4.0);
	v_glint = backlight * (0.65 + 0.35 * sin(TIME * 6.0 + seed_a * 40.0));

	vec3 world_pos = drop_center + right_vec * (VERTEX.x * streak_w) + drop_dir * (VERTEX.y * streak_len);

	// Smooth camera clearance fade so drops never poke sharply into the lens
	float near_fade = smoothstep(mix(1.1, 3.8, step(0.5, layer)), mix(3.4, 14.0, step(0.5, layer)), cam_dist);
	float active_mask = step(seed_a * 0.65 + seed_b * 0.35, clamp(rain_intensity, 0.0, 1.0));
	float horiz_dist = length(offset.xz) / (eff_box.x * 0.5);
	float edge_fade = 1.0 - smoothstep(0.58, 1.0, horiz_dist);
	float vert_fade = smoothstep(0.0, 0.14, y_norm) * (1.0 - smoothstep(0.84, 1.0, y_norm));

	float base_alpha = (layer < 0.5)
		? (0.34 + rain_intensity * 0.36)
		: ((layer < 1.5) ? (0.20 + rain_intensity * 0.24) : (0.065 + rain_intensity * 0.095));
	v_alpha = active_mask * near_fade * edge_fade * vert_fade * base_alpha;

	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	// Glossy teardrop streak profile: soft trailing tail + brighter rounded leading drop head!
	float u_x = abs(v_x_uv * 2.0 - 1.0);
	float core_x = exp(-u_x * u_x * mix(4.2, 2.2, step(1.5, v_layer)));

	float y_t = clamp(v_y_uv, 0.0, 1.0);
	float tail_fade = smoothstep(0.0, 0.25, y_t) * (1.0 - smoothstep(0.68, 1.0, y_t));
	float drop_head = exp(-pow((y_t - 0.14) * 5.8, 2.0)) * (1.0 - step(1.5, v_layer)) * 0.58;
	float profile = core_x * (tail_fade * 0.85 + drop_head);

	float alpha = v_alpha * profile;
	if (alpha < 0.008) {
		discard;
	}

	// Crisp cool silver-blue core catching subtle sun backlight and electric lightning flash!
	vec3 glint_tint = mix(vec3(0.95, 0.98, 1.0), vec3(0.82, 0.92, 1.0), step(1.5, v_layer));
	vec3 col = rain_color * (0.92 + drop_head * 0.85) + glint_tint * v_glint * (0.55 + (1.0 - v_layer * 0.35) * 0.5);
	col += vec3(0.76, 0.90, 1.0) * lightning_flash * 1.45;

	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.78);
}
