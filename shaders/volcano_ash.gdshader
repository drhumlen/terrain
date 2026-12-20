shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;

uniform vec3 smoke_dark : source_color = vec3(0.14, 0.13, 0.15);
uniform vec3 smoke_glow : source_color = vec3(0.88, 0.34, 0.10);
uniform float is_ember = 0.0;

varying float v_alpha;
varying float v_life;

void vertex() {
	float seed_a = INSTANCE_CUSTOM.r;
	float seed_b = INSTANCE_CUSTOM.g;
	float speed = is_ember > 0.5 ? (0.14 + seed_a * 0.18) : (0.045 + seed_a * 0.045);
	float phase = fract(INSTANCE_CUSTOM.b + TIME * speed);
	float size_mul = 0.75 + INSTANCE_CUSTOM.a * 1.1;

	v_life = phase;

	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 offset;
	if (is_ember > 0.5) {
		// Swirling fiery embers rising high above the caldera
		float swirl_r = 6.0 + phase * 36.0;
		float ang = seed_b * 6.283185 + TIME * (0.45 + seed_a * 0.5) + phase * 3.0;
		offset = vec3(cos(ang) * swirl_r + phase * 18.0, phase * 92.0, sin(ang) * swirl_r + phase * 10.0);
	} else {
		// Giant billowing volcanic ash & smoke column drifting smoothly with wind
		float spread = 4.0 + phase * 58.0;
		offset = vec3(
			sin(TIME * 0.35 + seed_a * 20.0) * spread * 0.45 + phase * 62.0,
			phase * 155.0,
			cos(TIME * 0.32 + seed_b * 20.0) * spread * 0.45 + phase * 36.0
		);
	}

	vec3 world_center = origin + offset;
	float puff_s = is_ember > 0.5 ? (0.42 + (1.0 - phase) * 0.48) * size_mul : (9.0 + phase * 36.0) * size_mul;

	vec3 right_cam = INV_VIEW_MATRIX[0].xyz;
	vec3 up_cam = INV_VIEW_MATRIX[1].xyz;
	vec3 world_pos = world_center + (right_cam * VERTEX.x + up_cam * VERTEX.y) * puff_s;

	float fade = smoothstep(0.0, 0.14, phase) * (1.0 - smoothstep(0.68, 1.0, phase));
	v_alpha = fade * (is_ember > 0.5 ? 0.95 : 0.48);

	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p, p);
	if (r2 > 1.0) {
		discard;
	}
	float soft = exp(-r2 * (is_ember > 0.5 ? 5.5 : 2.8)) * (1.0 - smoothstep(0.55, 1.0, r2));
	float a = soft * v_alpha;
	if (a < 0.01) {
		discard;
	}

	if (is_ember > 0.5) {
		vec3 col = mix(vec3(1.0, 0.88, 0.38), vec3(1.0, 0.28, 0.06), v_life) * 3.8;
		ALBEDO = col;
	} else {
		// Smoke puffs catch warm fiery lava under-glow near the crater rim, turning dark ash above!
		float rim_glow = (1.0 - smoothstep(0.0, 0.40, v_life)) * clamp(0.65 - p.y * 0.45, 0.0, 1.0);
		ALBEDO = mix(smoke_dark, smoke_glow, rim_glow * 0.72);
	}
	ALPHA = clamp(a, 0.0, 0.92);
}
