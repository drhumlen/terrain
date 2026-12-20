shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

uniform vec3 box_center = vec3(0.0, 12.0, 0.0);
uniform vec3 box_size = vec3(62.0, 32.0, 62.0);
uniform float snow_line_y = 42.0;
uniform float snow_transition = 14.0;
uniform float fall_speed = 3.2;
uniform float wind_x = 1.6;
uniform float wind_z = 0.8;
uniform float snow_intensity = 1.0;
uniform vec3 snow_color : source_color = vec3(0.92, 0.96, 1.0);
uniform vec3 glint_color : source_color = vec3(1.0, 0.95, 0.84);

varying float v_alpha;
varying float v_glint;
varying float v_is_sparkle;
varying float v_prism;

void vertex() {
	float seed_a = INSTANCE_CUSTOM.r;
	float seed_b = INSTANCE_CUSTOM.g;
	float seed_c = INSTANCE_CUSTOM.b;
	float size_seed = INSTANCE_CUSTOM.a;

	// ~22% of airborne particles are delicate tumbling ice-crystal diamond dust glints
	v_is_sparkle = step(0.78, size_seed);
	v_prism = fract(seed_a * 3.1 + seed_b * 7.3);

	float speed_mul = 0.65 + seed_c * 0.75;
	float swirl_x = sin(TIME * (0.75 + seed_a * 0.9) + seed_b * 18.0) * 1.45;
	float swirl_z = cos(TIME * (0.62 + seed_b * 0.85) + seed_a * 18.0) * 1.45;

	vec3 offset;
	offset.x = fract(seed_a + (TIME * wind_x * 0.015)) * box_size.x - box_size.x * 0.5 + swirl_x;
	offset.z = fract(seed_b + (TIME * wind_z * 0.015)) * box_size.z - box_size.z * 0.5 + swirl_z;
	float y_norm = fract(seed_c - (TIME * fall_speed * speed_mul / box_size.y));
	offset.y = y_norm * box_size.y - box_size.y * 0.45;

	vec3 world_center = box_center + offset;

	// Snow is strictly driven by overhead precipitating clouds via snow_intensity (0.0 when clear!)
	float horiz_dist = length(offset.xz) / (box_size.x * 0.5);
	float edge_fade = 1.0 - smoothstep(0.62, 1.0, horiz_dist);
	float vert_fade = smoothstep(0.0, 0.14, y_norm) * (1.0 - smoothstep(0.86, 1.0, y_norm));

	// Brief refined tumbling ice-crystal flash as flakes catch light
	float flash_phase = sin(TIME * (2.6 + seed_a * 5.2) + seed_b * 40.0 + seed_c * 25.0) * 0.5 + 0.5;
	v_glint = pow(flash_phase, mix(14.0, 24.0, v_is_sparkle));

	// Camera-facing soft billboard quad
	float base_size = mix(0.075, 0.21, seed_c) * (1.0 + v_glint * 0.55 * v_is_sparkle);
	vec3 right_cam = INV_VIEW_MATRIX[0].xyz;
	vec3 up_cam = INV_VIEW_MATRIX[1].xyz;
	vec3 world_pos = world_center + (right_cam * VERTEX.x + up_cam * VERTEX.y) * base_size;

	v_alpha = edge_fade * vert_fade * clamp(snow_intensity, 0.0, 2.0);

	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p, p);
	if (r2 > 1.0) {
		discard;
	}

	float soft_flake = exp(-r2 * 5.6) * (1.0 - smoothstep(0.50, 1.0, r2));
	// Fine razor-delicate 4-point optical glint for natural airborne diamond dust
	float cross_star = (exp(-abs(p.y) * 34.0) * exp(-abs(p.x) * 4.8) + exp(-abs(p.x) * 34.0) * exp(-abs(p.y) * 4.8)) * 0.72;
	float diag_star = (exp(-abs(p.x + p.y) * 28.0) * exp(-abs(p.x - p.y) * 5.8) + exp(-abs(p.x - p.y) * 28.0) * exp(-abs(p.x + p.y) * 5.8)) * 0.20;
	float shape = soft_flake + (cross_star + diag_star * v_is_sparkle) * v_glint * (0.35 + 0.90 * v_is_sparkle);

	// Crisp pure white core with only a whisper of delicate prismatic shimmer
	vec3 spectral = mix(vec3(0.86, 0.96, 1.0), glint_color, smoothstep(0.25, 0.72, v_prism));
	spectral = mix(spectral, vec3(0.99, 0.90, 1.0), smoothstep(0.80, 1.0, v_prism) * 0.35);
	vec3 prism_tint = mix(vec3(1.0), spectral, 0.38);

	vec3 col = mix(snow_color * 0.88, prism_tint * 2.25, clamp(v_glint * 1.15, 0.0, 1.0));
	float alpha = shape * v_alpha * mix(0.38, 0.94, v_glint);
	if (alpha < 0.01) {
		discard;
	}

	ALBEDO = col * alpha;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
