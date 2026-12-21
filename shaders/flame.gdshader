shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

uniform float speed = 2.6;
uniform float intensity = 3.8;
uniform float seed_offset = 0.0;
uniform float wind_lean = 0.14;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.55;
	for (int i = 0; i < 4; i++) {
		v += a * value_noise(p);
		p *= 2.08;
		a *= 0.48;
	}
	return v;
}

void fragment() {
	// UV.y = 0 at top tip, 1 at base in Godot QuadMesh -> flip so h = 0 at base, 1 at tip
	float h = 1.0 - UV.y;
	float t = TIME * speed + seed_offset;

	// Natural rising flicker & breeze sway curving the upper flame tongues
	float sway = (sin(t * 1.9 + h * 3.8) * 0.11 + wind_lean) * h * h;
	float x = (UV.x - 0.5 - sway) * 2.0;

	// Teardrop flame silhouette: plump rounded base tapering into a sharp licking tip
	float width = mix(0.86, 0.04, pow(h, 0.88)) * (0.88 + 0.18 * sin(h * 5.0 - t * 3.2));
	float n1 = fbm(vec2(x * 2.3 + seed_offset, h * 3.4 - t * 1.75));
	float n2 = fbm(vec2(x * 4.4 - seed_offset * 0.7, h * 5.8 - t * 2.8));
	float turb = (n1 * 0.65 + n2 * 0.35);

	// Carve organic dancing flame tongues & detached licking sparks out of the silhouette
	float dist = abs(x) / max(width, 0.02);
	float shape = 1.0 - smoothstep(0.18, 1.05, dist + (0.52 - turb) * (0.55 + h * 1.15));
	float top_fade = 1.0 - smoothstep(0.56, 1.0, h + (0.5 - turb) * 0.34);
	float bot_fade = smoothstep(0.0, 0.10, h);
	float alpha = clamp(shape * top_fade * bot_fade, 0.0, 1.0);

	// Authentic blackbody fire temperature ramp: white-hot core -> bright gold -> deep orange-red tips
	float heat = clamp(alpha * (1.28 - h * 0.72) + (turb - 0.35) * 0.38, 0.0, 1.0);
	vec3 deep_red = vec3(0.92, 0.14, 0.02);
	vec3 fiery_org = vec3(1.0, 0.44, 0.05);
	vec3 bright_gold = vec3(1.0, 0.84, 0.22);
	vec3 white_core = vec3(1.0, 0.98, 0.82);

	vec3 col = mix(deep_red, fiery_org, smoothstep(0.06, 0.34, heat));
	col = mix(col, bright_gold, smoothstep(0.34, 0.68, heat));
	col = mix(col, white_core, smoothstep(0.72, 0.98, heat));

	ALBEDO = col * intensity;
	ALPHA = alpha;
}
