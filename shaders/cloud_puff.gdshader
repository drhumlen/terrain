shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, depth_draw_opaque;

uniform vec3 lit_color : source_color = vec3(1.0, 0.96, 0.90);
uniform vec3 shadow_color : source_color = vec3(0.32, 0.38, 0.52);
uniform vec3 sun_direction = vec3(0.4, 0.5, 0.7);
uniform vec3 sun_color : source_color = vec3(1.0, 0.85, 0.65);
uniform float sun_energy = 1.6;
uniform float storm_darkness = 0.0;
uniform float lightning_flash = 0.0;
uniform float cloud_opacity = 0.92;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	vec3 l_dir = normalize(sun_direction);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);

	// Soft wrapped cloud hemisphere lighting (warm sunlit tops, cool misty bellies)
	float wrap_sun = clamp(dot(wn, l_dir) * 0.55 + 0.55, 0.0, 1.0);
	float up_hem = clamp(wn.y * 0.5 + 0.5, 0.0, 1.0);
	float shade = clamp(wrap_sun * 0.65 + up_hem * 0.35, 0.0, 1.0);

	// Heavy rain/storm clouds turn brooding dark slate-indigo underneath
	vec3 dark_storm = vec3(0.14, 0.17, 0.24) * (0.45 + 0.55 * clamp(sun_energy * 0.45, 0.25, 1.0));
	vec3 base_lit = mix(lit_color, lit_color * 0.58 + dark_storm * 0.42, storm_darkness * 0.72);
	vec3 base_shadow = mix(shadow_color, dark_storm, storm_darkness * 0.88);
	vec3 col = mix(base_shadow, base_lit, shade);

	// Crisp silver/golden rim glow when looking past cloud toward sun
	float rim = pow(1.0 - max(dot(wn, view_dir), 0.0), 2.8);
	float forward = pow(max(dot(-view_dir, l_dir), 0.0), 3.0);
	float sun_up = smoothstep(-0.08, 0.14, l_dir.y);
	col += sun_color * rim * (0.28 + 0.95 * forward) * sun_up * clamp(sun_energy, 0.1, 1.8) * (1.0 - storm_darkness * 0.5);

	// Brief bright internal lightning glow during heavy storms!
	vec3 bolt_emit = vec3(0.72, 0.86, 1.0) * lightning_flash * 4.5 * (0.45 + 0.55 * (1.0 - up_hem));

	ALBEDO = col;
	EMISSION = col * 0.22 + bolt_emit;
	ROUGHNESS = 0.96;
	SPECULAR = 0.0;
	ALPHA = cloud_opacity;
}
