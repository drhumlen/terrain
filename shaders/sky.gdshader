shader_type sky;

uniform vec3 sun_direction = vec3(0.3, 0.2, 0.9);
uniform vec3 moon_direction = vec3(-0.3, -0.2, -0.9);
uniform vec3 zenith_color : source_color = vec3(0.14, 0.28, 0.58);
uniform vec3 horizon_color : source_color = vec3(0.95, 0.56, 0.34);
uniform vec3 ground_color : source_color = vec3(0.08, 0.09, 0.13);
uniform vec3 sun_tint : source_color = vec3(1.0, 0.78, 0.45);
uniform vec3 cloud_lit_color : source_color = vec3(1.0, 0.72, 0.52);
uniform vec3 cloud_shadow_color : source_color = vec3(0.26, 0.29, 0.42);
uniform float sun_visibility = 1.0;
uniform float star_visibility = 0.0;
uniform float aurora_intensity = 1.2;
uniform float cloud_coverage = 0.48;
uniform float storm_darkness = 0.0;
uniform float lightning_flash = 0.0;
uniform vec2 lightning_dir_xz = vec2(0.0, -1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 5; i++) {
		v += a * noise2d(p);
		p = rot * p * 2.02;
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 sun_dir = normalize(sun_direction);
	vec3 moon_dir = normalize(moon_direction);

	float elev = clamp(dir.y, -1.0, 1.0);
	float sky_t = pow(max(elev, 0.0), 0.48);

	// Smooth sky gradient between horizon and zenith (darkened & desaturated into storm slate when moody)
	vec3 col = mix(horizon_color, zenith_color, sky_t);
	vec3 storm_sky = mix(vec3(0.14, 0.17, 0.24), vec3(0.06, 0.08, 0.13), sky_t) * (0.45 + 0.55 * sun_visibility);
	col = mix(col, storm_sky, storm_darkness * 0.72);

	// Subtle Mie forward-scattering glow concentrated around the sun horizon
	float sun_dot = max(dot(dir, sun_dir), 0.0);
	float mie_broad = pow(sun_dot, 6.0) * 0.36;
	float mie_tight = pow(sun_dot, 48.0) * 0.68;
	float horizon_boost = mix(1.0, 0.35, clamp(elev, 0.0, 1.0));
	col += sun_tint * (mie_broad * horizon_boost + mie_tight) * sun_visibility * (1.0 - storm_darkness * 0.85);

	// Crisp sun disk with soft atmospheric limb halo (softly veiled behind overcast/storm clouds)
	float sun_disk = smoothstep(0.9991, 0.99965, dot(dir, sun_dir));
	float sun_halo = pow(sun_dot, 220.0) * 1.4;
	col += sun_tint * (sun_disk * 8.5 + sun_halo) * sun_visibility * smoothstep(-0.04, 0.05, dir.y) * (1.0 - smoothstep(0.42, 0.86, cloud_coverage) * 0.92);

	// Moon disk & delicate cool halo at blue hour / night
	float moon_dot = max(dot(dir, moon_dir), 0.0);
	float moon_disk = smoothstep(0.99925, 0.99965, dot(dir, moon_dir));
	float moon_halo = pow(moon_dot, 96.0) * 0.25;
	float moon_vis = smoothstep(-0.02, 0.12, moon_dir.y) * smoothstep(0.15, 0.65, star_visibility + 0.25);
	col += vec3(0.76, 0.85, 1.0) * (moon_disk * 2.8 + moon_halo) * moon_vis;

	// Procedural twinkling starfield, deep-space nebulae, and Northern Lights (aurora)
	if (star_visibility > 0.01 && dir.y > -0.02) {
		vec3 star_cell = floor(dir * 260.0);
		float star_rnd = hash31(star_cell);
		float star_bright = smoothstep(0.9952, 0.9999, star_rnd);
		float twinkle = 0.65 + 0.35 * sin(TIME * (1.8 + star_rnd * 4.5) + star_rnd * 62.0);
		float star_fade = smoothstep(0.0, 0.22, dir.y);
		vec3 star_col = mix(vec3(0.82, 0.90, 1.0), vec3(1.0, 0.92, 0.80), hash31(star_cell + 17.3));
		col += star_col * star_bright * twinkle * star_fade * star_visibility * 1.45;

		// Sweeping Milky Way & colorful cosmic nebulae (teal, magenta-rose, royal indigo)
		float band = exp(-pow(dot(dir, normalize(vec3(0.55, 0.42, -0.72))), 2.0) * 10.5);
		vec2 neb_uv = dir.xz * 2.8 + vec2(dir.y * 2.4, -dir.y * 1.6);
		float neb_base = fbm(neb_uv * 1.15);
		float neb_filaments = fbm(neb_uv * 2.65 + vec2(4.2, -1.8));
		float dust_lane = smoothstep(0.32, 0.72, fbm(neb_uv * 1.85 - vec2(1.5, 3.1)));

		vec3 neb_teal = vec3(0.10, 0.46, 0.68);
		vec3 neb_violet = vec3(0.48, 0.18, 0.72);
		vec3 neb_rose = vec3(0.76, 0.24, 0.52);

		float rose_patch = smoothstep(0.46, 0.78, fbm(neb_uv * 0.92 + vec2(11.3, 2.7)));
		float teal_patch = smoothstep(0.42, 0.76, fbm(neb_uv * 1.10 - vec2(6.1, 8.4)));

		vec3 nebula_col = mix(neb_violet, neb_teal, teal_patch * 0.75);
		nebula_col = mix(nebula_col, neb_rose, rose_patch * 0.62);
		float neb_mask = band * smoothstep(0.28, 0.85, neb_base * 0.65 + neb_filaments * 0.45) * (0.45 + 0.55 * dust_lane);
		col += nebula_col * neb_mask * star_fade * star_visibility * 0.82;

		// Faint background starlight glow along the galactic core
		col += vec3(0.18, 0.26, 0.44) * band * neb_base * star_fade * star_visibility * 0.34;

		// Undulating Northern Lights (Aurora Borealis) curtains
		float aurora_vis = smoothstep(0.08, 0.62, star_visibility) * aurora_intensity;
		if (aurora_vis > 0.01 && dir.y > 0.03) {
			vec3 a_total = vec3(0.0);
			float horiz_fade = smoothstep(0.03, 0.24, dir.y) * (1.0 - smoothstep(0.68, 0.98, dir.y));
			// Concentrate gracefully in the northern-to-overhead arc
			float arc_mask = smoothstep(-0.35, 0.55, -dir.z + 0.35);

			for (int layer = 0; layer < 2; layer++) {
				float lf = float(layer);
				vec2 a_uv = vec2(dir.x / (dir.y + 0.26), dir.z / (dir.y + 0.26));
				float t_drift = TIME * (0.045 + lf * 0.018);

				// Sinous curtain warp
				float warp = fbm(a_uv * (0.55 + lf * 0.22) + vec2(t_drift, -t_drift * 0.45));
				float curtain_wave = sin(a_uv.x * (1.8 + lf * 0.7) + warp * 5.2 + TIME * (0.14 + lf * 0.06) + lf * 2.1);
				float ribbon = smoothstep(0.55, 0.98, 1.0 - abs(curtain_wave));

				// Crisp vertical geomagnetic ray striations
				float ray_n = fbm(vec2(a_uv.x * (7.5 + lf * 3.0) + warp * 3.5 + t_drift * 1.4, dir.y * 0.8));
				float rays = smoothstep(0.30, 0.86, ray_n) * (0.55 + 0.45 * sin(a_uv.x * 18.0 + TIME * 0.8 + lf * 3.0));

				// Authentic height gradient: bright emerald base -> cyan mid -> violet/magenta crown
				float h_grad = clamp((dir.y - 0.06 - lf * 0.05) / 0.52, 0.0, 1.0);
				vec3 a_green = vec3(0.08, 0.98, 0.54);
				vec3 a_cyan = vec3(0.10, 0.72, 0.96);
				vec3 a_violet = vec3(0.66, 0.22, 0.98);
				vec3 a_col = mix(a_green, a_cyan, smoothstep(0.05, 0.55, h_grad));
				a_col = mix(a_col, a_violet, smoothstep(0.45, 0.95, h_grad));

				// Soft lower edge falloff + wispy upward fade
				float vertical_shape = smoothstep(0.0, 0.20, h_grad) * (1.0 - smoothstep(0.55, 1.0, h_grad));
				float shimmer = 0.78 + 0.22 * sin(TIME * (0.6 + lf * 0.35) + a_uv.x * 2.4 + lf * 1.7);
				a_total += a_col * ribbon * (0.45 + 0.75 * rays) * vertical_shape * shimmer * (0.85 - lf * 0.22);
			}

			col += a_total * horiz_fade * (0.48 + 0.52 * arc_mask) * aurora_vis * 1.05;
		}
	}

	// Drifting procedural FBM clouds lit by current sun/twilight temperature
	if (dir.y > 0.015) {
		vec2 cloud_uv = dir.xz / (dir.y + 0.16) * 0.85;
		cloud_uv += vec2(TIME * 0.008, -TIME * 0.005);
		float c_base = fbm(cloud_uv * 1.35);
		float c_detail = fbm(cloud_uv * 3.1 - vec2(TIME * 0.011, TIME * 0.004));
		float density = smoothstep(1.0 - cloud_coverage - 0.12, 1.0 - cloud_coverage + 0.26, c_base * 0.72 + c_detail * 0.28);

		// Approximate forward lighting toward sun for glowing silver/golden cloud rims
		float c_lit_sample = fbm(cloud_uv * 1.35 + sun_dir.xz * 0.09);
		float self_shade = clamp((c_base - c_lit_sample) * 3.2 + 0.52, 0.0, 1.0);
		float sun_rim = pow(sun_dot, 5.0) * (1.0 - density * 0.45) * (1.0 - storm_darkness * 0.82);
		vec3 storm_lit = vec3(0.24, 0.28, 0.36) * (0.42 + 0.58 * sun_visibility);
		vec3 storm_shd = vec3(0.06, 0.08, 0.13) * (0.35 + 0.65 * sun_visibility);
		vec3 eff_lit = mix(cloud_lit_color, storm_lit, storm_darkness * 0.85);
		vec3 eff_shd = mix(cloud_shadow_color, storm_shd, storm_darkness * 0.92);
		vec3 c_col = mix(eff_shd, eff_lit, self_shade * 0.85 + 0.15);
		c_col += sun_tint * sun_rim * 0.55 * sun_visibility;

		// Electric blue-white lightning flash blooming inside the storm deck toward the strike!
		if (lightning_flash > 0.01) {
			float bolt_align = max(dot(normalize(dir.xz + vec2(0.0001)), normalize(lightning_dir_xz)), 0.0);
			float flash_spread = 0.28 + pow(bolt_align, 3.0) * 0.95;
			c_col += vec3(0.70, 0.85, 1.0) * lightning_flash * flash_spread * (0.55 + 0.85 * c_base) * 1.45;
		}

		float horizon_fade = smoothstep(0.015, 0.20, dir.y);
		col = mix(col, c_col, density * horizon_fade * mix(0.78, 0.96, storm_darkness));
	}

	// Global sky sheet-lightning glow during strikes
	if (lightning_flash > 0.01 && dir.y > -0.05) {
		float b_align = max(dot(normalize(dir.xz + vec2(0.0001)), normalize(lightning_dir_xz)), 0.0);
		col += vec3(0.54, 0.72, 1.0) * lightning_flash * (0.22 + pow(b_align, 2.5) * 0.65) * 0.85;
	}

	// Subtle ground hemisphere blend below horizon for clean reflections
	if (dir.y < 0.0) {
		col = mix(horizon_color * 0.55, ground_color, smoothstep(0.0, -0.35, dir.y));
	}

	COLOR = col;
}
