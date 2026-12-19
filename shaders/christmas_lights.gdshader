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
	float twinkle_slow = 0.72 + 0.28 * sin(TIME * 2.1 + v_phase);
	float twinkle_fast = 0.80 + 0.20 * sin(TIME * 5.4 + v_phase * 2.7);
	float sparkle = pow(sin(TIME * 3.8 + v_phase * 1.9) * 0.5 + 0.5, 10.0) * 1.25;

	float intensity = (twinkle_slow * twinkle_fast + sparkle) * (0.55 + glow_factor * 3.2);
	ALBEDO = v_bulb_color * intensity;
}
