shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.09, 0.20, 0.06);
uniform vec3 mid_color : source_color = vec3(0.22, 0.42, 0.13);
uniform vec3 tip_color_lush : source_color = vec3(0.42, 0.58, 0.19);
uniform vec3 tip_color_dry : source_color = vec3(0.58, 0.54, 0.21);
uniform float terrain_length = 2400.0;

uniform vec3 sun_direction = vec3(0.3, 0.5, 0.8);
uniform vec3 sun_color : source_color = vec3(1.0, 0.85, 0.62);
uniform float sun_energy = 1.0;

uniform float wind_strength = 0.26;
uniform float wind_speed = 1.45;
uniform float fade_start = 68.0;
uniform float fade_end = 100.0;
uniform vec3 player_position = vec3(9999.0, 0.0, 9999.0);
uniform float bend_radius = 2.4;
uniform float bend_strength = 0.92;

varying float v_height_t;
varying float v_warmth;
varying float v_moisture;
varying vec3 v_world_pos;

void vertex() {
	float h = clamp(UV.y, 0.0, 1.0);
	v_height_t = h;
	v_warmth = INSTANCE_CUSTOM.r;
	v_moisture = INSTANCE_CUSTOM.b;

	vec3 instance_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float cam_dist = distance(CAMERA_POSITION_WORLD, instance_origin);
	float dist_scale = 1.0 - smoothstep(fade_start, fade_end, cam_dist);
	VERTEX *= dist_scale;

	float phase = INSTANCE_CUSTOM.g * 6.283185;
	float gust_wave = sin(instance_origin.x * 0.12 + instance_origin.z * 0.09 - TIME * wind_speed) * 0.5 + 0.5;
	float sway_primary = sin(TIME * wind_speed * 1.35 + phase + instance_origin.x * 0.22) * (0.45 + gust_wave * 0.95);
	float sway_cross = cos(TIME * wind_speed * 0.95 + phase * 1.3 + instance_origin.z * 0.19) * 0.45;

	float bend = h * h * wind_strength * dist_scale;
	VERTEX.x += sway_primary * bend;
	VERTEX.z += sway_cross * bend;
	VERTEX.y -= abs(sway_primary) * bend * 0.18;

	// Interactive grass parting/bending away from the traveler!
	vec3 to_blade = instance_origin - player_position;
	float dy = abs(to_blade.y);
	float dist_xz = length(to_blade.xz);
	if (dist_xz < bend_radius && dy < 2.2) {
		float push = (1.0 - smoothstep(0.15, bend_radius, dist_xz)) * h * h * bend_strength;
		vec2 push_dir = dist_xz > 0.01 ? to_blade.xz / dist_xz : vec2(1.0, 0.0);
		VERTEX.x += push_dir.x * push;
		VERTEX.z += push_dir.y * push;
		VERTEX.y -= push * 0.42;
	}

	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float h = v_height_t;
	// Seasonal blade tinting matching the terrain shader:
	//   Leg 1: lush green -> golden autumn -> russet/frosted late autumn
	//   Leg 2: frosted spring thaw -> bright fresh spring green & sunlit clover tips!
	float leg_len = max(terrain_length, 1.0);
	float dist_from_south = terrain_length * 0.5 - v_world_pos.z;
	float is_spring_leg = smoothstep(leg_len - 24.0, leg_len + 24.0, dist_from_south);
	float north_t = (dist_from_south <= leg_len)
		? clamp(dist_from_south / leg_len, 0.0, 1.0)
		: clamp(1.0 - (dist_from_south - leg_len) / leg_len, 0.0, 1.0);
	float autumn_t = smoothstep(0.18, 0.44, north_t) * (1.0 - is_spring_leg);
	float late_autumn_t = smoothstep(0.42, 0.68, north_t) * (1.0 - is_spring_leg);
	float spring_t = smoothstep(0.12, 0.66, north_t) * is_spring_leg;
	float frost_t = smoothstep(0.52, 0.78, north_t);

	vec3 tip_col = mix(tip_color_dry, tip_color_lush, clamp(v_moisture * 0.72 + (1.0 - v_warmth) * 0.28, 0.0, 1.0));
	vec3 col = mix(base_color, mid_color, smoothstep(0.0, 0.52, h));
	col = mix(col, tip_col, smoothstep(0.45, 1.0, h));

	// Golden-amber & burnt-orange autumn blades (Leg 1)
	vec3 aut_base = vec3(0.24, 0.15, 0.06);
	vec3 aut_mid = vec3(0.52, 0.34, 0.10);
	vec3 aut_tip = mix(vec3(0.76, 0.42, 0.12), vec3(0.84, 0.62, 0.18), v_warmth);
	vec3 aut_col = mix(aut_base, aut_mid, smoothstep(0.0, 0.52, h));
	aut_col = mix(aut_col, aut_tip, smoothstep(0.42, 1.0, h));
	col = mix(col, aut_col, autumn_t * (0.78 + 0.22 * v_warmth));

	// Late-autumn dry russet grass (Leg 1)
	vec3 late_col = mix(vec3(0.20, 0.13, 0.08), vec3(0.46, 0.33, 0.19), h);
	col = mix(col, late_col, late_autumn_t * 0.72);

	// Bright tender spring blades & occasional soft flower-tipped shoots (Leg 2)
	vec3 spr_col = mix(vec3(0.14, 0.30, 0.09), mix(vec3(0.42, 0.68, 0.20), vec3(0.58, 0.76, 0.28), v_warmth), smoothstep(0.0, 0.92, h));
	col = mix(col, spr_col, spring_t * 0.80);

	// Delicate frost dusting at the snowy border on both legs
	col = mix(col, vec3(0.80, 0.86, 0.94), frost_t * smoothstep(0.48, 0.96, h) * 0.65);

	// Subtle per-instance luminance variety
	col *= mix(0.84, 1.16, v_warmth);

	// Subsurface scattering / golden backlit glow when looking toward low sun
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 l_dir = normalize(sun_direction);
	float back_lit = pow(clamp(dot(-view_dir, l_dir), 0.0, 1.0), 3.2);
	float sun_low = smoothstep(-0.08, 0.14, l_dir.y) * smoothstep(0.75, 0.18, l_dir.y);
	float sss_strength = back_lit * (0.28 + sun_low * 0.72) * h * h * clamp(sun_energy, 0.0, 1.5);
	vec3 sss_glow = sun_color * col * sss_strength * 2.1;

	ALBEDO = col;
	EMISSION = sss_glow;
	ROUGHNESS = mix(0.78, 0.52, h);
	SPECULAR = 0.25;
	// Soft ground ambient occlusion near roots
	AO = mix(0.45, 1.0, smoothstep(0.0, 0.65, h));
}
