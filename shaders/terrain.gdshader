shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform float water_level = 2.0;
uniform float height_scale = 34.0;
uniform float terrain_length = 2400.0;
uniform float snow_bias = 0.0;
uniform float caustic_intensity = 0.55;
uniform float snow_glitter_intensity = 1.0;
uniform float rain_wetness = 0.0;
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

// Evaluates a single layer of jittered pinpoint ice-crystal mirror facets lying flush on the snow surface.
// Returns (intensity, spectral_phase) so each crystal catches the real sun/moon half-vector cleanly.
vec2 snow_glint_layer(vec3 world_pos, vec3 wn, vec3 half_vec, float scale, float dot_radius, float sharpness, float seed_offset, float time_val) {
	vec3 p = world_pos * scale + seed_offset;
	vec3 cell = floor(p);
	vec3 f = fract(p) - 0.5;
	vec3 rnd = hash33(cell);
	vec3 rnd2 = hash33(cell + 19.37);

	// Random sub-cell offset projected onto the surface tangent plane so glints are tiny crisp dots, never square blocks
	vec3 jitter = (rnd - 0.5) * 0.62;
	vec3 delta = f - jitter;
	vec3 tangent_delta = delta - wn * dot(delta, wn);
	float d = length(tangent_delta);
	float pin = 1.0 - smoothstep(dot_radius * 0.12, dot_radius, d);
	if (pin <= 0.001) {
		return vec2(0.0, 0.0);
	}

	// Random hexagonal ice-platelet micro-normal tilted organically around the snow surface normal
	vec3 rand_dir = normalize(vec3(rnd2.x - 0.5, rnd2.y - 0.5, rnd2.z - 0.5) + 0.0001);
	vec3 micro_n = normalize(mix(wn, rand_dir, 0.78));

	// Razor-sharp optical specular reflection + subtle crystalline rim scintillation
	float align = max(dot(micro_n, half_vec), 0.0);
	float glint = pow(align, sharpness);
	// Very gentle atmospheric twinkle so stationary views still breathe subtly without blinking like LEDs
	float breath = 0.76 + 0.24 * sin(time_val * (2.2 + rnd.x * 3.4) + rnd2.y * 28.0);
	// Generous crystal density so sunlit and moonlit snowfields burst with lively pinpoint sparkles
	float density = smoothstep(0.10, 0.72, rnd.z);
	return vec2(pin * glint * breath * density, rnd2.x);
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

	// Domain-warped macro noise so grass, earth, heather & rock sweep in natural organic tongues (never round blobs!)
	vec2 warp_q = vec2(fbm(v_world_pos.xz * 0.032 + vec2(11.3, 4.7)), fbm(v_world_pos.xz * 0.032 + vec2(-6.1, 19.2))) - 0.5;
	vec2 wp = v_world_pos.xz + warp_q * 24.0;

	float macro_n = fbm(wp * 0.042);
	float patch_n = fbm(wp * 0.095 + vec2(7.3, -4.1));
	float biome_shift = fbm(wp * 0.0085 + vec2(3.7, -2.1));
	float med_n = fbm(wp * 0.28);
	float detail_n = value_noise(v_world_pos.xz * 1.35);
	// High-frequency crisp grass fiber + fine grit grain so close-ups look genuinely textured
	float fiber_n = value_noise(vec2(v_world_pos.x * 9.5 + med_n * 2.2, v_world_pos.z * 3.8)) * 0.5 + value_noise(v_world_pos.xz * 14.5) * 0.5;
	float fine_tuft = value_noise(v_world_pos.xz * 4.6) * 0.55 + fiber_n * 0.45;
	float pebble_cell = 1.0 - smoothstep(0.16, 0.52, voronoi_edge(v_world_pos.xz * 1.85));
	float micro_pebble = 1.0 - smoothstep(0.14, 0.44, voronoi_edge(v_world_pos.xz * 4.4 + 9.2));
	float sand_ripple = sin(v_world_pos.x * 1.45 + v_world_pos.z * 0.92 + med_n * 3.8) * 0.5 + 0.5;

	float cliff_n = triplanar_noise(v_world_pos, wn, 0.14);
	float cliff_fine = triplanar_noise(v_world_pos, wn, 0.72);
	float rock_crack = smoothstep(0.28, 0.72, voronoi_edge(vec2(v_world_pos.x + v_world_pos.z, v_world_pos.y * 1.4) * 0.38));
	float strata = sin(h * 0.95 + cliff_n * 4.2) * 0.5 + 0.5;

	// Latitude climate progression:
	//   Leg 1 (approaching North Pole): lush green -> golden autumn -> russet late autumn -> deep winter
	//   Leg 2 (past North Pole):        deep winter -> early spring thaw -> blossom spring -> lush green harbor!
	float leg_len = max(terrain_length, 1.0);
	float dist_from_south = terrain_length * 0.5 - v_world_pos.z;
	float is_spring_leg = smoothstep(leg_len - 24.0, leg_len + 24.0, dist_from_south);
	float north_t = (dist_from_south <= leg_len)
		? clamp(dist_from_south / leg_len, 0.0, 1.0)
		: clamp(1.0 - (dist_from_south - leg_len) / leg_len, 0.0, 1.0);
	float arctic_t = smoothstep(0.34, 0.72, north_t);
	float autumn_t = smoothstep(0.14, 0.27, north_t) * (1.0 - is_spring_leg);
	float late_autumn_t = smoothstep(0.28, 0.42, north_t) * (1.0 - is_spring_leg);
	float early_spring_t = smoothstep(0.46, 0.72, north_t) * is_spring_leg;
	float spring_bloom_t = smoothstep(0.10, 0.48, north_t) * (1.0 - smoothstep(0.56, 0.78, north_t)) * is_spring_leg;
	float early_frost_t = smoothstep(0.30, 0.52, north_t);

	// Triplanar-style stratified cliff rock with crevices & alpine lichen
	vec3 rock_col = mix(rock_dark_color, rock_light_color, clamp(cliff_n * 0.58 + strata * 0.28 + cliff_fine * 0.24, 0.0, 1.0));
	rock_col *= mix(0.72, 1.10, rock_crack);
	vec3 warm_slate = vec3(0.36, 0.33, 0.29);
	rock_col = mix(rock_col, warm_slate, smoothstep(0.35, 0.75, patch_n) * (1.0 - arctic_t) * 0.38);
	// Subtle moss & pale lichen tint on gentler mid-altitude rock ledges
	float moss_mask = smoothstep(0.46, 0.10, slope) * smoothstep(28.0, 6.0, h_rel) * smoothstep(0.4, 2.8, h_rel) * (1.0 - arctic_t * 0.65);
	rock_col = mix(rock_col, grass_lush_color * 0.74, moss_mask * (0.28 + 0.32 * med_n));
	float lichen_mask = smoothstep(0.58, 0.84, cliff_fine) * smoothstep(0.55, 0.18, slope) * smoothstep(4.0, 22.0, h_rel);
	rock_col = mix(rock_col, vec3(0.48, 0.50, 0.40), lichen_mask * 0.34);

	// Seasonal ground palettes:
	// 1) Lush vibrant spring/summer green south
	vec3 lush_emerald = mix(vec3(0.14, 0.34, 0.09), vec3(0.25, 0.46, 0.13), clamp(v_moisture * 0.45 + fine_tuft * 0.55, 0.0, 1.0));
	vec3 lush_meadow = mix(vec3(0.22, 0.39, 0.12), vec3(0.35, 0.48, 0.15), smoothstep(0.25, 0.80, macro_n));
	// 2) Warm golden-amber & copper autumn mid-lands
	vec3 autumn_gold = mix(vec3(0.52, 0.38, 0.11), vec3(0.66, 0.46, 0.14), smoothstep(0.22, 0.82, macro_n));
	vec3 autumn_copper = mix(vec3(0.48, 0.24, 0.10), vec3(0.58, 0.32, 0.13), detail_n * 0.5 + patch_n * 0.5);
	// 3) Late autumn fallen leaves, muted russet earth & crisp white frost dusting
	vec3 late_russet = mix(vec3(0.28, 0.19, 0.12), vec3(0.40, 0.27, 0.16), detail_n * 0.6 + med_n * 0.4);
	vec3 earth_loam = mix(vec3(0.20, 0.14, 0.09), vec3(0.34, 0.25, 0.16), clamp(detail_n * 0.6 + med_n * 0.4, 0.0, 1.0));
	vec3 gravel_col = mix(vec3(0.30, 0.27, 0.23), vec3(0.50, 0.46, 0.40), micro_pebble * 0.6 + detail_n * 0.4);
	vec3 frost_dust = vec3(0.76, 0.82, 0.90);

	// Blend sweeping summer meadows -> golden/copper autumn -> earthy russet late autumn!
	float lush_mix = smoothstep(0.24, 0.76, v_moisture * 0.52 + macro_n * 0.30 + biome_shift * 0.22);
	vec3 grass_col = mix(lush_meadow, lush_emerald, lush_mix);

	// Vivid golden & copper autumn blanket creeping organically with patch noise
	float autumn_patch = clamp(autumn_t * (0.65 + 0.55 * patch_n), 0.0, 1.0);
	vec3 autumn_col = mix(autumn_gold, autumn_copper, smoothstep(0.32, 0.74, (1.0 - patch_n) * 0.65 + (1.0 - v_moisture) * 0.35));
	grass_col = mix(grass_col, autumn_col, autumn_patch * (1.0 - late_autumn_t * 0.55));

	// Late autumn: muted russet leaf litter & weathered earth dominating before winter snow arrives (Leg 1 only)
	float late_patch = clamp(late_autumn_t * (0.62 + 0.55 * (1.0 - med_n)), 0.0, 1.0);
	grass_col = mix(grass_col, late_russet, late_patch * 0.85);

	// Spring return leg (Leg 2): fresh tender yellow-green shoots, mossy thaw & pastel petal-dusted meadows!
	vec3 spring_shoot = mix(vec3(0.24, 0.48, 0.14), vec3(0.38, 0.58, 0.18), clamp(fine_tuft * 0.55 + v_moisture * 0.45, 0.0, 1.0));
	vec3 spring_thaw_earth = mix(vec3(0.23, 0.34, 0.16), vec3(0.34, 0.44, 0.22), detail_n);
	vec3 petal_dust = mix(vec3(0.92, 0.68, 0.78), vec3(0.98, 0.88, 0.72), patch_n);
	float spring_mix = is_spring_leg * (0.55 + 0.45 * macro_n);
	grass_col = mix(grass_col, spring_shoot, spring_mix * (1.0 - early_spring_t * 0.55));
	grass_col = mix(grass_col, spring_thaw_earth, early_spring_t * (0.45 + 0.35 * (1.0 - med_n)));
	float petal_patch = spring_bloom_t * smoothstep(0.60, 0.84, patch_n * 0.6 + fine_tuft * 0.4);
	grass_col = mix(grass_col, petal_dust, petal_patch * 0.42);

	float earth_mask = smoothstep(0.56, 0.82, 1.0 - med_n + slope * 1.15 - v_moisture * 0.16);
	grass_col = mix(grass_col, earth_loam, earth_mask * (0.58 + 0.30 * late_autumn_t));

	// Scattered gravelly stone ribs & scree poking cleanly through the earthy grass!
	float scree_field = fbm(wp * 0.13 + vec2(-14.2, 8.6));
	float ground_rock_mask = smoothstep(0.58, 0.78, scree_field + slope * 0.92 + (detail_n - 0.5) * 0.18);
	vec3 scree_col = mix(gravel_col, rock_col, smoothstep(0.25, 0.75, pebble_cell * 0.55 + cliff_fine * 0.45));
	grass_col = mix(grass_col, scree_col, ground_rock_mask * 0.86);

	// Delicate early-winter ground frost lacing late-autumn grass & shadows before heavy snow takes over
	float frost_mask = early_frost_t * smoothstep(0.34, 0.74, fine_tuft * 0.55 + (1.0 - med_n) * 0.45) * (1.0 - ground_rock_mask * 0.55);
	grass_col = mix(grass_col, frost_dust, frost_mask * 0.62);

	// Crisp micro-contrast: tufted grass blades & fine soil flecks
	grass_col *= mix(0.76, 1.22, detail_n * 0.42 + fine_tuft * 0.58);
	grass_col = mix(grass_col, gravel_col * 1.08, micro_pebble * earth_mask * 0.35);

	// Shoreline sand with wave ripples & speckled wet pebbles
	vec3 sand_col = mix(deep_sand_color * 0.90, deep_sand_color * 1.14, sand_ripple * 0.55 + detail_n * 0.45);
	vec3 pebble_col = mix(vec3(0.28, 0.26, 0.24), vec3(0.52, 0.49, 0.43), detail_n);
	sand_col = mix(sand_col, pebble_col, pebble_cell * 0.42);
	float wet_band = 1.0 - smoothstep(-0.4, 1.75, h_rel);
	sand_col = mix(sand_col, wet_sand_color * mix(0.85, 1.12, pebble_cell), wet_band);

	// Blend sand -> grass by height above water
	float grass_height_mask = smoothstep(0.75, 3.1, h_rel + (macro_n - 0.5) * 1.4);
	vec3 albedo = mix(sand_col, grass_col, grass_height_mask);

	// Blend rock by slope and high altitude (shifted organically by biome noise + north climb)
	float rock_slope_mask = smoothstep(0.14, 0.38, slope + (cliff_n - 0.5) * 0.10);
	float high_rock_mask = smoothstep(height_scale * 0.40, height_scale * 0.60, h_rel + (macro_n - 0.3) * 6.0 + (biome_shift - 0.5) * 18.0);
	float rock_mask = clamp(max(rock_slope_mask, high_rock_mask * 0.85), 0.0, 1.0);
	albedo = mix(albedo, rock_col, rock_mask);

	// Glacial blue ice veining steep ridges & cliffs across the arctic north!
	float ice_elev = smoothstep(mix(height_scale * 0.52, -2.0, arctic_t), mix(height_scale * 0.72, 10.0, arctic_t), h_rel + (macro_n - 0.5) * 10.0);
	float glacier_mask = smoothstep(0.32, 0.78, arctic_t) * ice_elev * smoothstep(0.14, 0.48, slope + (cliff_n - 0.5) * 0.14);
	vec3 glacier_deep = vec3(0.28, 0.62, 0.88);
	vec3 glacier_bright = vec3(0.76, 0.93, 1.0);
	vec3 glacier_col = mix(glacier_deep, glacier_bright, clamp(cliff_fine * 0.55 + strata * 0.35 + rock_crack * 0.25, 0.0, 1.0));
	albedo = mix(albedo, glacier_col, glacier_mask * 0.92);

	// Snowline stays high through lush green & brief autumn, then plunges fast across 0.32..0.62 into vast snowy Christmas hills!
	float local_snow_base = mix(height_scale * 0.56, -3.5, smoothstep(0.32, 0.62, north_t)) - snow_bias * height_scale;
	float snow_elev = smoothstep(local_snow_base, local_snow_base + 18.0, h_rel + (macro_n - 0.5) * 11.0 + (biome_shift - 0.5) * 16.0);
	float snow_slope = 1.0 - smoothstep(0.34, mix(0.62, 0.72, arctic_t), slope);
	float snow_mask = snow_elev * snow_slope * (1.0 - glacier_mask * 0.65);
	float snow_drift = sin(v_world_pos.x * 0.42 - v_world_pos.z * 0.28 + macro_n * 4.5) * 0.5 + 0.5;
	vec3 snow_shadow_tint = mix(vec3(0.74, 0.82, 0.96), vec3(0.66, 0.80, 0.98), arctic_t);
	vec3 snow_tex_col = mix(snow_shadow_tint, snow_color * 1.04, clamp(snow_drift * 0.55 + fine_tuft * 0.45, 0.0, 1.0));
	albedo = mix(albedo, snow_tex_col, snow_mask);

	// Refined physical ground snow glitter: lively jittered pinpoint ice-crystal reflections driven by real sun/moon angle!
	vec3 snow_sparkle_emit = vec3(0.0);
	if (snow_mask > 0.02 && snow_glitter_intensity > 0.01) {
		float cam_dist = distance(CAMERA_POSITION_WORLD, v_world_pos);
		float dist_fade = 1.0 - smoothstep(75.0, 195.0, cam_dist);
		if (dist_fade > 0.005) {
			vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
			vec3 sun_dir_n = normalize(sun_direction);
			// Smoothly switch active sparkle light from Sun to Moon across twilight
			float day_blend = smoothstep(-0.08, 0.18, sun_dir_n.y);
			vec3 active_light = normalize(mix(-sun_dir_n, sun_dir_n, day_blend));
			vec3 half_vec = normalize(view_dir + active_light);

			// Light-facing snow sparkles aggressively; deep shadowed sides stay calm cool blue
			float ndotl = max(dot(wn, active_light), 0.0);
			float light_mask = smoothstep(-0.04, 0.24, ndotl);
			float light_power = mix(0.58, 1.0, day_blend) * light_mask;

			if (light_power > 0.01) {
				// 1. Fine close-up sugar-grain diamond dust right around the traveler
				float near_fade = 1.0 - smoothstep(12.0, 38.0, cam_dist);
				vec2 g_near = vec2(0.0);
				if (near_fade > 0.01) {
					g_near = snow_glint_layer(v_world_pos, wn, half_vec, 23.0, 0.28, 54.0, 0.0, TIME);
					g_near.x *= near_fade * 2.9;
				}

				// 2. Crisp mid-range crystalline flecks dancing across sunlit snow drifts
				float mid_fade = (1.0 - smoothstep(38.0, 96.0, cam_dist)) * smoothstep(2.0, 8.0, cam_dist);
				vec2 g_mid = vec2(0.0);
				if (mid_fade > 0.01) {
					g_mid = snow_glint_layer(v_world_pos, wn, half_vec, 10.5, 0.25, 42.0, 17.31, TIME * 0.9);
					g_mid.x *= mid_fade * 2.65;
				}

				// 3. Lively distant sunlit hillside shimmer across alpine ridges
				float far_fade = (1.0 - smoothstep(82.0, 185.0, cam_dist)) * smoothstep(16.0, 36.0, cam_dist);
				vec2 g_far = vec2(0.0);
				if (far_fade > 0.01) {
					g_far = snow_glint_layer(v_world_pos, wn, half_vec, 4.8, 0.23, 34.0, 41.7, TIME * 0.72);
					g_far.x *= far_fade * 2.1;
				}

				float spark = (g_near.x + g_mid.x + g_far.x) * light_power * snow_mask * dist_fade * snow_glitter_intensity;

				// Aggressive crisp icy frost sheen + grazing Fresnel reflection across sunlit snow
				float fresnel = pow(1.0 - max(dot(wn, view_dir), 0.0), 3.0);
				float frost_sheen = (pow(max(dot(wn, half_vec), 0.0), 18.0) * 0.36 + fresnel * 0.14) * light_power * snow_mask * dist_fade * snow_glitter_intensity;

				// White-forward sparkle tinted by real light color with lively subtle prismatic fire
				float prism = fract(g_near.y * 0.55 + g_mid.y * 0.35 + g_far.y * 0.25);
				vec3 light_tint = mix(vec3(0.78, 0.88, 1.0), mix(vec3(1.0, 0.99, 0.96), sun_color, 0.30), day_blend);
				vec3 spectral = mix(vec3(0.80, 0.96, 1.0), vec3(1.0, 0.92, 0.78), smoothstep(0.22, 0.70, prism));
				spectral = mix(spectral, vec3(0.99, 0.85, 1.0), smoothstep(0.76, 1.0, prism) * 0.55);
				vec3 glint_tint = mix(light_tint, spectral, 0.42);

				snow_sparkle_emit = glint_tint * (spark * 6.4 + frost_sheen);
			}
		}
	}

	// Roughness per surface type (varied soil/grass/rock sheen + crisp icy snow & glacier glazes!)
	float meadow_rough = mix(0.86, 0.95, earth_mask);
	meadow_rough = mix(meadow_rough, 0.68, ground_rock_mask);
	float rough = mix(meadow_rough, 0.28, wet_band * smoothstep(0.65, 0.1, rock_mask));
	rough = mix(rough, 0.86, rock_mask * (1.0 - wet_band));
	rough = mix(rough, 0.30, snow_mask);
	rough = mix(rough, 0.16, glacier_mask);

	// Rain-soaked terrain sheen: darker saturated soil/grass/stone + reflective puddle pockets on flat ground!
	float eff_rain_wet = clamp(rain_wetness, 0.0, 1.0) * (1.0 - snow_mask * 0.88);
	float puddle_mask = 0.0;
	if (eff_rain_wet > 0.01) {
		albedo *= mix(1.0, 0.72, eff_rain_wet);
		float puddle_n = value_noise(v_world_pos.xz * 0.22 + vec2(3.1, -5.4));
		puddle_mask = smoothstep(0.54, 0.78, puddle_n) * smoothstep(0.86, 0.98, wn.y) * eff_rain_wet * smoothstep(0.05, 0.85, h_rel);
		rough = mix(rough, 0.26, eff_rain_wet * 0.82);
		rough = mix(rough, 0.055, puddle_mask);
	}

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
	float bump_strength = mix(mix(0.68, 1.05, ground_rock_mask), 1.12, rock_mask);
	vec3 bump = normalize(vec3(-h_dx * bump_strength, 1.0, -h_dz * bump_strength));
	NORMAL = normalize(NORMAL + (bump - vec3(0.0, 1.0, 0.0)) * 0.52);

	ALBEDO = albedo;
	EMISSION = snow_sparkle_emit;
	ROUGHNESS = clamp(rough, 0.055, 0.98);
	SPECULAR = mix(mix(mix(0.28, 0.6, wet_band), 0.78, eff_rain_wet), 0.94, max(max(snow_mask, glacier_mask), puddle_mask));
}
