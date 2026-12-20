shader_type spatial;
render_mode blend_mix, unshaded, cull_front, depth_test_disabled, depth_draw_never;

uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap, repeat_disable;

uniform vec3 box_half_extents = vec3(120.0, 48.0, 120.0);
uniform vec3 cloud_center_world = vec3(0.0, 160.0, 0.0);
uniform vec3 sun_direction = vec3(0.4, 0.35, 0.8);
uniform vec3 sun_color : source_color = vec3(1.0, 0.82, 0.56);
uniform vec3 lit_color : source_color = vec3(1.0, 0.96, 0.92);
uniform vec3 shadow_color : source_color = vec3(0.24, 0.30, 0.44);
uniform float sun_energy = 1.6;

uniform float density = 0.75;
uniform float coverage = 0.52;
uniform float storm_darkness = 0.0;
uniform float lightning_flash = 0.0;
uniform float noise_seed = 0.0;
uniform float opacity_mul = 1.0;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float noise3d(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);

	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));

	float nx00 = mix(n000, n100, u.x);
	float nx10 = mix(n010, n110, u.x);
	float nx01 = mix(n001, n101, u.x);
	float nx11 = mix(n011, n111, u.x);
	float nxy0 = mix(nx00, nx10, u.y);
	float nxy1 = mix(nx01, nx11, u.y);
	return mix(nxy0, nxy1, u.z);
}

float fbm3d(vec3 p) {
	float v = 0.0;
	float a = 0.52;
	for (int i = 0; i < 4; i++) {
		v += a * noise3d(p);
		p = p * 2.07 + vec3(13.1, 7.7, -9.3);
		a *= 0.48;
	}
	return v;
}

float sample_cloud_density(vec3 local_p) {
	// Normalized coordinates inside cloud bounding box [-1..1]
	vec3 q = local_p / max(box_half_extents, vec3(0.01));
	float r_xz = length(q.xz);

	// Natural cumulus vertical profile: broad flat condensation base, soaring billowing turrets!
	float base_cut = smoothstep(-0.92, -0.52, q.y);
	float top_cut = 1.0 - smoothstep(0.08, 0.96, q.y);
	// Taper top narrower than broad base (classic realistic cumulus / nimbus anvil shape)
	float width_limit = mix(1.02, 0.68, clamp(q.y * 0.5 + 0.5, 0.0, 1.0));
	float radial_mask = 1.0 - smoothstep(width_limit * 0.42, width_limit, r_xz);
	float shape = base_cut * top_cut * radial_mask;
	if (shape <= 0.002) {
		return 0.0;
	}

	// Internal rolling boiling 3D cloud turbulence
	vec3 np = local_p * 0.018 + vec3(noise_seed * 17.3 + TIME * 0.04, -TIME * 0.015, noise_seed * 9.7 - TIME * 0.025);
	float n_macro = fbm3d(np);
	float n_detail = noise3d(np * 2.9 + vec3(TIME * 0.05, 0.0, -TIME * 0.04));
	float raw = n_macro * 0.78 + n_detail * 0.22;

	float threshold = mix(0.68, 0.30, clamp(coverage, 0.0, 1.0));
	float d = smoothstep(threshold - 0.16, threshold + 0.28, raw + shape * 0.52 - 0.26);
	return d * shape * density;
}

vec2 intersect_box(vec3 ro, vec3 rd, vec3 half_ext) {
	vec3 inv_d = 1.0 / rd;
	vec3 t0 = (-half_ext - ro) * inv_d;
	vec3 t1 = (half_ext - ro) * inv_d;
	vec3 tmin = min(t0, t1);
	vec3 tmax = max(t0, t1);
	float t_near = max(max(tmin.x, tmin.y), tmin.z);
	float t_far = min(min(tmax.x, tmax.y), tmax.z);
	return vec2(t_near, t_far);
}

float henyey_greenstein(float cos_theta, float g) {
	float g2 = g * g;
	return (1.0 - g2) / max(4.0 * 3.14159265 * pow(max(1.0 + g2 - 2.0 * g * cos_theta, 0.001), 1.5), 0.001);
}

float get_scene_linear_depth(vec2 uv, mat4 inv_proj) {
	float raw = texture(depth_texture, uv).r;
	vec3 ndc = vec3(uv * 2.0 - 1.0, raw);
	vec4 vp = inv_proj * vec4(ndc, 1.0);
	vp.xyz /= max(vp.w, 0.00001);
	return length(vp.xyz);
}

void fragment() {
	vec3 ro_world = CAMERA_POSITION_WORLD;
	vec3 rd_world = normalize((INV_VIEW_MATRIX * vec4(VIEW * -1.0, 0.0)).xyz);

	// Ray in cloud local space (centered at cloud_center_world)
	vec3 ro = ro_world - cloud_center_world;
	vec2 hit = intersect_box(ro, rd_world, box_half_extents);
	float t_near = max(hit.x, 0.0);
	float t_far = hit.y;

	// Stop cleanly at opaque mountains so clouds wrap smoothly around peaks!
	float scene_dist = get_scene_linear_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	t_far = min(t_far, scene_dist);

	if (t_far <= t_near) {
		discard;
	}

	int STEPS = 18;
	float march_len = t_far - t_near;
	float step_size = march_len / float(STEPS);

	// Per-pixel jitter eliminates slicing/banding lines
	float jitter = hash21(FRAGCOORD.xy);
	float t = t_near + step_size * jitter;

	vec3 l_dir = normalize(sun_direction);
	float cos_theta = dot(rd_world, l_dir);
	float sun_up = smoothstep(-0.10, 0.14, l_dir.y);
	// Dual-lobe HG phase for crisp glowing silver/golden linings AND soft diffuse scatter
	float hg = mix(henyey_greenstein(cos_theta, -0.22), henyey_greenstein(cos_theta, 0.68), 0.72);
	float forward_boost = clamp(hg * 2.2, 0.35, 2.8) * sun_up;

	// Storm darkening shifts cloud undersides into brooding slate-blue/charcoal
	vec3 storm_col = vec3(0.11, 0.14, 0.21) * (0.48 + 0.52 * clamp(sun_energy * 0.42, 0.22, 1.0));
	vec3 c_lit = mix(lit_color, lit_color * 0.56 + storm_col * 0.44, storm_darkness * 0.78);
	vec3 c_shadow = mix(shadow_color, storm_col, storm_darkness * 0.88);

	float transmittance = 1.0;
	vec3 accum_light = vec3(0.0);

	for (int i = 0; i < 18; i++) {
		vec3 p = ro + rd_world * t;
		float d = sample_cloud_density(p);
		if (d > 0.002) {
			// Lightweight 3-step self-shadow march toward the sun
			float sun_occ = 0.0;
			vec3 sp = p;
			float sun_step = box_half_extents.y * 0.28;
			for (int j = 0; j < 3; j++) {
				sp += l_dir * sun_step;
				sun_occ += sample_cloud_density(sp) * 0.85;
			}
			float height_t = clamp((p.y / box_half_extents.y) * 0.5 + 0.5, 0.0, 1.0);
			float light_energy_s = exp(-sun_occ * 1.45) * (0.38 + 0.62 * height_t);

			vec3 sample_col = mix(c_shadow, c_lit, clamp(light_energy_s * 1.15, 0.0, 1.0));
			sample_col += sun_color * exp(-sun_occ * 1.9) * forward_boost * 0.28 * clamp(sun_energy, 0.08, 1.7);

			// Internal storm lightning glow!
			if (lightning_flash > 0.01) {
				float bolt_core = 1.0 - smoothstep(0.0, 0.85, length(p / box_half_extents));
				sample_col += vec3(0.76, 0.88, 1.0) * lightning_flash * bolt_core * 4.2;
			}

			float alpha_step = 1.0 - exp(-d * step_size * 0.052);
			accum_light += transmittance * sample_col * alpha_step;
			transmittance *= (1.0 - alpha_step);

			if (transmittance < 0.02) {
				break;
			}
		}
		t += step_size;
	}

	float final_alpha = (1.0 - transmittance) * opacity_mul;
	if (final_alpha < 0.008) {
		discard;
	}

	ALBEDO = accum_light / max(1.0 - transmittance, 0.001);
	ALPHA = clamp(final_alpha, 0.0, 0.96);
}
