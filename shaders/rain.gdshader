shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;

uniform vec3 box_center = vec3(0.0, 12.0, 0.0);
uniform vec3 box_size = vec3(58.0, 34.0, 58.0);
uniform float fall_speed = 26.0;
uniform float wind_x = 3.2;
uniform float wind_z = 1.4;
uniform float rain_intensity = 0.65;
uniform vec3 rain_color : source_color = vec3(0.76, 0.84, 0.94);

varying float v_alpha;
varying float v_y_uv;

void vertex() {
	float seed_a = INSTANCE_CUSTOM.r;
	float seed_b = INSTANCE_CUSTOM.g;
	float speed_mul = 0.78 + INSTANCE_CUSTOM.b * 0.48;
	float streak_len = 0.75 + INSTANCE_CUSTOM.a * 1.15;

	v_y_uv = UV.y;

	// Continuous seamless wrap inside a camera-centered world box
	vec3 offset;
	offset.x = fract(seed_a + (TIME * wind_x * 0.018)) * box_size.x - box_size.x * 0.5;
	offset.z = fract(seed_b + (TIME * wind_z * 0.018)) * box_size.z - box_size.z * 0.5;
	float y_norm = fract(INSTANCE_CUSTOM.b - (TIME * fall_speed * speed_mul / box_size.y));
	offset.y = y_norm * box_size.y - box_size.y * 0.45;

	vec3 drop_center = box_center + offset;

	// Rain streak velocity direction for slight wind slant (safe when looking straight up/down)
	vec3 drop_dir = normalize(vec3(wind_x, -fall_speed * speed_mul, wind_z));
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - drop_center);
	vec3 raw_cross = cross(drop_dir, to_cam);
	if (length(raw_cross) < 0.001) {
		raw_cross = cross(drop_dir, vec3(0.0, 0.0, 1.0));
	}
	vec3 right_vec = normalize(raw_cross);

	vec3 world_pos = drop_center + right_vec * (VERTEX.x * 0.032) + drop_dir * (VERTEX.y * streak_len);

	// Softly fade raindrops at box edges and by rain intensity threshold
	float active_mask = step(seed_a * 0.7 + seed_b * 0.3, rain_intensity);
	float horiz_dist = length(offset.xz) / (box_size.x * 0.5);
	float edge_fade = 1.0 - smoothstep(0.62, 1.0, horiz_dist);
	float vert_fade = smoothstep(0.0, 0.14, y_norm) * (1.0 - smoothstep(0.84, 1.0, y_norm));
	v_alpha = active_mask * edge_fade * vert_fade * (0.28 + rain_intensity * 0.34);

	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	float tip_fade = sin(clamp(v_y_uv, 0.0, 1.0) * 3.14159265);
	float alpha = v_alpha * tip_fade;
	if (alpha < 0.01) {
		discard;
	}
	ALBEDO = rain_color;
	ALPHA = clamp(alpha, 0.0, 0.72);
}
