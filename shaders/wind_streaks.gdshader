shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;

uniform vec3 streak_color : source_color = vec3(0.92, 0.96, 1.0);
uniform float is_thermal = 0.0;

varying float v_alpha;
varying float v_u;

void vertex() {
	float seed_a = INSTANCE_CUSTOM.r;
	float seed_b = INSTANCE_CUSTOM.g;
	float speed_mul = 0.72 + INSTANCE_CUSTOM.b * 0.56;
	float phase = fract(INSTANCE_CUSTOM.b + TIME * mix(0.24, 0.34, is_thermal) * speed_mul);

	v_u = UV.x;
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 world_pos;

	if (is_thermal > 0.5) {
		// Graceful spiraling rising thermal ribbons above warm water & volcanoes
		float ang = seed_a * 6.283185 + phase * 5.2 + UV.x * 1.45;
		float rad = (8.0 + seed_b * 18.0) * (0.85 + phase * 0.55);
		float h = phase * 95.0 + UV.x * 16.0;
		vec3 right_cam = INV_VIEW_MATRIX[0].xyz;
		vec3 center = origin + vec3(cos(ang) * rad, h, sin(ang) * rad);
		world_pos = center + right_cam * (VERTEX.y * 0.55);
	} else {
		// Sweeping translucent wind gust wisps across valleys & mountain ridges
		float drift = (phase - 0.5) * 85.0 + UV.x * 18.0;
		float sway_z = sin(phase * 6.28 + seed_b * 12.0 + UV.x * 2.0) * 3.8;
		float sway_y = cos(phase * 4.5 + seed_a * 12.0 + UV.x * 1.8) * 1.6;
		vec3 up_cam = INV_VIEW_MATRIX[1].xyz;
		vec3 center = origin + vec3(drift * 0.86 - sway_z * 0.51, sway_y, drift * 0.51 + sway_z * 0.86);
		world_pos = center + up_cam * (VERTEX.y * 0.38);
	}

	float life = smoothstep(0.0, 0.18, phase) * (1.0 - smoothstep(0.75, 1.0, phase));
	v_alpha = life * mix(0.24, 0.36, is_thermal);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	float taper = sin(clamp(v_u, 0.0, 1.0) * 3.14159265);
	float edge = 1.0 - abs(UV.y * 2.0 - 1.0);
	float a = v_alpha * taper * edge;
	if (a < 0.008) {
		discard;
	}
	ALBEDO = streak_color;
	ALPHA = clamp(a, 0.0, 0.44);
}
