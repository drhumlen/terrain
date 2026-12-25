shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, specular_schlick_ggx;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap, repeat_disable;

uniform vec3 shallow_color : source_color = vec3(0.11, 0.44, 0.46);
uniform vec3 deep_color : source_color = vec3(0.02, 0.09, 0.17);
uniform vec3 cold_shallow_color : source_color = vec3(0.14, 0.42, 0.64);
uniform vec3 cold_deep_color : source_color = vec3(0.02, 0.10, 0.28);
uniform vec3 warm_shallow_color : source_color = vec3(0.14, 0.46, 0.28);
uniform vec3 warm_deep_color : source_color = vec3(0.03, 0.16, 0.12);
uniform vec3 sky_horizon_color : source_color = vec3(0.62, 0.76, 0.92);
uniform vec3 sky_zenith_color : source_color = vec3(0.18, 0.36, 0.65);
uniform vec3 sun_direction = vec3(0.3, 0.5, 0.8);
uniform vec3 sun_color : source_color = vec3(1.0, 0.86, 0.65);
uniform float sun_energy = 1.0;

uniform float wave_height = 0.34;
uniform float wave_speed = 0.72;
uniform float refraction_strength = 0.055;
uniform float chromatic_aberration = 0.004;
uniform float clarity_depth = 6.5;
uniform float foam_width = 0.65;
uniform float rain_intensity = 0.65;
uniform vec3 beer_absorption = vec3(0.42, 0.16, 0.10);
// Live dynamic impact ripples: xy = world xz, z = age (sec), w = strength (scales with size & speed)
uniform vec4 impact_ripples[8];
uniform float ripple_count = 0.0;

varying vec3 v_world_pos;
varying float v_wave_h;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	// Quintic C2 smoothstep removes subtle grid/square creasing in normals!
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float wave_fbm(vec2 p, float t) {
	// Blend non-orthogonal directional swells + rotated C2 noise octaves for silky organic water
	float swell = 0.0;
	swell += sin(dot(p, vec2(0.83, 0.55)) * 0.19 + t * wave_speed * 1.15) * 0.30;
	swell += sin(dot(p, vec2(-0.41, 0.91)) * 0.27 - t * wave_speed * 0.92) * 0.22;
	swell += sin(dot(p, vec2(0.27, -0.96)) * 0.43 + t * wave_speed * 1.45) * 0.12;
	swell += sin(dot(p, vec2(-0.92, -0.39)) * 0.61 - t * wave_speed * 1.28) * 0.07;

	mat2 rot1 = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	mat2 rot2 = mat2(vec2(0.54, -0.84), vec2(0.84, 0.54));

	float n = 0.0;
	vec2 q = p * 0.22 + vec2(0.32, 0.19) * t * wave_speed;
	n += 0.50 * noise2d(q);
	q = rot1 * q * 1.93 + vec2(-0.27, 0.41) * t * wave_speed;
	n += 0.28 * noise2d(q);
	q = rot2 * q * 2.07 + vec2(0.38, -0.22) * t * wave_speed;
	n += 0.14 * noise2d(q);
	q = rot1 * q * 1.89 - vec2(0.19, 0.31) * t * wave_speed;
	n += 0.08 * noise2d(q);

	return n * 0.68 + (swell * 0.5 + 0.5) * 0.32;
}

vec3 compute_wave_normal(vec2 xz, float t) {
	float eps = 0.22;
	float h0 = wave_fbm(xz, t);
	float hx = wave_fbm(xz + vec2(eps, 0.0), t);
	float hz = wave_fbm(xz + vec2(0.0, eps), t);
	float strength = 0.82 + wave_height * 3.6;
	return normalize(vec3((h0 - hx) * strength / eps, 1.0, (h0 - hz) * strength / eps));
}

// Returns true radial normal offset (xy) for circular expanding raindrop ripples
vec2 rain_ripple_normal(vec2 p, float t, float scale) {
	vec2 gp = p * scale;
	vec2 cell = floor(gp);
	vec2 local = fract(gp) - 0.5;
	vec2 rnd = hash22(cell);
	float phase = fract(t * (0.68 + rnd.x * 0.42) + rnd.y);
	vec2 center = (rnd - 0.5) * 0.48;
	vec2 diff = local - center;
	float d = length(diff);
	float ring_r = phase * 0.46;
	float dist_to_ring = d - ring_r;
	float ring = exp(-dist_to_ring * dist_to_ring * 260.0) * sin(dist_to_ring * 48.0);
	float env = (1.0 - phase) * smoothstep(0.0, 0.08, phase) * smoothstep(0.48, 0.26, d);
	vec2 dir = d > 0.001 ? diff / d : vec2(0.0);
	return dir * ring * env;
}

float get_view_depth(vec2 uv, mat4 inv_proj) {
	float depth_raw = texture(depth_texture, uv).r;
	vec3 ndc = vec3(uv * 2.0 - 1.0, depth_raw);
	vec4 view_pos = inv_proj * vec4(ndc, 1.0);
	view_pos.xyz /= max(view_pos.w, 0.00001);
	return -view_pos.z;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Rich rolling non-axis-aligned ocean/lake waves
	float w = 0.0;
	w += sin(dot(wp.xz, vec2(0.83, 0.55)) * 0.14 + TIME * wave_speed * 1.25) * 0.58;
	w += sin(dot(wp.xz, vec2(-0.46, 0.89)) * 0.21 - TIME * wave_speed * 0.96) * 0.38;
	w += sin(dot(wp.xz, vec2(0.31, -0.95)) * 0.31 + TIME * wave_speed * 1.48) * 0.22;
	w += sin(dot(wp.xz, vec2(-0.88, -0.47)) * 0.44 - TIME * wave_speed * 1.12) * 0.12;
	VERTEX.y += w * wave_height;
	v_wave_h = w;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float surface_depth = -VERTEX.z;

	// Dual-layer animated wave normal in world space -> view space
	vec3 world_n = compute_wave_normal(v_world_pos.xz, TIME);

	// True circular radial raindrop splash ripples on the lake & pond surfaces
	if (rain_intensity > 0.02) {
		vec2 rip_n = rain_ripple_normal(v_world_pos.xz, TIME, 0.46)
			+ rain_ripple_normal(v_world_pos.xz + vec2(7.3, -4.1), TIME * 1.07, 0.74) * 0.80
			+ rain_ripple_normal(v_world_pos.xz + vec2(-13.7, 9.4), TIME * 1.21, 1.18) * 0.55;
		float rip_dist_fade = 1.0 - smoothstep(28.0, 96.0, surface_depth);
		world_n = normalize(world_n + vec3(rip_n.x, 0.0, rip_n.y) * rain_intensity * rip_dist_fade * 0.58);
	}

	// Dynamic impact ripples from player splashing/swimming & thrown rocks!
	float impact_foam = 0.0;
	int r_count = int(ripple_count);
	for (int ri = 0; ri < 8; ri++) {
		if (ri >= r_count) {
			break;
		}
		vec4 imp = impact_ripples[ri];
		float age = imp.z;
		float strength = imp.w;
		if (strength <= 0.01 || age < 0.0 || age > 4.5) {
			continue;
		}
		vec2 diff = v_world_pos.xz - imp.xy;
		float d = length(diff);
		float max_r = (5.5 + strength * 10.5);
		float wave_speed_r = 4.6 + strength * 3.8;
		float front_r = age * wave_speed_r;
		if (d < front_r + 2.8 && d < max_r) {
			float life_fade = clamp(1.0 - age / (2.4 + strength * 2.0), 0.0, 1.0);
			float dist_fade = 1.0 - smoothstep(0.0, max_r, d);
			float delta_r = d - front_r;
			// 3 crisp concentric expanding ripples following the splash wavefront
			float env = exp(-delta_r * delta_r * 0.65) * life_fade * dist_fade;
			float wave_osc = sin(delta_r * 5.8) * env * clamp(strength, 0.2, 2.2);
			vec2 r_dir = d > 0.01 ? diff / d : vec2(0.0);
			world_n = normalize(world_n + vec3(r_dir.x, 0.0, r_dir.y) * wave_osc * 0.72);
			// Crisp white splash foam right on the leading ring!
			impact_foam += max(wave_osc, 0.0) * smoothstep(2.2, 0.0, abs(delta_r)) * 0.95;
		}
	}

	vec3 view_n = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);
	NORMAL = view_n;

	// Un-refracted depth to know if we are near the shoreline
	float raw_scene_depth = get_view_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	float raw_water_depth = max(raw_scene_depth - surface_depth, 0.0);

	// Screen-space refraction offset scaled by depth & distance
	vec2 refract_offset = world_n.xz * refraction_strength * clamp(raw_water_depth * 0.65, 0.0, 1.4) / max(surface_depth * 0.18 + 0.6, 1.0);
	vec2 refracted_uv = clamp(SCREEN_UV + refract_offset, vec2(0.001), vec2(0.999));

	// Reject refracted samples that lie in front of the water surface (prevents bleeding foreground objects)
	float refracted_scene_depth = get_view_depth(refracted_uv, INV_PROJECTION_MATRIX);
	float refracted_water_depth = refracted_scene_depth - surface_depth;
	if (refracted_water_depth < 0.0) {
		refracted_uv = SCREEN_UV;
		refracted_water_depth = raw_water_depth;
		refract_offset = vec2(0.0);
	}

	// Refracted background sample with subtle optical chromatic aberration
	vec2 ca_shift = refract_offset * (chromatic_aberration / max(refraction_strength, 0.001));
	float r = texture(screen_texture, clamp(refracted_uv + ca_shift, vec2(0.001), vec2(0.999))).r;
	float g = texture(screen_texture, refracted_uv).g;
	float b = texture(screen_texture, clamp(refracted_uv - ca_shift, vec2(0.001), vec2(0.999))).b;
	vec3 refracted_col = vec3(r, g, b);

	// Organic thermal water map: freezing cool blue ponds vs temperate teal vs warm lush green lagoons!
	float temp_n1 = noise2d(v_world_pos.xz * 0.0052 + vec2(4.2, -7.1));
	float temp_n2 = noise2d(v_world_pos.xz * 0.0135 - vec2(11.3, 3.8));
	float water_temp = clamp(temp_n1 * 0.68 + temp_n2 * 0.32, 0.0, 1.0);
	// Slight gentle latitude warmth (colder toward northern horizon -Z, slightly warmer +Z)
	water_temp = clamp(water_temp + clamp(v_world_pos.z * 0.00045, -0.18, 0.18), 0.0, 1.0);
	float warm_mask = smoothstep(0.28, 0.74, water_temp);

	// Blend chilly glacial blue -> clear alpine teal -> warm lush emerald-jade
	vec3 cur_shallow = mix(cold_shallow_color, shallow_color, smoothstep(0.05, 0.52, water_temp));
	cur_shallow = mix(cur_shallow, warm_shallow_color, smoothstep(0.48, 0.95, water_temp));
	vec3 cur_deep = mix(cold_deep_color, deep_color, smoothstep(0.05, 0.52, water_temp));
	cur_deep = mix(cur_deep, warm_deep_color, smoothstep(0.48, 0.95, water_temp));

	// Warmer ponds absorb light slightly more softly/turbidly; icy water stays crystal clear
	vec3 cur_absorption = mix(vec3(0.52, 0.18, 0.06), vec3(0.32, 0.15, 0.24), warm_mask);
	float cur_clarity = mix(clarity_depth * 1.25, clarity_depth * 0.78, warm_mask);

	// Beer-Lambert optical absorption & depth-based tint
	vec3 transmittance = exp(-cur_absorption * refracted_water_depth);
	float depth_mix = clamp(1.0 - exp(-refracted_water_depth / max(cur_clarity, 0.1)), 0.0, 1.0);
	vec3 tint_col = mix(cur_shallow, cur_deep, depth_mix);

	// Subtle mossy edge warmth in very shallow warm ponds
	float bank_moss = (1.0 - smoothstep(0.15, 1.85, refracted_water_depth)) * warm_mask;
	tint_col = mix(tint_col, vec3(0.18, 0.34, 0.14), bank_moss * 0.35);

	// Slightly dim water body tint at night so it matches ambient light naturally
	float daylight = clamp(0.18 + sun_energy * 0.55, 0.16, 1.15);
	vec3 water_body = refracted_col * transmittance + tint_col * daylight * (1.0 - transmittance) * 0.94;

	// Natural wind-gust roughness variation (breaks up uniform artificial mirror look!)
	float wind_patch = noise2d(v_world_pos.xz * 0.045 + vec2(TIME * 0.08, -TIME * 0.05));
	float surface_rough = mix(0.045, 0.22, smoothstep(0.32, 0.78, wind_patch));

	// Fresnel reflection blending toward sky gradient
	vec3 view_dir_world = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float ndotv = max(dot(world_n, view_dir_world), 0.0);
	float fresnel = 0.03 + 0.97 * pow(1.0 - ndotv, 4.5);
	fresnel = clamp(fresnel * mix(0.86, 0.64, smoothstep(0.32, 0.78, wind_patch)), 0.04, 0.88);

	vec3 refl_dir = reflect(-view_dir_world, world_n);
	float refl_elev = clamp(refl_dir.y, 0.0, 1.0);
	vec3 sky_refl = mix(sky_horizon_color, sky_zenith_color, pow(refl_elev, 0.55));

	// Add crisp shimmering sun/moon specular glint onto reflection
	vec3 l_dir = normalize(sun_direction);
	vec3 half_vec = normalize(l_dir + view_dir_world);
	float spec_tight = pow(max(dot(world_n, half_vec), 0.0), 320.0) * 2.8;
	float spec_broad = pow(max(dot(world_n, half_vec), 0.0), 42.0) * 0.28;
	float sun_above = smoothstep(-0.08, 0.12, l_dir.y);
	vec3 sun_glint = sun_color * (spec_tight + spec_broad) * sun_energy * sun_above;

	vec3 final_col = mix(water_body, sky_refl, fresnel) + sun_glint;

	// Soft natural shoreline foam tinted subtly by water temperature (icy white vs soft sage-cream)
	mat2 foam_rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float foam_n1 = noise2d(v_world_pos.xz * 0.95 + vec2(TIME * 0.22, -TIME * 0.16));
	float foam_n2 = noise2d(foam_rot * v_world_pos.xz * 2.1 - vec2(TIME * 0.18, TIME * 0.24));
	float foam_noise = foam_n1 * 0.6 + foam_n2 * 0.4;
	float shore_band = 1.0 - smoothstep(0.0, foam_width * 1.15, raw_water_depth);
	float foam_ripple = smoothstep(0.36, 0.72, shore_band * 0.80 + sin(raw_water_depth * 10.0 - TIME * 1.9 + foam_n1 * 2.5) * 0.15 + foam_noise * 0.36);
	// Subtle wave crest whitecaps on taller rolling swells + dynamic splash rings
	float crest_foam = smoothstep(0.68, 1.18, v_wave_h) * clamp(wave_height * 1.4, 0.0, 0.65) * (0.45 + 0.55 * foam_n2) * smoothstep(1.2, 5.5, raw_water_depth);
	float foam_mask = clamp(max(foam_ripple * shore_band * 0.62, max(crest_foam * 0.48, impact_foam)), 0.0, 0.88);
	vec3 foam_tint = mix(vec3(0.76, 0.86, 0.96), vec3(0.84, 0.88, 0.78), warm_mask);
	vec3 foam_col = mix(foam_tint * 0.9, vec3(0.98, 0.97, 0.93), daylight * 0.45) * (0.52 + 0.48 * clamp(sun_energy, 0.1, 1.0));
	final_col = mix(final_col, foam_col, foam_mask);

	// Soft contact edge alpha right where water meets terrain (< 0.14m)
	float edge_fade = smoothstep(0.0, 0.16, raw_water_depth);
	ALBEDO = mix(refracted_col, final_col, edge_fade);
	ALPHA = 1.0;
	ROUGHNESS = surface_rough;
	SPECULAR = mix(0.55, 0.38, smoothstep(0.32, 0.78, wind_patch));
}
