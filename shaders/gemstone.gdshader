shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 sun_direction = vec3(0.4, 0.35, 0.8);
uniform vec3 sun_color : source_color = vec3(1.0, 0.86, 0.62);
uniform float sun_energy = 1.6;

varying vec3 v_gem_color;
varying float v_is_metal;
varying float v_phase;
varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_gem_color = INSTANCE_CUSTOM.rgb;
	// Pack is_metal in high half of A, twinkle phase in fractional part
	float raw_a = INSTANCE_CUSTOM.a;
	v_is_metal = step(1.0, raw_a);
	v_phase = fract(raw_a) * 6.283185;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 l_dir = normalize(sun_direction);
	vec3 half_sun = normalize(view_dir + l_dir);
	vec3 half_moon = normalize(view_dir - l_dir);

	// Crisp facet glints catching sunlight, moonlight & camera angle!
	float spec_s = pow(max(dot(wn, half_sun), 0.0), 48.0);
	float spec_m = pow(max(dot(wn, half_moon), 0.0), 48.0) * 0.55;
	float fresnel = pow(1.0 - max(dot(wn, view_dir), 0.0), 3.0);

	// Sharp periodic diamond twinkle so veins visibly wink out from rocky cliffs
	float twinkle = pow(sin(TIME * 3.1 + v_phase + dot(view_dir, wn) * 9.0) * 0.5 + 0.5, 16.0);
	float sparkle_hit = (spec_s + spec_m + twinkle * 0.85) * (0.65 + 0.55 * clamp(sun_energy, 0.25, 1.6));

	ALBEDO = v_gem_color * (v_is_metal > 0.5 ? 1.05 : 0.88);
	METALLIC = v_is_metal > 0.5 ? 0.96 : 0.22;
	ROUGHNESS = v_is_metal > 0.5 ? 0.16 : 0.08;
	SPECULAR = 0.92;

	// Subtle translucent crystal inner glow + crisp twinkling facet flash!
	vec3 inner_glow = v_gem_color * (v_is_metal > 0.5 ? 0.18 : 0.42) * (0.6 + 0.4 * fresnel);
	vec3 flash_col = mix(vec3(1.0), v_gem_color, 0.35) * mix(vec3(1.0), sun_color, 0.25);
	EMISSION = inner_glow + flash_col * sparkle_hit * (v_is_metal > 0.5 ? 1.8 : 2.5);
}
