shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.16, 0.56, 0.62);
uniform vec3 deep_color : source_color = vec3(0.05, 0.22, 0.34);
uniform vec3 foam_color : source_color = vec3(0.88, 0.94, 0.98);
uniform vec3 sun_direction = vec3(0.4, 0.2, 0.8);
uniform vec3 sun_color : source_color = vec3(1.0, 0.84, 0.60);
uniform float sun_energy = 1.4;
uniform float flow_speed = 1.65;

varying vec3 v_world_pos;
varying float v_slope;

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

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// COLOR.r stores normalized local steepness for whitewater rapids!
	v_slope = COLOR.r;
	float ripple = sin(UV.y * 22.0 - TIME * flow_speed * 5.0 + UV.x * 6.0) * 0.06;
	VERTEX.y += ripple * (1.0 - abs(UV.x * 2.0 - 1.0));
}

void fragment() {
	// UV.x = across river [0..1], UV.y = distance downstream
	float edge_dist = abs(UV.x * 2.0 - 1.0);
	float bank_fade = 1.0 - smoothstep(0.55, 1.0, edge_dist);

	// Fast scrolling dual-layer current streaks running strictly downhill
	vec2 flow_uv1 = vec2(UV.x * 2.8, UV.y * 0.34 - TIME * flow_speed * 0.62);
	vec2 flow_uv2 = vec2(UV.x * 5.2 + 1.7, UV.y * 0.62 - TIME * flow_speed * 1.05);
	float n1 = noise2d(flow_uv1);
	float n2 = noise2d(flow_uv2);
	float current = n1 * 0.58 + n2 * 0.42;

	// Flowing whitewater foam streaks intensify on steeper downhill rapids & near rocky banks
	float rapid_boost = smoothstep(0.18, 0.72, v_slope);
	float streak_mask = smoothstep(0.52 - rapid_boost * 0.24, 0.86, current);
	float bank_foam = smoothstep(0.45, 0.88, edge_dist + (n2 - 0.5) * 0.35) * (1.0 - smoothstep(0.88, 1.0, edge_dist));
	float foam = clamp(max(streak_mask * (0.48 + 0.52 * rapid_boost), bank_foam * 0.68), 0.0, 0.92);

	float daylight = clamp(0.22 + sun_energy * 0.48, 0.20, 1.15);
	vec3 water_col = mix(shallow_color, deep_color, (1.0 - edge_dist) * 0.55) * daylight;

	// Specular sun/moon glint skimming across fast water ripples
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 l_dir = normalize(sun_direction);
	vec3 n_pert = normalize(vec3((n1 - 0.5) * 0.42, 1.0, (n2 - 0.5) * 0.42));
	vec3 half_vec = normalize(l_dir + view_dir);
	float glint = pow(max(dot(n_pert, half_vec), 0.0), 72.0) * 1.45 * smoothstep(-0.08, 0.14, l_dir.y) * sun_energy;

	vec3 final_col = mix(water_col, foam_color * clamp(0.45 + daylight * 0.65, 0.42, 1.15), foam) + sun_color * glint;

	ALBEDO = final_col;
	ALPHA = clamp(bank_fade * (0.72 + foam * 0.22), 0.0, 0.92);
	ROUGHNESS = mix(0.08, 0.55, foam);
	SPECULAR = 0.58;
}
