shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 sun_direction = vec3(0.4, 0.35, 0.8);
uniform vec3 sun_color : source_color = vec3(1.0, 0.86, 0.62);
uniform float glow_factor = 0.8;

varying vec3 v_col;
varying float v_phase;
varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	v_col = INSTANCE_CUSTOM.rgb;
	v_phase = INSTANCE_CUSTOM.a * 6.283185;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 l_dir = normalize(sun_direction);
	vec3 half_s = normalize(view_dir + l_dir);
	vec3 half_m = normalize(view_dir - l_dir);

	float fresnel = pow(1.0 - max(dot(wn, view_dir), 0.0), 2.5);
	float spec = pow(max(dot(wn, half_s), 0.0), 72.0) * 1.9 + pow(max(dot(wn, half_m), 0.0), 64.0) * 1.1;

	// Fine twinkling glitter flecks across each bauble, tinsel bead & icicle
	vec3 gcell = floor(v_world_pos * 18.0);
	float rnd = hash31(gcell);
	float glitter_mask = step(0.55, rnd);
	float glitter_pulse = pow(sin(TIME * (3.2 + rnd * 4.5) + v_phase + dot(view_dir, wn) * 11.0) * 0.5 + 0.5, 16.0);
	float twinkle = glitter_mask * glitter_pulse * 2.8;

	ALBEDO = v_col * 1.12;
	METALLIC = 0.96;
	ROUGHNESS = 0.08;
	SPECULAR = 1.0;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.02;

	vec3 glint_col = mix(vec3(1.0), v_col, 0.25) * mix(vec3(1.0), sun_color, 0.22);
	float night_boost = 0.35 + glow_factor * 0.95;
	EMISSION = v_col * (0.20 + 0.32 * fresnel) * night_boost + glint_col * (spec + twinkle) * (0.65 + glow_factor * 1.05);
}
