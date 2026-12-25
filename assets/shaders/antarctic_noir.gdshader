shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float edge_strength : hint_range(0.0, 1.0) = 0.84;
uniform float edge_threshold : hint_range(0.02, 0.4) = 0.105;
uniform float contrast_boost : hint_range(0.0, 1.0) = 0.22;
uniform float dither_strength : hint_range(0.0, 0.15) = 0.020;
uniform float grain_strength : hint_range(0.0, 0.15) = 0.022;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.34;
uniform float sanity_strain : hint_range(0.0, 1.0) = 0.0;
uniform float colour_presence : hint_range(0.0, 1.0) = 0.0;
uniform vec2 colour_uv = vec2(0.5, 0.5);

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

float bayer4(ivec2 p) {
	int idx = (p.y & 3) * 4 + (p.x & 3);
	int m[16] = int[16](
		 0,  8,  2, 10,
		12,  4, 14,  6,
		 3, 11,  1,  9,
		15,  7, 13,  5
	);
	return (float(m[idx]) / 16.0) - 0.5;
}

float film_hash(vec2 uv, float t) {
	vec2 p = fract(uv * vec2(234.34, 435.345) + vec2(t * 17.31, t * 31.17));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y) - 0.5;
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - vec2(0.5);
	float dist = length(centered * vec2(1.18, 1.0));

	// Subtle horizontal chromatic split when Sanity drops
	float ca = sanity_strain * 0.0065 * smoothstep(0.12, 0.72, dist);
	vec3 col;
	col.r = texture(screen_tex, uv + vec2(ca, 0.0)).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - vec2(ca, 0.0)).b;

	// 3x3 Sobel luminance & chroma edge-ink pass (carves sharp silhouettes & stone facets)
	vec3 c_tl = texture(screen_tex, uv + vec2(-px.x, -px.y)).rgb;
	vec3 c_t  = texture(screen_tex, uv + vec2( 0.0,  -px.y)).rgb;
	vec3 c_tr = texture(screen_tex, uv + vec2( px.x, -px.y)).rgb;
	vec3 c_l  = texture(screen_tex, uv + vec2(-px.x,  0.0 )).rgb;
	vec3 c_r  = texture(screen_tex, uv + vec2( px.x,  0.0 )).rgb;
	vec3 c_bl = texture(screen_tex, uv + vec2(-px.x,  px.y)).rgb;
	vec3 c_b  = texture(screen_tex, uv + vec2( 0.0,   px.y)).rgb;
	vec3 c_br = texture(screen_tex, uv + vec2( px.x,  px.y)).rgb;

	vec3 gx = -c_tl - 2.0 * c_l - c_bl + c_tr + 2.0 * c_r + c_br;
	vec3 gy = -c_tl - 2.0 * c_t - c_tr + c_bl + 2.0 * c_b + c_br;
	float edge_mag = length(gx) + length(gy);
	float luma_edge = abs(luma(gx)) + abs(luma(gy));
	float edge = smoothstep(edge_threshold, edge_threshold + 0.12, max(edge_mag * 0.58, luma_edge * 0.90));

	// Restrained local crispness (avoids amplifying specular pixel noise)
	vec3 blur = (c_t + c_b + c_l + c_r) * 0.25;
	col = clamp(col + (col - blur) * 0.18, 0.0, 1.0);

	// 1931 silver-gelatin bleach-bypass chiaroscuro grade (preserves warm amber, crimson, & cyan)
	float lum = luma(col);
	vec3 bleach = mix(vec3(lum), col, 0.84);
	vec3 overlay_col = mix(
		2.0 * bleach * vec3(lum),
		1.0 - 2.0 * (1.0 - bleach) * (1.0 - vec3(lum)),
		step(0.5, lum)
	);
	col = mix(col, overlay_col, contrast_boost);

	// Cool glacial shadow tint while keeping lantern/flare highlights punchy
	float shadow_mask = 1.0 - smoothstep(0.06, 0.50, lum);
	col = mix(col, col * vec3(0.86, 0.95, 1.08), shadow_mask * 0.36);

	// Apply crisp dark ink outlines along detected geometric creases & silhouettes
	vec3 ink_color = vec3(0.008, 0.012, 0.018);
	col = mix(col, ink_color, edge * edge_strength);

	// "The Colour Out of Space" (1927): impossible non-noir iridescent magenta-chartreuse intrusion
	if (colour_presence > 0.001) {
		float c_dist = length((uv - colour_uv) * vec2(1.77, 1.0));
		float halo = smoothstep(0.36, 0.025, c_dist) * colour_presence;
		vec3 alien_hue = vec3(
			0.74 + 0.26 * sin(lum * 16.0 + TIME * 3.7),
			0.11 + 0.19 * cos(lum * 21.0 - TIME * 2.9),
			0.86 + 0.14 * sin(lum * 12.0 + TIME * 5.1 + 1.4)
		);
		col = mix(col, alien_hue, halo * 0.66);
	}

	// 4x4 Bayer ordered dither + 12fps 16mm silver-halide film grain
	float bayer = bayer4(ivec2(FRAGCOORD.xy));
	float film_t = floor(TIME * 12.0);
	float grain = film_hash(FRAGCOORD.xy * 0.5, film_t);
	col += vec3(bayer * dither_strength + grain * (grain_strength + sanity_strain * 0.022));

	// Polar lens vignette (tightens subtly with low Sanity)
	float vig = smoothstep(0.38, 0.98 - sanity_strain * 0.14, dist);
	col *= 1.0 - vig * (vignette_strength + sanity_strain * 0.24);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
