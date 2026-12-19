shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform float water_level = 2.0;
uniform float height_scale = 34.0;
uniform float caustic_intensity = 0.55;
uniform float snow_glitter_intensity = 1.0;
uniform vec3 sun_direction = vec3(0.3, 0.5, 0.8);
uniform vec3 sun_color : source_color = vec3(1.0, 0.88, 0.72);

// Biome palette
uniform vec3 deep_sand_color : source_color = vec3(0.46, 0.41, 0.31);
uniform vec3 wet_sand_color : source_color = vec3(0.29, 0.25, 0.19);
uniform vec3 grass_lush_color : source_color = vec3(0.18, 0.34, 0.12);
uniform vec3 grass_dry_color : source_color = vec3(0.34, 0.39, 0.16);
uniform vec3 rock_light_color : source_color = vec3(0.37, 0.36, 0.34);
uniform vec3 rock_dark_color : source_color = vec3(0.19, 0.19, 0.20);
uniform vec3 snow_color : source_color = vec3(0.92, 0.94, 0.98);

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_moisture;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 hash33(vec3 p3) {
	p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yxz + 33.33);
	return fract((p3.xxy + p3.yxx) * p3.zyx);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 m = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 4; i++) {
		v += a * value_noise(p);
		p = m * p * 2.03;
		a *= 0.5;
	}
	return v;
}

float triplanar_noise(vec3 p, vec3 n, float scale) {
	vec3 w = abs(n);
	w = pow(w, vec3(4.0));
	w /= max(w.x + w.y + w.z, 0.0001);
	float nx = fbm(p.yz * scale);
	float ny = fbm(p.xz * scale);
	float nz = fbm(p.xy * scale);
	return nx * w.x + ny * w.y + nz * w.z;
}

float caustics_pattern(vec2 p, float t) {
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	vec2 p1 = p * 0.54 + vec2(t * 0.22, -t * 0.15);
	vec2 p2 = rot * p * 0.72 + vec2(-t * 0.19, t * 0.24);
	float n1 = abs(value_noise(p1) * 2.0 - 1.0);
	float n2 = abs(value_noise(p2) * 2.0 - 1.0);
	float c = 1.0 - smoothstep(0.0, 0.36, n1 * 0.55 + n2 * 0.55);
	return pow(clamp(c, 0.0, 1.0), 2.6);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_moisture = COLOR.r;
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	float h = v_world_pos.y;
	float h_rel = h - water_level;
	float slope = 1.0 - clamp(wn.y, 0.0, 1.0);

	// Macro and micro procedural detail
	float macro_n = fbm(v_world_pos.xz * 0.055);
	float detail_n = value_noise(v_world_pos.xz * 0.95);
	float cliff_n = triplanar_noise(v_world_pos, wn, 0.14);
	float strata = sin(h * 1.1 + cliff_n * 3.5) * 0.5 + 0.5;

	// Grass base with lush vs warm meadow patches
	vec3 grass_col = mix(grass_dry_color, grass_lush_color, smoothstep(0.25, 0.75, v_moisture * 0.7 + macro_n * 0.3));
	grass_col *= mix(0.86, 1.14, detail_n);

	// Triplanar-style stratified cliff rock
	vec3 rock_col = mix(rock_dark_color, rock_light_color, clamp(cliff_n * 0.7 + strata * 0.35, 0.0, 1.0));
	// Subtle moss tint on gentler mid-altitude rock ledges
	float moss_mask = smoothstep(0.45, 0.12, slope) * smoothstep(22.0, 6.0, h_rel) * smoothstep(0.5, 2.5, h_rel);
	rock_col = mix(rock_col, grass_lush_color * 0.8, moss_mask * 0.45);

	// Shoreline sand & wet darkening near water
	vec3 sand_col = mix(deep_sand_color, deep_sand_color * 1.12, detail_n);
	float wet_band = 1.0 - smoothstep(-0.3, 1.35, h_rel);
	sand_col = mix(sand_col, wet_sand_color, wet_band);

	// Blend sand -> grass by height above water
	float grass_height_mask = smoothstep(0.65, 2.8, h_rel + (macro_n - 0.5) * 1.1);
	vec3 albedo = mix(sand_col, grass_col, grass_height_mask);

	// Blend rock by slope and high altitude
	float rock_slope_mask = smoothstep(0.18, 0.42, slope + (cliff_n - 0.5) * 0.08);
	float high_rock_mask = smoothstep(height_scale * 0.46, height_scale * 0.64, h_rel + macro_n * 3.0);
	float rock_mask = clamp(max(rock_slope_mask, high_rock_mask * 0.85), 0.0, 1.0);
	albedo = mix(albedo, rock_col, rock_mask);

	// Alpine snow on high peaks & flatter ridges
	float snow_elev = smoothstep(height_scale * 0.46, height_scale * 0.66, h_rel + (macro_n - 0.5) * 8.0);
	float snow_slope = 1.0 - smoothstep(0.34, 0.62, slope);
	float snow_mask = snow_elev * snow_slope;
	albedo = mix(albedo, snow_color * mix(0.92, 1.04, detail_n), snow_mask);

	// Ground snow glitter: crisp omnidirectional diamond-dust sparkles visible from every angle!
	vec3 snow_sparkle_emit = vec3(0.0);
	if (snow_mask > 0.02 && snow_glitter_intensity > 0.01) {
		float cam_dist = distance(CAMERA_POSITION_WORLD, v_world_pos);
		float dist_fade = 1.0 - smoothstep(48.0, 160.0, cam_dist);
		if (dist_fade > 0.01) {
			vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
			vec3 l_dir = normalize(sun_direction);
			vec3 half_vec = normalize(view_dir + l_dir);

			// Two overlapping fine world-space crystal lattices
			vec3 cell1 = floor(v_world_pos * 3.6);
			vec3 rnd1 = hash33(cell1);
			vec3 micro_n1 = normalize(vec3(rnd1.x - 0.5, 0.72, rnd1.y - 0.5));
			float spec1 = pow(max(dot(micro_n1, half_vec), 0.0), 28.0);
			float omni1 = pow(sin(dot(view_dir, micro_n1) * 14.0 + rnd1.z * 31.4 + TIME * 1.8) * 0.5 + 0.5, 16.0);
			float mask1 = step(0.83, rnd1.z);

			vec3 cell2 = floor(v_world_pos * 7.8 + 17.3);
			vec3 rnd2 = hash33(cell2);
			vec3 micro_n2 = normalize(vec3(rnd2.x - 0.5, 0.68, rnd2.y - 0.5));
			float spec2 = pow(max(dot(micro_n2, half_vec), 0.0), 36.0);
			float omni2 = pow(sin(dot(view_dir, micro_n2) * 18.0 + rnd2.z * 43.2 - TIME * 2.3) * 0.5 + 0.5, 18.0);
			float mask2 = step(0.87, rnd2.z);

			float twinkle = 0.65 + 0.35 * sin(TIME * (2.6 + rnd1.x * 4.5) + rnd2.y * 24.0);
			float spark = ((spec1 * 0.9 + omni1 * 1.25) * mask1 + (spec2 * 1.1 + omni2 * 1.45) * mask2)
				* twinkle * snow_mask * dist_fade * snow_glitter_intensity;
			vec3 glint_tint = mix(vec3(0.86, 0.95, 1.0), sun_color, 0.32);
			snow_sparkle_emit = glint_tint * spark * 2.35;
		}
	}

	// Roughness per surface type
	float rough = mix(0.88, 0.28, wet_band * smoothstep(0.65, 0.1, rock_mask));
	rough = mix(rough, 0.92, rock_mask * (1.0 - wet_band));
	rough = mix(rough, 0.62, snow_mask);

	// Subtle underwater caustics when sunlight hits the lakebed
	if (h_rel < 0.0) {
		float water_depth = -h_rel;
		float sun_up = smoothstep(-0.05, 0.35, sun_direction.y);
		float depth_fade = smoothstep(10.0, 0.6, water_depth) * smoothstep(0.0, 0.45, water_depth);
		float c = caustics_pattern(v_world_pos.xz + sun_direction.xz * water_depth * 0.35, TIME);
		float ndotl = max(dot(wn, normalize(sun_direction)), 0.0);
		vec3 caustic_add = sun_color * c * caustic_intensity * sun_up * depth_fade * (0.35 + 0.65 * ndotl);
		albedo += caustic_add * 0.42;
		rough = mix(rough, 0.45, smoothstep(0.0, 0.5, water_depth));
	}

	// Micro normal perturbation for crisp sunlight grazing
	float eps = 0.25;
	float h_dx = value_noise((v_world_pos.xz + vec2(eps, 0.0)) * 0.95) - detail_n;
	float h_dz = value_noise((v_world_pos.xz + vec2(0.0, eps)) * 0.95) - detail_n;
	vec3 bump = normalize(vec3(-h_dx * 0.32, 1.0, -h_dz * 0.32));
	NORMAL = normalize(NORMAL + (bump - vec3(0.0, 1.0, 0.0)) * 0.25);

	ALBEDO = albedo;
	EMISSION = snow_sparkle_emit;
	ROUGHNESS = clamp(rough, 0.18, 0.98);
	SPECULAR = mix(0.28, 0.6, wet_band);
}
