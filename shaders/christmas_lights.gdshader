shader_type spatial;
render_mode unshaded, cull_back;

uniform float glow_factor = 1.0;

varying vec3 v_bulb_color;
varying float v_phase;

void vertex() {
	// Per-instance color is stored in COLOR from MultiMesh (or INSTANCE_CUSTOM)
	v_bulb_color = INSTANCE_CUSTOM.rgb;
	v_phase = INSTANCE_CUSTOM.a * 6.283185;
}

void fragment() {
	float twinkle_slow = 0.68 + 0.32 * sin(TIME * (1.8 + fract(v_phase * 0.37) * 1.6) + v_phase);
	float twinkle_fast = 0.78 + 0.22 * sin(TIME * 4.9 + v_phase * 2.7);
	float sparkle = pow(sin(TIME * 3.6 + v_phase * 1.9) * 0.5 + 0.5, 12.0) * 2.4;

	// Crisp slightly whiter hot core in the center of each glowing bulb
	vec3 hot_core = mix(v_bulb_color, vec3(1.0), 0.28);
	float intensity = (twinkle_slow * twinkle_fast * 1.15 + sparkle) * (0.60 + glow_factor * 3.6);
	ALBEDO = mix(v_bulb_color, hot_core, clamp(sparkle * 0.35, 0.0, 0.75)) * intensity;
}
