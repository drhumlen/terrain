shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform float snow_glitter_intensity = 1.0;
uniform vec3 sun_direction = vec3(0.3, 0.5, 0.8);
uniform vec3 sun_color : source_color = vec3(1.0, 0.88, 0.72);

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_vert_col;

vec3 hash33(vec3 p3) {
	p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yxz + 33.33);
	return fract((p3.xxy + p3.yxx) * p3.zyx);
}

// Jittered pinpoint ice-crystal mirror facets projected flush onto tree snow caps
vec2 snow_glint_layer(vec3 world_pos, vec3 wn, vec3 half_vec, float scale, float dot_radius, float sharpness, float seed_offset, float time_val) {
	vec3 p = world_pos * scale + seed_offset;
	vec3 cell = floor(p);
	vec3 f = fract(p) - 0.5;
	vec3 rnd = hash33(cell);
	vec3 rnd2 = hash33(cell + 19.37);

	vec3 jitter = (rnd - 0.5) * 0.62;
	vec3 delta = f - jitter;
	vec3 tangent_delta = delta - wn * dot(delta, wn);
	float d = length(tangent_delta);
	float pin = 1.0 - smoothstep(dot_radius * 0.12, dot_radius, d);
	if (pin <= 0.001) {
		return vec2(0.0, 0.0);
	}

	vec3 rand_dir = normalize(vec3(rnd2.x - 0.5, rnd2.y - 0.5, rnd2.z - 0.5) + 0.0001);
	vec3 micro_n = normalize(mix(wn, rand_dir, 0.78));

	float align = max(dot(micro_n, half_vec), 0.0);
	float glint = pow(align, sharpness);
	float breath = 0.76 + 0.24 * sin(time_val * (2.2 + rnd.x * 3.4) + rnd2.y * 28.0);
	float density = smoothstep(0.10, 0.72, rnd.z);
	return vec2(pin * glint * breath * density, rnd2.x);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_vert_col = COLOR.rgb;
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	if (!FRONT_FACING) {
		wn = -wn;
	}

	vec3 snow_sparkle_emit = vec3(0.0);
	if (snow_glitter_intensity > 0.01) {
		float cam_dist = distance(CAMERA_POSITION_WORLD, v_world_pos);
		float dist_fade = 1.0 - smoothstep(68.0, 175.0, cam_dist);
		if (dist_fade > 0.005) {
			vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
			vec3 sun_dir_n = normalize(sun_direction);
			float day_blend = smoothstep(-0.08, 0.18, sun_dir_n.y);
			vec3 active_light = normalize(mix(-sun_dir_n, sun_dir_n, day_blend));
			vec3 half_vec = normalize(view_dir + active_light);

			float ndotl = max(dot(wn, active_light), 0.0);
			float light_mask = smoothstep(-0.04, 0.24, ndotl);
			float light_power = mix(0.58, 1.0, day_blend) * light_mask;

			if (light_power > 0.01) {
				float near_fade = 1.0 - smoothstep(14.0, 42.0, cam_dist);
				vec2 g_near = vec2(0.0);
				if (near_fade > 0.01) {
					g_near = snow_glint_layer(v_world_pos, wn, half_vec, 19.0, 0.28, 52.0, 3.1, TIME);
					g_near.x *= near_fade * 2.9;
				}

				float mid_fade = (1.0 - smoothstep(38.0, 96.0, cam_dist)) * smoothstep(2.0, 9.0, cam_dist);
				vec2 g_mid = vec2(0.0);
				if (mid_fade > 0.01) {
					g_mid = snow_glint_layer(v_world_pos, wn, half_vec, 9.5, 0.26, 40.0, 23.7, TIME * 0.9);
					g_mid.x *= mid_fade * 2.65;
				}

				float far_fade = (1.0 - smoothstep(82.0, 168.0, cam_dist)) * smoothstep(18.0, 40.0, cam_dist);
				vec2 g_far = vec2(0.0);
				if (far_fade > 0.01) {
					g_far = snow_glint_layer(v_world_pos, wn, half_vec, 5.2, 0.24, 34.0, 47.9, TIME * 0.72);
					g_far.x *= far_fade * 2.0;
				}

				float spark = (g_near.x + g_mid.x + g_far.x) * light_power * dist_fade * snow_glitter_intensity;
				float fresnel = pow(1.0 - max(dot(wn, view_dir), 0.0), 3.0);
				float frost_sheen = (pow(max(dot(wn, half_vec), 0.0), 18.0) * 0.36 + fresnel * 0.14) * light_power * dist_fade * snow_glitter_intensity;

				float prism = fract(g_near.y * 0.55 + g_mid.y * 0.35 + g_far.y * 0.25);
				vec3 light_tint = mix(vec3(0.78, 0.88, 1.0), mix(vec3(1.0, 0.99, 0.96), sun_color, 0.30), day_blend);
				vec3 spectral = mix(vec3(0.80, 0.96, 1.0), vec3(1.0, 0.92, 0.78), smoothstep(0.22, 0.70, prism));
				spectral = mix(spectral, vec3(0.99, 0.85, 1.0), smoothstep(0.76, 1.0, prism) * 0.55);
				vec3 glint_tint = mix(light_tint, spectral, 0.42);

				snow_sparkle_emit = glint_tint * (spark * 6.4 + frost_sheen);
			}
		}
	}

	ALBEDO = v_vert_col;
	EMISSION = snow_sparkle_emit;
	ROUGHNESS = 0.30;
	SPECULAR = 0.88;
}
