shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float glow_factor = 0.8;

varying vec3 v_coral_color;
varying float v_phase;
varying float v_height;

void vertex() {
	v_coral_color = INSTANCE_CUSTOM.rgb;
	v_phase = INSTANCE_CUSTOM.a * 6.283185;
	v_height = clamp(VERTEX.y, 0.0, 2.0);

	// Gentle underwater current sway on coral tips
	float sway = sin(TIME * 1.15 + v_phase) * 0.07 * v_height;
	float sway_z = cos(TIME * 0.88 + v_phase * 1.3) * 0.06 * v_height;
	VERTEX.x += sway;
	VERTEX.z += sway_z;
}

void fragment() {
	float pulse = 0.72 + 0.28 * sin(TIME * 1.85 + v_phase);
	float tip_boost = 0.55 + 0.85 * clamp(v_height * 0.75, 0.0, 1.0);

	ALBEDO = v_coral_color * 0.85;
	EMISSION = v_coral_color * pulse * tip_boost * (0.35 + glow_factor * 3.1);
	ROUGHNESS = 0.58;
	SPECULAR = 0.35;
}
