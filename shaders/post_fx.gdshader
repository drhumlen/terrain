shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;

// 0 = Natural (hidden), 1 = Cel Shaded, 2 = Pixel Art, 3 = CRT Retro, 4 = Watercolor, 5 = Ink Noir
uniform int style_mode = 0;
uniform float pixel_scale = 2.5;
uniform float effect_strength = 0.45;

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Compact 4x4 ordered Bayer threshold for charming retro pixel dithering
float bayer4(vec2 px) {
	vec2 p = mod(floor(px), 4.0);
	float i = p.x + p.y * 4.0;
	if (i < 1.0) return 0.0 / 16.0;
	if (i < 2.0) return 8.0 / 16.0;
	if (i < 3.0) return 2.0 / 16.0;
	if (i < 4.0) return 10.0 / 16.0;
	if (i < 5.0) return 12.0 / 16.0;
	if (i < 6.0) return 4.0 / 16.0;
	if (i < 7.0) return 14.0 / 16.0;
	if (i < 8.0) return 6.0 / 16.0;
	if (i < 9.0) return 3.0 / 16.0;
	if (i < 10.0) return 11.0 / 16.0;
	if (i < 11.0) return 1.0 / 16.0;
	if (i < 12.0) return 9.0 / 16.0;
	if (i < 13.0) return 15.0 / 16.0;
	if (i < 14.0) return 7.0 / 16.0;
	if (i < 15.0) return 13.0 / 16.0;
	return 5.0 / 16.0;
}

float sobel_edge(vec2 uv, vec2 px) {
	float tl = luma(texture(screen_tex, uv + vec2(-px.x, -px.y)).rgb);
	float tc = luma(texture(screen_tex, uv + vec2(0.0, -px.y)).rgb);
	float tr = luma(texture(screen_tex, uv + vec2(px.x, -px.y)).rgb);
	float ml = luma(texture(screen_tex, uv + vec2(-px.x, 0.0)).rgb);
	float mr = luma(texture(screen_tex, uv + vec2(px.x, 0.0)).rgb);
	float bl = luma(texture(screen_tex, uv + vec2(-px.x, px.y)).rgb);
	float bc = luma(texture(screen_tex, uv + vec2(0.0, px.y)).rgb);
	float br = luma(texture(screen_tex, uv + vec2(px.x, px.y)).rgb);
	float gx = -tl - 2.0 * ml - bl + tr + 2.0 * mr + br;
	float gy = -tl - 2.0 * tc - tr + bl + 2.0 * bc + br;
	return sqrt(gx * gx + gy * gy);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 col = texture(screen_tex, uv).rgb;

	if (style_mode == 1) {
		// Cel Shaded (stepped Wind Waker / Ghibli luminance bands + crisp ink contours!)
		float bands = mix(8.0, 4.0, clamp((pixel_scale - 1.0) / 5.0, 0.0, 1.0));
		float lum = max(luma(col), 0.001);
		float q_lum = floor(lum * bands + 0.35) / bands;
		vec3 toon = col * (q_lum / lum);
		// Slightly punch saturation for vibrant illustrated charm
		float t_lum = luma(toon);
		toon = mix(vec3(t_lum), toon, 1.24);
		float edge = sobel_edge(uv, px * max(1.0, pixel_scale * 0.48));
		float ink = smoothstep(0.16, 0.34, edge) * mix(0.35, 0.95, effect_strength);
		vec3 ink_col = vec3(0.09, 0.08, 0.12);
		col = mix(toon, ink_col, ink);
	} else if (style_mode == 2) {
		// Pixel Art (chunky low-res scaling + Bayer 4x4 ordered dither + retro palette steps!)
		float blk = max(1.5, pixel_scale * 1.45);
		vec2 step_uv = px * blk;
		vec2 p_uv = (floor(uv / step_uv) + 0.5) * step_uv;
		vec3 pcol = texture(screen_tex, clamp(p_uv, vec2(0.0), vec2(1.0))).rgb;
		float dither = (bayer4(uv / step_uv) - 0.5) * (0.08 * effect_strength);
		float levels = mix(28.0, 10.0, effect_strength);
		pcol = clamp(floor((pcol + dither) * levels + 0.5) / levels, 0.0, 1.0);
		float pl = luma(pcol);
		pcol = mix(vec3(pl), pcol, 1.12);
		col = pcol;
	} else if (style_mode == 3) {
		// CRT Retro (chunky pixels + cozy horizontal scanlines + subtle chromatic edge + warm vignette!)
		float blk = max(1.5, pixel_scale * 1.25);
		vec2 step_uv = px * blk;
		// Gentle barrel curve at corners
		vec2 c_uv = uv * 2.0 - 1.0;
		float r2 = dot(c_uv, c_uv);
		vec2 w_uv = uv + c_uv * (r2 * 0.022 * effect_strength);
		if (w_uv.x < 0.0 || w_uv.x > 1.0 || w_uv.y < 0.0 || w_uv.y > 1.0) {
			col = vec3(0.02, 0.02, 0.03);
		} else {
			vec2 p_uv = (floor(w_uv / step_uv) + 0.5) * step_uv;
			float chroma = px.x * (0.8 + effect_strength * 1.6);
			vec3 cr = vec3(
				texture(screen_tex, clamp(p_uv + vec2(chroma, 0.0), vec2(0.0), vec2(1.0))).r,
				texture(screen_tex, clamp(p_uv, vec2(0.0), vec2(1.0))).g,
				texture(screen_tex, clamp(p_uv - vec2(chroma, 0.0), vec2(0.0), vec2(1.0))).b
			);
			// Crisp horizontal CRT scanlines & subtle RGB phosphor mask
			float scan = 0.5 + 0.5 * sin(w_uv.y / max(px.y * 1.65, 0.0001) * 3.14159265);
			float scan_dark = mix(1.0, 0.62 + 0.38 * scan, effect_strength * 0.92);
			float vig = 1.0 - smoothstep(0.55, 1.55, r2) * (0.36 + effect_strength * 0.24);
			col = cr * scan_dark * vig * 1.06;
		}
	} else if (style_mode == 4) {
		// Watercolor (soft painterly 5-tap brush wash + subtle warm cold-press paper grain!)
		float r = max(1.0, pixel_scale * 0.95);
		vec3 sum = col * 2.0;
		sum += texture(screen_tex, uv + vec2(px.x * r, 0.0)).rgb;
		sum += texture(screen_tex, uv - vec2(px.x * r, 0.0)).rgb;
		sum += texture(screen_tex, uv + vec2(0.0, px.y * r)).rgb;
		sum += texture(screen_tex, uv - vec2(0.0, px.y * r)).rgb;
		vec3 soft = sum / 6.0;
		float grain = (hash21(floor(uv / (px * 1.8))) - 0.5) * 0.08 * effect_strength;
		float edge = sobel_edge(uv, px * r);
		float pigment = 1.0 - smoothstep(0.14, 0.36, edge) * (0.28 * effect_strength);
		float sl = luma(soft);
		col = mix(vec3(sl), soft, 1.18) * pigment + grain;
	} else if (style_mode == 5) {
		// Ink Noir (crisp monochrome graphic-novel illustration with bold contour ink!)
		float lum = luma(col);
		float contrast = pow(clamp(lum, 0.0, 1.0), mix(1.0, 1.28, effect_strength));
		float q = floor(contrast * 5.0 + 0.45) / 5.0;
		float edge = sobel_edge(uv, px * max(1.0, pixel_scale * 0.5));
		float ink = smoothstep(0.14, 0.30, edge) * mix(0.45, 0.98, effect_strength);
		vec2 c_uv = uv * 2.0 - 1.0;
		float vig = 1.0 - smoothstep(0.55, 1.5, dot(c_uv, c_uv)) * 0.38;
		vec3 paper = vec3(0.95, 0.93, 0.88);
		vec3 charcoal = vec3(0.07, 0.08, 0.10);
		col = mix(charcoal, paper, clamp(q, 0.0, 1.0)) * (1.0 - ink) * vig;
	}

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
