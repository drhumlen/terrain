shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 sun_direction = vec3(0.4, 0.35, 0.8);
uniform vec3 sun_color : source_color = vec3(1.0, 0.86, 0.62);
uniform float sun_energy = 1.6;
uniform float night_factor = 0.0;
uniform vec3 sky_horizon_color : source_color = vec3(0.75, 0.72, 0.85);

varying vec3 v_gem_color;
varying float v_is_metal;
varying float v_is_glow;
varying float v_phase;
varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_gem_color = INSTANCE_CUSTOM.rgb;
	// Pack flags in integer part of A: 0 = crystal, 1 = metallic ore, 2 = glowing crystal
	// Twinkle/pulse phase is stored in the fractional part
	float raw_a = INSTANCE_CUSTOM.a;
	v_is_glow = step(2.0, raw_a);
	v_is_metal = step(1.0, raw_a) * (1.0 - v_is_glow);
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

	// Dual-lobe reflections: broad metallic sheen + razor-sharp mirror/diamond glint
	float ndh_s = max(dot(wn, half_sun), 0.0);
	float ndh_m = max(dot(wn, half_moon), 0.0);
	float sheen_s = pow(ndh_s, 18.0) * 0.55;
	float spec_s = pow(ndh_s, 96.0) * 2.2;
	float sheen_m = pow(ndh_m, 18.0) * 0.38;
	float spec_m = pow(ndh_m, 88.0) * 1.45;
	float fresnel = pow(1.0 - max(dot(wn, view_dir), 0.0), 2.6);

	// Periodic twinkle so crystals and ore facets wink brightly from rocky cliffs
	float twinkle = pow(sin(TIME * 3.1 + v_phase + dot(view_dir, wn) * 9.0) * 0.5 + 0.5, 14.0);
	float light_boost = mix(0.75, 1.85, clamp(sun_energy / 1.4, 0.0, 1.0));
	float sparkle_hit = (sheen_s + spec_s + sheen_m + spec_m + twinkle * 0.95) * light_boost;

	// Highly metallic, mirror-polished look for both ores and faceted gemstones
	ALBEDO = v_gem_color * (v_is_metal > 0.5 ? 1.22 : 1.02);
	METALLIC = v_is_metal > 0.5 ? 1.0 : 0.74;
	ROUGHNESS = v_is_metal > 0.5 ? 0.07 : 0.04;
	SPECULAR = 1.0;
	CLEARCOAT = v_is_metal > 0.5 ? 0.90 : 1.0;
	CLEARCOAT_ROUGHNESS = v_is_metal > 0.5 ? 0.04 : 0.02;

	// Sky/horizon-tinted rim reflection so gems mirror golden hour, blue hour & night skies
	vec3 sky_refl = sky_horizon_color * fresnel * (v_is_metal > 0.5 ? 0.85 : 0.65);

	// Selective bioluminescent glow in the dark for enchanted crystal clusters
	float breath = 0.78 + 0.22 * sin(TIME * 1.85 + v_phase);
	float dark_strength = mix(0.32, 2.85, clamp(night_factor, 0.0, 1.0));
	vec3 night_glow = v_gem_color * v_is_glow * dark_strength * breath * (0.72 + 0.58 * fresnel);

	// Subtle base inner richness + vivid reflective facet flash
	vec3 base_richness = v_gem_color * (v_is_metal > 0.5 ? 0.14 : 0.24) * (0.55 + 0.45 * fresnel);
	vec3 flash_col = mix(vec3(1.0), v_gem_color, 0.26) * mix(vec3(1.0), sun_color, 0.30);
	EMISSION = base_richness + night_glow + sky_refl + flash_col * sparkle_hit * (v_is_metal > 0.5 ? 2.1 : 2.65);
}
