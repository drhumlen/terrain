shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;

uniform vec3 splash_color : source_color = vec3(0.86, 0.93, 1.0);
uniform float rain_intensity = 0.0;
uniform float lightning_flash = 0.0;

varying float v_life;
varying float v_is_ring;
varying float v_alpha;

void vertex() {
	// INSTANCE_CUSTOM: r = phase offset, g = speed, b = scale, a = ring vs crown flag
	float phase = INSTANCE_CUSTOM.r;
	float spd = 1.65 + INSTANCE_CUSTOM.g * 1.45;
	float life = fract(TIME * spd + phase);
	v_life = life;
	v_is_ring = step(0.45, INSTANCE_CUSTOM.a);

	// Anchor already placed on terrain/water surface by RainSystem
	vec3 center = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float sz = mix(0.28, 0.68, INSTANCE_CUSTOM.b);

	vec3 world_pos;
	if (v_is_ring > 0.5) {
		// Flat expanding water/puddle splash ripple ring on ground
		float r = mix(0.06, sz * 1.45, pow(life, 0.65));
		world_pos = center + vec3(VERTEX.x * r, 0.04, VERTEX.y * r);
	} else {
		// Upright bouncing micro-crown splash popping upward off ground/leaves
		vec3 right_cam = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z) + vec3(0.0001, 0.0, 0.0));
		float w = sz * (0.35 + life * 0.65);
		float h = sz * (0.48 + sin(life * 3.14159265) * 0.52);
		float lift = sin(life * 3.14159265) * sz * 0.34;
		world_pos = center + right_cam * (VERTEX.x * w) + vec3(0.0, (VERTEX.y + 0.5) * h + lift, 0.0);
	}

	float active = step(INSTANCE_CUSTOM.r * 0.85, clamp(rain_intensity, 0.0, 1.0));
	float cam_d = distance(CAMERA_POSITION_WORLD, center);
	float d_fade = (1.0 - smoothstep(14.0, 32.0, cam_d)) * smoothstep(0.8, 2.2, cam_d);
	v_alpha = active * d_fade * (1.0 - life) * smoothstep(0.0, 0.08, life) * (0.28 + rain_intensity * 0.44);

	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_pos, 1.0);
}

void fragment() {
	if (v_alpha < 0.01) {
		discard;
	}
	vec2 p = UV * 2.0 - 1.0;
	float shape = 0.0;
	if (v_is_ring > 0.5) {
		float d = length(p);
		float ring_r = mix(0.28, 0.92, v_life);
		shape = exp(-pow((d - ring_r) * 7.5, 2.0)) * smoothstep(1.0, 0.85, d);
		shape += exp(-d * d * 28.0) * (1.0 - smoothstep(0.0, 0.32, v_life)) * 0.75;
	} else {
		// Delicate V-shaped crown of 3 tiny splashing water droplets
		float d_c = length(vec2(p.x * 2.2, (p.y + 0.1) * 1.4));
		float d_l = length(vec2((p.x + 0.42 + v_life * 0.25) * 2.8, (p.y - 0.15 + v_life * 0.3) * 2.0));
		float d_r = length(vec2((p.x - 0.42 - v_life * 0.25) * 2.8, (p.y - 0.15 + v_life * 0.3) * 2.0));
		shape = exp(-d_c * d_c * 6.5) + (exp(-d_l * d_l * 8.0) + exp(-d_r * d_r * 8.0)) * 0.78;
	}
	float a = shape * v_alpha;
	if (a < 0.01) {
		discard;
	}
	vec3 col = mix(splash_color, vec3(0.82, 0.93, 1.0) * 2.1, clamp(lightning_flash * 0.75, 0.0, 0.85));
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 0.62);
}
