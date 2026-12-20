shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;

uniform float heat_factor = 0.7;
uniform vec3 vapor_color : source_color = vec3(0.88, 0.94, 1.0);

varying float v_alpha;

void vertex() {
	float seed_a = INSTANCE_CUSTOM.r;
	float seed_b = INSTANCE_CUSTOM.g;
	float phase = fract(INSTANCE_CUSTOM.b + TIME * (0.045 + seed_a * 0.035));
	float size_mul = 0.75 + INSTANCE_CUSTOM.a * 1.15;

	// Rising drifting thermal steam plume from warmed lake/ocean water upward toward clouds
	float rise_h = phase * 54.0;
	float swirl_x = sin(TIME * 0.55 + seed_b * 18.0 + phase * 4.0) * (2.5 + phase * 6.5);
	float swirl_z = cos(TIME * 0.48 + seed_a * 18.0 + phase * 3.5) * (2.5 + phase * 6.5);

	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 world_center = origin + vec3(swirl_x, rise_h, swirl_z);

	float puff_scale = (2.8 + phase * 8.5) * size_mul;
	vec3 right_cam = INV_VIEW_MATRIX[0].xyz;
	vec3 up_cam = INV_VIEW_MATRIX[1].xyz;
	vec3 world_pos = world_center + (right_cam * VERTEX.x + up_cam * VERTEX.y) * puff_scale;

	float life_fade = smoothstep(0.0, 0.16, phase) * (1.0 - smoothstep(0.68, 1.0, phase));
	v_alpha = life_fade * heat_factor * 0.22;

	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p, p);
	if (r2 > 1.0) {
		discard;
	}
	float soft = exp(-r2 * 3.2) * (1.0 - smoothstep(0.55, 1.0, r2));
	float a = soft * v_alpha;
	if (a < 0.006) {
		discard;
	}
	ALBEDO = vapor_color;
	ALPHA = clamp(a, 0.0, 0.34);
}
