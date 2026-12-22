shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

uniform vec3 box_center = vec3(0.0, 10.0, 0.0);
uniform float box_size = 34.0;
uniform float pollen_intensity = 0.0;
uniform vec3 mote_color : source_color = vec3(1.0, 0.90, 0.62);

varying float v_alpha;
varying vec3 v_col;

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	float size = mix(0.045, 0.115, r.w);
	float phase = r.z * 6.283185;

	// Lazy sunlit drifting pollen & golden afternoon dust motes floating in gentle breeze
	vec3 local = vec3(r.x, r.y, r.z) * box_size;
	local.x += sin(TIME * (0.28 + r.y * 0.26) + phase) * 2.2 + TIME * 0.28;
	local.y += sin(TIME * (0.22 + r.x * 0.22) + phase * 1.4) * 1.1 + cos(TIME * 0.15 + phase) * 0.5;
	local.z += cos(TIME * (0.24 + r.w * 0.24) + phase * 0.8) * 2.0 + TIME * 0.14;
	local = mod(local - box_center + box_size * 0.5, box_size) - box_size * 0.5 + box_center;

	// Billboard facing the camera so motes look like soft sunlit bokeh specks from every angle
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(INV_VIEW_MATRIX[0].xyz) * size, 0.0),
		vec4(normalize(INV_VIEW_MATRIX[1].xyz) * size, 0.0),
		vec4(normalize(INV_VIEW_MATRIX[2].xyz) * size, 0.0),
		vec4(local, 1.0)
	);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);

	float twinkle = 0.52 + 0.48 * sin(TIME * (1.2 + r.x * 1.8) + phase * 2.3);
	float dist = distance(CAMERA_POSITION_WORLD, local);
	float edge_fade = (1.0 - smoothstep(box_size * 0.28, box_size * 0.50, dist));
	v_alpha = edge_fade * twinkle * pollen_intensity * (0.48 + 0.52 * r.w);
	v_col = mix(mote_color, vec3(1.0, 0.98, 0.86), r.w * 0.55);
}

void fragment() {
	vec2 d = UV - vec2(0.5);
	float r = length(d) * 2.0;
	if (r > 1.0) {
		discard;
	}
	float glow = pow(1.0 - r, 2.2);
	ALBEDO = v_col * glow * 1.55;
	ALPHA = clamp(glow * v_alpha, 0.0, 0.88);
}
