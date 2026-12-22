shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_opaque;

uniform vec3 box_center = vec3(0.0, 12.0, 0.0);
uniform float box_size = 46.0;
uniform float leaf_intensity = 0.0;
uniform vec3 sun_direction = vec3(0.3, 0.5, 0.8);
uniform vec3 sun_color : source_color = vec3(1.0, 0.84, 0.56);
uniform float light_brightness = 1.0;

varying vec3 v_leaf_col;
varying float v_alpha;

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	float size = mix(0.14, 0.28, r.w);
	float fall_speed = mix(0.85, 1.75, r.x);
	float sway_speed = mix(0.8, 1.9, r.y);
	float phase = r.z * 6.283185;

	// Seamless wrapping box around camera so autumn leaves float everywhere you walk or fly
	vec3 local = vec3(r.x, r.y, r.z) * box_size;
	local.y -= TIME * fall_speed;
	local.x += sin(TIME * sway_speed + phase) * 2.4 + cos(TIME * 0.45 + phase) * 1.1;
	local.z += cos(TIME * sway_speed * 0.85 + phase * 1.3) * 2.2 + sin(TIME * 0.38) * 1.2;
	local = mod(local - box_center + box_size * 0.5, box_size) - box_size * 0.5 + box_center;

	// Authentic tumbling 3D flutter rotation around two axes
	float ax = TIME * (1.8 + r.y * 2.4) + phase;
	float ay = TIME * (1.3 + r.x * 2.2) + phase * 1.7;
	float cx = cos(ax); float sx = sin(ax);
	float cy = cos(ay); float sy = sin(ay);
	vec3 p = VERTEX * size;
	// Slight maple/leaf aspect stretch
	p.x *= 0.85;
	p.y *= 1.18;
	vec3 rx = vec3(p.x, p.y * cx - p.z * sx, p.y * sx + p.z * cx);
	vec3 ry = vec3(rx.x * cy + rx.z * sy, rx.y, -rx.x * sy + rx.z * cy);

	VERTEX = local + ry;

	// Rich warm storybook autumn leaf palette: golden honey -> amber -> burnt orange -> crimson maple
	vec3 col;
	if (r.w < 0.28) {
		col = vec3(0.95, 0.72, 0.16);
	} else if (r.w < 0.58) {
		col = vec3(0.96, 0.44, 0.12);
	} else if (r.w < 0.84) {
		col = vec3(0.84, 0.22, 0.14);
	} else {
		col = vec3(0.76, 0.38, 0.14);
	}
	float warm_lit = 0.55 + 0.45 * clamp(dot(normalize(sun_direction), vec3(0.0, 1.0, 0.0)) + 0.45, 0.0, 1.0);
	v_leaf_col = mix(col, col * sun_color * 1.15, 0.42) * clamp(light_brightness, 0.25, 1.25) * warm_lit;

	float dist = distance(CAMERA_POSITION_WORLD, local);
	float fade = (1.0 - smoothstep(box_size * 0.32, box_size * 0.52, dist)) * smoothstep(0.01, 0.20, leaf_intensity);
	v_alpha = fade;
}

void fragment() {
	if (v_alpha <= 0.01) {
		discard;
	}
	// Crisp organic pointed leaf silhouette with subtle central vein shading
	vec2 uv = UV - vec2(0.5, 0.5);
	float y_t = UV.y;
	float width = sin(clamp(y_t, 0.0, 1.0) * 3.14159) * (0.44 + 0.08 * sin(y_t * 15.0));
	float mask = 1.0 - smoothstep(width * 0.78, width, abs(uv.x));
	if (mask < 0.18) {
		discard;
	}
	float vein = 1.0 - 0.22 * (1.0 - smoothstep(0.0, 0.05, abs(uv.x)));
	ALBEDO = v_leaf_col * vein;
	ALPHA = clamp(mask * v_alpha, 0.0, 1.0);
}
