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
	// Quintic smoothstep eliminates subtle grid creasing up close
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float voronoi_edge(vec2 p) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = vec2(hash21(n + g), hash21(n + g + 17.3));
			vec2 r = g + o - f;
			float d = dot(r, r);
			md = min(md, d);
		}
	}
	return sqrt(md);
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

	// Macro and rich multi-scale procedural surface textures
	float macro_n = fbm(v_world_pos.xz * 0.048);
	float biome_shift = fbm(v_world_pos.xz * 0.0085 + vec2(3.7, -2.1));
	float med_n = fbm(v_world_pos.xz * 0.34);
	float detail_n = value_noise(v_world_pos.xz * 1.15);
	float fine_tuft = value_noise(v_world_pos.xz * 4.6) * 0.6 + value_noise(v_world_pos.xz * 11.5) * 0.4;
	float pebble_cell = 1.0 - smoothstep(0.18, 0.56, voronoi_edge(v_world_pos.xz * 1.65));
	float sand_ripple = sin(v_world_pos.x * 1.45 + v_world_pos.z * 0.92 + med_n * 3.8) * 0.5 + 0.5;

	float cliff_n = triplanar_noise(v_world_pos, wn, 0.14);
	float cliff_fine = triplanar_noise(v_world_pos, wn, 0.72);
	float rock_crack = smoothstep(0.28, 0.72, voronoi_edge(vec2(v_world_pos.x + v_world_pos.z, v_world_pos.y * 1.4) * 0.38));
	float strata = sin(h * 0.95 + cliff_n * 4.2) * 0.5 + 0.5;

	// Lush meadow texture: rich tuft variation, golden-olive vs emerald biome patches & soil pockets
	vec3 grass_col = mix(grass_dry_color, grass_lush_color, smoothstep(0.20, 0.80, v_moisture * 0.45 + macro_n * 0.25 + biome_shift * 0.35));
	vec3 autumn_meadow = vec3(0.46, 0.42, 0.16);
	grass_col = mix(grass_col, autumn_meadow, smoothstep(0.58, 0.88, 1.0 - biome_shift) * 0.42);
	vec3 soil_tint = vec3(0.20, 0.17, 0.12);
	vec3 meadow_light = vec3(0.36, 0.48, 0.18);
	grass_col = mix(grass_col, soil_tint, smoothstep(0.68, 0.94, 1.0 - med_n) * 0.24);
	grass_col = mix(grass_col, meadow_light, smoothstep(0.58, 0.88, fine_tuft) * 0.28);
	grass_col *= mix(0.82, 1.18, detail_n * 0.55 + fine_tuft * 0.45);

	// Triplanar-style stratified cliff rock with crevices & alpine lichen
	vec3 rock_col = mix(rock_dark_color, rock_light_color, clamp(cliff_n * 0.58 + strata * 0.28 + cliff_fine * 0.24, 0.0, 1.0));
	rock_col *= mix(0.72, 1.08, rock_crack);
	// Subtle moss & pale lichen tint on gentler mid-altitude rock ledges
	float moss_mask = smoothstep(0.48, 0.10, slope) * smoothstep(26.0, 6.0, h_rel) * smoothstep(0.4, 2.8, h_rel);
	rock_col = mix(rock_col, grass_lush_color * 0.78, moss_mask * (0.35 + 0.35 * med_n));
	float lichen_mask = smoothstep(0.62, 0.84, cliff_fine) * smoothstep(0.55, 0.18, slope) * smoothstep(6.0, 22.0, h_rel);
	rock_col = mix(rock_col, vec3(0.46, 0.49, 0.38), lichen_mask * 0.32);

	// Shoreline sand with wave ripples & speckled wet pebbles
	vec3 sand_col = mix(deep_sand_color * 0.90, deep_sand_color * 1.14, sand_ripple * 0.55 + detail_n * 0.45);
	vec3 pebble_col = mix(vec3(0.28, 0.26, 0.24), vec3(0.52, 0.49, 0.43), detail_n);
	sand_col = mix(sand_col, pebble_col, pebble_cell * 0.42);
	float wet_band = 1.0 - smoothstep(-0.4, 1.75, h_rel);
	sand_col = mix(sand_col, wet_sand_color * mix(0.85, 1.12, pebble_cell), wet_band);

	// Blend sand -> grass by height above water
	float grass_height_mask = smoothstep(0.75, 3.1, h_rel + (macro_n - 0.5) * 1.4);
	vec3 albedo = mix(sand_col, grass_col, grass_height_mask);

	// Blend rock by slope and high altitude (shifted organically by biome noise so zones interleave)
	float rock_slope_mask = smoothstep(0.18, 0.42, slope + (cliff_n - 0.5) * 0.08);
	float high_rock_mask = smoothstep(height_scale * 0.40, height_scale * 0.60, h_rel + (macro_n - 0.3) * 6.0 + (biome_shift - 0.5) * 18.0);
	float rock_mask = clamp(max(rock_slope_mask, high_rock_mask * 0.85), 0.0, 1.0);
	albedo = mix(albedo, rock_col, rock_mask);

	// Alpine snow on high peaks & chilly biome pockets (interleaved instead of a flat height band!)
	float snow_elev = smoothstep(height_scale * 0.40, height_scale * 0.62, h_rel + (macro_n - 0.5) * 11.0 + (biome_shift - 0.5) * 22.0);
	float snow_slope = 1.0 - smoothstep(0.34, 0.62, slope);
	float snow_mask = snow_elev * snow_slope;
	float snow_drift = sin(v_world_pos.x * 0.42 - v_world_pos.z * 0.28 + macro_n * 4.5) * 0.5 + 0.5;
	vec3 snow_shadow_tint = vec3(0.74, 0.82, 0.96);
	vec3 snow_tex_col = mix(snow_shadow_tint, snow_color * 1.04, clamp(snow_drift * 0.55 + fine_tuft * 0.45, 0.0, 1.0));
	albedo = mix(albedo, snow_tex_col, snow_mask);

	// Ground snow glitter: crisp 3-scale iridescent diamond-dust sparkles from every angle!
	vec3 snow_sparkle_emit = vec3(0.0);
	if (snow_mask > 0.02 && snow_glitter_intensity > 0.01) {
		float cam_dist = distance(CAMERA_POSITION_WORLD, v_world_pos);
		float dist_fade = 1.0 - smoothstep(62.0, 195.0, cam_dist);
		if (dist_fade > 0.01) {
			vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
			vec3 l_dir = normalize(sun_direction);
			vec3 half_sun = normalize(view_dir + l_dir);
			vec3 half_moon = normalize(view_dir - l_dir);

			// 1. Medium sparkling snow facets visible across hillsides
			vec3 cell1 = floor(v_world_pos * 4.2);
			vec3 rnd1 = hash33(cell1);
			vec3 micro_n1 = normalize(vec3(rnd1.x - 0.5, 0.72, rnd1.y - 0.5));
			float spec1 = pow(max(dot(micro_n1, half_sun), 0.0), 42.0) + pow(max(dot(micro_n1, half_moon), 0.0), 42.0) * 0.55;
			float omni1 = pow(sin(dot(view_dir, micro_n1) * 16.0 + rnd1.z * 31.4 + TIME * 1.9) * 0.5 + 0.5, 22.0);
			float mask1 = step(0.84, rnd1.z);

			// 2. Fine crisp crystal glints
			vec3 cell2 = floor(v_world_pos * 8.8 + 17.3);
			vec3 rnd2 = hash33(cell2);
			vec3 micro_n2 = normalize(vec3(rnd2.x - 0.5, 0.68, rnd2.y - 0.5));
			float spec2 = pow(max(dot(micro_n2, half_sun), 0.0), 54.0) + pow(max(dot(micro_n2, half_moon), 0.0), 54.0) * 0.5;
			float omni2 = pow(sin(dot(view_dir, micro_n2) * 20.0 + rnd2.z * 43.2 - TIME * 2.5) * 0.5 + 0.5, 26.0);
			float mask2 = step(0.87, rnd2.z);

			// 3. Pinpoint close-up diamond dust right at your feet
			float near_fade = 1.0 - smoothstep(18.0, 58.0, cam_dist);
			vec3 cell3 = floor(v_world_pos * 15.5 - 9.7);
			vec3 rnd3 = hash33(cell3);
			vec3 micro_n3 = normalize(vec3(rnd3.x - 0.5, 0.66, rnd3.y - 0.5));
			float omni3 = pow(sin(dot(view_dir, micro_n3) * 24.0 + rnd3.z * 57.1 + TIME * 3.1) * 0.5 + 0.5, 28.0);
			float mask3 = step(0.86, rnd3.z) * near_fade;

			float twinkle = 0.65 + 0.35 * sin(TIME * (2.8 + rnd1.x * 5.2) + rnd2.y * 24.0);
			float spark = ((spec1 * 1.15 + omni1 * 1.35) * mask1
				+ (spec2 * 1.35 + omni2 * 1.65) * mask2
				+ omni3 * 2.1 * mask3)
				* twinkle * snow_mask * dist_fade * snow_glitter_intensity;

			// Subtle iridescent prismatic diamond tint (icy cyan, diamond white, pale rose/gold)
			float prism = fract(rnd1.x + rnd2.y + rnd3.z);
			vec3 tint_ice = vec3(0.76, 0.94, 1.0);
			vec3 tint_gold = mix(vec3(1.0, 0.94, 0.80), sun_color, 0.35);
			vec3 tint_rose = vec3(1.0, 0.84, 0.96);
			vec3 glint_tint = mix(tint_ice, tint_gold, smoothstep(0.25, 0.75, prism));
			glint_tint = mix(glint_tint, tint_rose, smoothstep(0.78, 1.0, prism) * 0.65);

			snow_sparkle_emit = glint_tint * spark * 2.95;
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

	// Tactile multi-scale micro normal relief so low sunlight & aurora graze surface detail
	float eps = 0.22;
	float h_mid = detail_n * 0.45 + fine_tuft * 0.35 + med_n * 0.20;
	float h_dx = (value_noise((v_world_pos.xz + vec2(eps, 0.0)) * 1.15) * 0.45 + value_noise((v_world_pos.xz + vec2(eps, 0.0)) * 4.6) * 0.35 + fbm((v_world_pos.xz + vec2(eps, 0.0)) * 0.34) * 0.20) - h_mid;
	float h_dz = (value_noise((v_world_pos.xz + vec2(0.0, eps)) * 1.15) * 0.45 + value_noise((v_world_pos.xz + vec2(0.0, eps)) * 4.6) * 0.35 + fbm((v_world_pos.xz + vec2(0.0, eps)) * 0.34) * 0.20) - h_mid;
	float bump_strength = mix(0.55, 0.92, rock_mask);
	vec3 bump = normalize(vec3(-h_dx * bump_strength, 1.0, -h_dz * bump_strength));
	NORMAL = normalize(NORMAL + (bump - vec3(0.0, 1.0, 0.0)) * 0.42);

	ALBEDO = albedo;
	EMISSION = snow_sparkle_emit;
	ROUGHNESS = clamp(rough, 0.18, 0.98);
	SPECULAR = mix(0.28, 0.6, wet_band);
}
