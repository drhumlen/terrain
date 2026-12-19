shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

uniform float activity = 1.0;
uniform vec3 core_color : source_color = vec3(1.0, 0.96, 0.68);
uniform vec3 halo_color : source_color = vec3(0.76, 0.98, 0.24);
uniform float emission_strength = 4.6;

varying float v_pulse;
varying float v_hue_mix;

void vertex() {
	float phase = INSTANCE_CUSTOM.r * 6.283185;
	float pulse_speed = INSTANCE_CUSTOM.g;
	float drift_radius = INSTANCE_CUSTOM.b;
	float scale_f = INSTANCE_CUSTOM.a;

	v_hue_mix = INSTANCE_CUSTOM.r;

	// Smooth organic bioluminescence blinking rhythm
	float raw_wave = sin(TIME * pulse_speed * 2.1 + phase) * 0.5 + 0.5;
	float raw_wave2 = sin(TIME * pulse_speed * 0.73 + phase * 2.3) * 0.5 + 0.5;
	v_pulse = pow(raw_wave, 2.2) * (0.45 + 0.55 * raw_wave2);

	// World-space anchor + figure-eight gentle wandering
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 drift = vec3(
		sin(TIME * 0.42 * pulse_speed + phase) * drift_radius,
		sin(TIME * 0.84 * pulse_speed + phase * 1.7) * 0.55 + cos(TIME * 0.31 + phase) * 0.25,
		cos(TIME * 0.36 * pulse_speed + phase * 0.9) * drift_radius
	);
	vec3 world_pos = origin + drift;

	// Camera-facing billboard offset
	float size = scale_f * (0.65 + 0.45 * v_pulse);
	vec3 right_cam = INV_VIEW_MATRIX[0].xyz;
	vec3 up_cam = INV_VIEW_MATRIX[1].xyz;
	vec3 billboard_pos = world_pos + (right_cam * VERTEX.x + up_cam * VERTEX.y) * size;

	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(billboard_pos, 1.0);
}

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	float r2 = dot(centered, centered);
	if (r2 > 1.0) {
		discard;
	}

	float core = exp(-r2 * 18.0);
	float halo = exp(-r2 * 3.8) * (1.0 - smoothstep(0.65, 1.0, r2));

	vec3 glow_tint = mix(halo_color, vec3(1.0, 0.68, 0.20), v_hue_mix * 0.65);
	vec3 col = core_color * core * 1.55 + glow_tint * halo * 0.95;

	float brightness = v_pulse * activity * emission_strength;
	ALBEDO = col * brightness;
	ALPHA = clamp((core + halo) * v_pulse * activity, 0.0, 1.0);
}
