shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform float flow_speed = 0.42;
uniform float glow_strength = 3.4;
uniform float is_stream = 1.0;

varying vec3 v_world_pos;
varying float v_edge;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 r = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 4; i++) {
		v += a * noise2d(p);
		p = r * p * 2.02;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_edge = abs(UV.x * 2.0 - 1.0);
	// Gentle slow bubbling heave across molten core (pinned flush at rock edges!)
	float core_mask = is_stream > 0.5 ? (1.0 - smoothstep(0.45, 1.0, v_edge)) : 1.0;
	VERTEX.y += sin(v_world_pos.x * 0.35 + TIME * 1.4) * cos(v_world_pos.z * 0.32 - TIME * 1.1) * 0.08 * core_mask;
}

void fragment() {
	vec2 flow_uv;
	if (is_stream > 0.5) {
		// UV.y goes 0 (crater rim) -> 1 (lower slope), so subtracting TIME flows STRICTLY DOWNHILL!
		flow_uv = vec2(UV.x * 2.6, UV.y * 5.2 - TIME * flow_speed);
	} else {
		// Slow swirling thermal convection inside the crater lava lake
		flow_uv = v_world_pos.xz * 0.14 + vec2(sin(TIME * 0.18) * 0.4, cos(TIME * 0.15) * 0.4);
	}

	float n1 = fbm(flow_uv);
	float n2 = fbm(flow_uv * 1.85 + vec2(n1 * 1.25, is_stream > 0.5 ? -TIME * flow_speed * 0.65 : TIME * 0.08));

	float heat = clamp(n2 * 0.70 + n1 * 0.44, 0.0, 1.0);
	// Cool dark crust hugs the rocky banks of each lava stream so it blends seamlessly into basalt
	if (is_stream > 0.5) {
		heat *= (1.0 - smoothstep(0.55, 1.0, v_edge) * 0.55);
	}
	float pulse = 0.86 + 0.14 * sin(TIME * 2.2 + n1 * 8.0);

	vec3 crust_col = vec3(0.08, 0.06, 0.06);
	vec3 red_magma = vec3(0.85, 0.12, 0.03);
	vec3 orange_magma = vec3(1.0, 0.46, 0.05);
	vec3 white_hot = vec3(1.0, 0.92, 0.48);

	float magma_mask = smoothstep(0.35, 0.66, heat);
	vec3 col = mix(crust_col, red_magma, magma_mask);
	col = mix(col, orange_magma, smoothstep(0.55, 0.78, heat));
	col = mix(col, white_hot, smoothstep(0.75, 0.95, heat));

	ALBEDO = col * 0.58;
	EMISSION = col * magma_mask * glow_strength * pulse;
	ROUGHNESS = mix(0.92, 0.28, magma_mask);
}
