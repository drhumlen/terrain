shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;

uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap, repeat_disable;

uniform vec3 sun_direction = vec3(0.4, 0.2, 0.8);
uniform vec3 sun_color : source_color = vec3(1.0, 0.72, 0.42);
uniform vec3 cloud_lit_color : source_color = vec3(1.0, 0.78, 0.56);
uniform vec3 cloud_shadow_color : source_color = vec3(0.24, 0.30, 0.46);
uniform float sun_energy = 1.6;
uniform float density_multiplier = 0.55;
uniform float coverage = 0.48;
uniform float drift_speed = 0.018;
uniform float noise_scale = 0.022;
uniform float soft_depth_distance = 5.5;
uniform float near_fade_distance = 6.5;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 4; i++) {
		v += a * noise2d(p);
		p = rot * p * 2.04;
		a *= 0.5;
	}
	return v;
}

float get_view_depth(vec2 uv, mat4 inv_proj) {
	float depth_raw = texture(depth_texture, uv).r;
	vec3 ndc = vec3(uv * 2.0 - 1.0, depth_raw);
	vec4 view_pos = inv_proj * vec4(ndc, 1.0);
	view_pos.xyz /= max(view_pos.w, 0.00001);
	return -view_pos.z;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_w = v_world_pos.xz * noise_scale;
	vec2 drift1 = vec2(TIME * drift_speed, -TIME * drift_speed * 0.62);
	vec2 drift2 = vec2(-TIME * drift_speed * 0.55, TIME * drift_speed * 0.42);

	float n1 = fbm(uv_w + drift1);
	float n2 = fbm(uv_w * 2.15 + drift2);
	float raw_cloud = n1 * 0.68 + n2 * 0.32;

	float cloud_alpha = smoothstep(1.0 - coverage - 0.22, 1.0 - coverage + 0.28, raw_cloud);

	// Soft radial fade near outer perimeter so cloud sheets never show rectangular edges
	float radial_dist = length(v_world_pos.xz);
	float edge_fade = 1.0 - smoothstep(620.0, 940.0, radial_dist);

	// Soft intersection fade where clouds wrap around mountains & pines
	float scene_depth = get_view_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	float surface_depth = -VERTEX.z;
	float depth_fade = clamp((scene_depth - surface_depth) / max(soft_depth_distance, 0.1), 0.0, 1.0);

	// Gentle fade when camera flies right inside a cloud layer
	float cam_dist = distance(CAMERA_POSITION_WORLD, v_world_pos);
	float near_fade = smoothstep(1.2, near_fade_distance, cam_dist);

	// Approximate volumetric self-shadowing toward the sun
	vec3 l_dir = normalize(sun_direction);
	float n_sun = fbm(uv_w + drift1 + l_dir.xz * 0.38);
	float lit_factor = clamp((n1 - n_sun) * 3.0 + 0.54, 0.0, 1.0);

	// Forward Mie scattering silver/golden lining when looking toward the sun
	vec3 view_to_frag = normalize(v_world_pos - CAMERA_POSITION_WORLD);
	float sun_dot = max(dot(view_to_frag, l_dir), 0.0);
	float sun_above = smoothstep(-0.10, 0.12, l_dir.y);
	float silver_lining = pow(sun_dot, 5.5) * (1.0 - cloud_alpha * 0.45) * sun_above;

	vec3 col = mix(cloud_shadow_color, cloud_lit_color, lit_factor);
	col += sun_color * silver_lining * clamp(sun_energy, 0.15, 2.0) * 0.65;

	float final_alpha = cloud_alpha * edge_fade * depth_fade * near_fade * density_multiplier;
	ALBEDO = col;
	ALPHA = clamp(final_alpha, 0.0, 0.72);
}
