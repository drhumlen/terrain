shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;

uniform vec3 drizzle_color : source_color = vec3(0.76, 0.84, 0.94);
uniform float intensity = 0.65;
uniform float is_snow = 0.0;
uniform float wind_slant = 0.14;

varying float v_alpha;
varying float v_v;

void vertex() {
	float seed_a = INSTANCE_CUSTOM.r;
	float seed_b = INSTANCE_CUSTOM.g;
	float speed_mul = 0.68 + INSTANCE_CUSTOM.b * 0.65;
	float drop_t = fract(INSTANCE_CUSTOM.a + TIME * mix(0.65, 0.14, is_snow) * speed_mul);

	v_v = UV.y;

	// Local cloud-space scatter across the belly width
	float rx = (seed_a - 0.5) * 1.45 + drop_t * wind_slant;
	float rz = (seed_b - 0.5) * 1.45 + drop_t * wind_slant * 0.55;
	float ry = -drop_t;

	// Gentle snow drift wobble
	if (is_snow > 0.5) {
		rx += sin(TIME * 1.3 + seed_b * 16.0) * 0.06;
		rz += cos(TIME * 1.1 + seed_a * 16.0) * 0.06;
	}

	vec3 local_center = vec3(rx, ry, rz);
	vec3 world_center = (MODEL_MATRIX * vec4(local_center, 1.0)).xyz;

	// Slender delicate falling streak billboard (or soft tiny flake tuft for snow)
	vec3 right_cam = INV_VIEW_MATRIX[0].xyz;
	vec3 up_cam = vec3(0.0, 1.0, 0.0);
	float streak_w = mix(0.28, 0.62, is_snow);
	float streak_h = mix(6.5, 1.6, is_snow) * (0.7 + seed_a * 0.6);

	vec3 world_pos = world_center + right_cam * (VERTEX.x * streak_w) + up_cam * (VERTEX.y * streak_h);

	float vert_fade = smoothstep(0.0, 0.18, drop_t) * (1.0 - smoothstep(0.72, 1.0, drop_t));
	v_alpha = vert_fade * intensity * mix(0.42, 0.56, is_snow);

	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	float tip_fade = sin(clamp(v_v, 0.0, 1.0) * 3.14159265);
	float edge_fade = 1.0 - abs(UV.x * 2.0 - 1.0);
	float a = v_alpha * tip_fade * edge_fade;
	if (a < 0.01) {
		discard;
	}
	ALBEDO = drizzle_color;
	ALPHA = clamp(a, 0.0, 0.48);
}
