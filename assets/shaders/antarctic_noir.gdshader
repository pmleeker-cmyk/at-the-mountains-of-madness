shader_type canvas_item;
// 1931 silver-gelatin noir post-process. One pass, fixed tap count, no depth or mipmap
// dependency: safe on gl_compatibility desktop and mobile.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float edge_strength : hint_range(0.0, 1.5) = 0.84;
uniform float edge_threshold : hint_range(0.02, 0.4) = 0.105;
// 0 = ink every contrast change (old behaviour); 1 = ink only true steps (silhouettes, facet
// creases) and leave thin surface detail (wood grain, mortar lines, weave) un-inked.
uniform float edge_detail_reject : hint_range(0.0, 1.0) = 0.80;
uniform float contrast_boost : hint_range(0.0, 1.0) = 0.22;
// Toe lift that keeps dark slate / basalt readable under the contrast grade. Scales itself with
// contrast_boost, so the warm low-contrast Study (contrast_boost 0.04) is left almost untouched.
uniform float shadow_detail : hint_range(0.0, 1.5) = 0.80;
uniform float dither_strength : hint_range(0.0, 0.15) = 0.020;
uniform float grain_strength : hint_range(0.0, 0.15) = 0.022;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.34;
uniform float sanity_strain : hint_range(0.0, 1.0) = 0.0;
uniform vec3 shadow_tint = vec3(0.86, 0.95, 1.08);
uniform vec3 highlight_tint = vec3(1.0, 1.0, 1.0);
uniform float bloom_strength : hint_range(0.0, 0.6) = 0.14;
// Brightness a pixel must pass before it glows. Coloured light (amber lamps, runes, flares)
// passes at this value; flat white (snow, paper) has to be noticeably brighter.
uniform float bloom_threshold : hint_range(0.40, 0.95) = 0.64;
// Halo size multiplier. 1.0 = roughly 9 px at 720p; scales with the window height.
uniform float bloom_radius : hint_range(0.5, 3.0) = 1.0;
// Reactive gameplay FX (all default to 0.0 so calm scenes stay untouched)
uniform float frost_amount : hint_range(0.0, 1.0) = 0.0;
uniform float flash_pulse : hint_range(0.0, 1.0) = 0.0;
uniform float flare_kiss : hint_range(0.0, 1.0) = 0.0;
uniform float brightness : hint_range(0.5, 1.6) = 1.0;
// 1.0 on Forward+ where noir_depth_outline.gdshader handles true 3D depth+normal ink;
// 0.0 on gl_compatibility / fallback where 2D Sobel ink runs here.
uniform float use_depth_outlines : hint_range(0.0, 1.0) = 0.0;
// Mignola graphic-novel tonal compression & woodcut shadow cross-hatching (0.0 in Campus)
uniform float chiaroscuro_steps : hint_range(0.0, 1.0) = 0.0;
uniform float hatch_strength : hint_range(0.0, 1.0) = 0.0;
// Stage 1: quiet ink, hatching, and contrast behind Dyer while keeping walkable lane crisp
uniform vec2 dyer_screen_uv = vec2(-10.0, -10.0);
uniform float dyer_focus_strength : hint_range(0.0, 1.6) = 1.0;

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

// Only light sources pass: threshold on the brightest channel, raised for unsaturated (white)
// pixels so sunlit snow and lit paper do not glow while amber, crimson and cyan emitters do.
vec3 bright_pass(vec3 c) {
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float sat = (mx - mn) / max(mx, 0.001);
	float thr = bloom_threshold + (1.0 - smoothstep(0.08, 0.45, sat)) * 0.22;
	return c * smoothstep(thr, thr + 0.22, mx);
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
	vec3 src = col;

	// Near cross (1 px) and wide cross (2 px): shared by the ink pass, the crispness pass and the glow core
	vec3 c_t  = texture(screen_tex, uv + vec2( 0.0,  -px.y)).rgb;
	vec3 c_l  = texture(screen_tex, uv + vec2(-px.x,  0.0 )).rgb;
	vec3 c_r  = texture(screen_tex, uv + vec2( px.x,  0.0 )).rgb;
	vec3 c_b  = texture(screen_tex, uv + vec2( 0.0,   px.y)).rgb;
	vec3 w_t  = texture(screen_tex, uv + vec2( 0.0,  -2.0 * px.y)).rgb;
	vec3 w_l  = texture(screen_tex, uv + vec2(-2.0 * px.x, 0.0)).rgb;
	vec3 w_r  = texture(screen_tex, uv + vec2( 2.0 * px.x, 0.0)).rgb;
	vec3 w_b  = texture(screen_tex, uv + vec2( 0.0,   2.0 * px.y)).rgb;

	// 3x3 Sobel luminance & chroma edge-ink pass (used on gl_compatibility; skipped on Forward+)
	float edge = 0.0;
	if (edge_strength > 0.001 && use_depth_outlines < 0.5) {
		vec3 c_tl = texture(screen_tex, uv + vec2(-px.x, -px.y)).rgb;
		vec3 c_tr = texture(screen_tex, uv + vec2( px.x, -px.y)).rgb;
		vec3 c_bl = texture(screen_tex, uv + vec2(-px.x,  px.y)).rgb;
		vec3 c_br = texture(screen_tex, uv + vec2( px.x,  px.y)).rgb;

		vec3 gx = -c_tl - 2.0 * c_l - c_bl + c_tr + 2.0 * c_r + c_br;
		vec3 gy = -c_tl - 2.0 * c_t - c_tr + c_bl + 2.0 * c_b + c_br;
		float edge_mag = length(gx) + length(gy);
		float luma_edge = abs(luma(gx)) + abs(luma(gy));
		float eff_thresh = max(0.04, edge_threshold - max(0.0, edge_strength - 0.84) * 0.06);
		float raw = max(edge_mag * 0.58, luma_edge * 0.90);

		// Step test. Across a real silhouette or facet crease the picture is different on the two
		// sides, so the 2 px straddling difference is as large as the Sobel response (Sobel = 4x a
		// step). A thin line or speck of surface texture reads the same on both sides: the wide
		// difference collapses and the mark is not inked. Removes interior shimmer without
		// softening or thinning the outlines themselves.
		vec3 sx = w_r - w_l;
		vec3 sy = w_b - w_t;
		float step_mag = max(length(sx) + length(sy), (abs(luma(sx)) + abs(luma(sy))) * 1.55);
		float support = smoothstep(0.30, 0.75, step_mag * 4.0 * 0.58 / max(raw, 0.0001));
		raw *= mix(1.0, support, edge_detail_reject);

		edge = smoothstep(eff_thresh, eff_thresh + 0.12, raw);
	}

	// Restrained local crispness (avoids amplifying specular pixel noise)
	vec3 blur = (c_t + c_b + c_l + c_r) * 0.25;
	col = clamp(col + (col - blur) * 0.18, 0.0, 1.0);

	// Highlight glow for lamps, magnesium flares, watch-fires & glowing runes: a bright-passed
	// 17-tap two-ring kernel with gaussian weights, screen-blended so it spreads a halo into the
	// dark around a source but cannot push already-bright snow past white.
	if (bloom_strength > 0.001) {
		vec2 r = px * bloom_radius * max(1.0, 1.0 / (px.y * 720.0));
		vec3 glow = bright_pass(src) * 0.16;
		glow += (bright_pass(c_t) + bright_pass(c_b) + bright_pass(c_l) + bright_pass(c_r)) * 0.035;
		glow += (bright_pass(w_t) + bright_pass(w_b) + bright_pass(w_l) + bright_pass(w_r)) * 0.035;
		// inner ring, 6 taps at 4 px
		vec2 r1 = r * 4.0;
		vec3 ring1 = bright_pass(texture(screen_tex, uv + r1 * vec2( 0.866,  0.5)).rgb);
		ring1 += bright_pass(texture(screen_tex, uv + r1 * vec2( 0.0,    1.0)).rgb);
		ring1 += bright_pass(texture(screen_tex, uv + r1 * vec2(-0.866,  0.5)).rgb);
		ring1 += bright_pass(texture(screen_tex, uv + r1 * vec2(-0.866, -0.5)).rgb);
		ring1 += bright_pass(texture(screen_tex, uv + r1 * vec2( 0.0,   -1.0)).rgb);
		ring1 += bright_pass(texture(screen_tex, uv + r1 * vec2( 0.866, -0.5)).rgb);
		// outer ring, 6 taps at 9 px, turned 30 degrees so the two rings interleave
		vec2 r2 = r * 9.0;
		vec3 ring2 = bright_pass(texture(screen_tex, uv + r2 * vec2( 1.0,  0.0)).rgb);
		ring2 += bright_pass(texture(screen_tex, uv + r2 * vec2( 0.5,  0.866)).rgb);
		ring2 += bright_pass(texture(screen_tex, uv + r2 * vec2(-0.5,  0.866)).rgb);
		ring2 += bright_pass(texture(screen_tex, uv + r2 * vec2(-1.0,  0.0)).rgb);
		ring2 += bright_pass(texture(screen_tex, uv + r2 * vec2(-0.5, -0.866)).rgb);
		ring2 += bright_pass(texture(screen_tex, uv + r2 * vec2( 0.5, -0.866)).rgb);
		glow += ring1 * 0.060 + ring2 * 0.033;
		glow *= bloom_strength * 3.2;
		col = 1.0 - (1.0 - col) * (1.0 - clamp(glow, 0.0, 1.0));
	}

	// Stage 1: figure-ground separation behind Dyer and in distant upper backdrop.
	// Keep Dyer's own core silhouette and the walkable lower play-lane crisp while
	// softening noisy ink, cross-hatching, and harsh contrast behind him.
	float bg_quiet = 0.0;
	// Dyer himself: hold back hatching, tone steps, dither, grain and fallback ink so his face and coat
	// stay clean. Independent of the Highlight Dyer setting.
	float dyer_core = 0.0;
	if (dyer_screen_uv.x >= -0.5) {
		dyer_core = (1.0 - smoothstep(0.070, 0.105, length((uv - dyer_screen_uv) * vec2(1.45, 0.78)))) * 0.85;
	}
	if (dyer_focus_strength > 0.001 && dyer_screen_uv.x >= -0.5) {
		vec2 d_delta = (uv - dyer_screen_uv) * vec2(1.45, 0.78);
		float d_len = length(d_delta);
		// Ring directly around/behind Dyer (leaves his immediate inner silhouette untouched)
		float ring = smoothstep(0.045, 0.095, d_len) * (1.0 - smoothstep(0.20, 0.44, d_len));
		// Upper background band (distant walls, cliffs, vaults; walkable floor uv.y > 0.66 stays crisp)
		float upper_bg = smoothstep(0.66, 0.24, uv.y);
		float play_floor_protect = 1.0 - smoothstep(0.62, 0.72, uv.y);
		bg_quiet = clamp((ring * 0.72 + upper_bg * 0.34) * play_floor_protect * clamp(dyer_focus_strength, 0.0, 1.5), 0.0, 0.85);
	}

	// 1931 silver-gelatin bleach-bypass chiaroscuro grade (preserves warm amber, crimson, & cyan)
	float lum = luma(col);
	vec3 bleach = mix(vec3(lum), col, 0.84);
	vec3 overlay_col = mix(
		2.0 * bleach * vec3(lum),
		1.0 - 2.0 * (1.0 - bleach) * (1.0 - vec3(lum)),
		step(0.5, lum)
	);
	float eff_contrast = contrast_boost * (1.0 - bg_quiet * 0.55);
	col = mix(col, overlay_col, eff_contrast);

	// Shadow toe: true black stays black, but the values just above it are spread apart so dark
	// stone keeps its planes instead of merging into one flat mass.
	float g_lum = luma(col);
	float toe = shadow_detail * clamp(contrast_boost / 0.22, 0.0, 1.5);
	float lifted = g_lum + toe * g_lum * pow(1.0 - g_lum, 6.0);
	col *= lifted / max(g_lum, 0.0001);

	// 1931 silver-halide flash-camera exposure pulse (soft highlight lift before shoulder roll-off)
	if (flash_pulse > 0.001) {
		vec3 flash_tint = vec3(1.04, 1.01, 0.94);
		col += flash_tint * flash_pulse * 0.42 * (1.0 - dist * 0.22);
	}

	// Highlight shoulder: roll the top of the range off smoothly instead of clipping to flat white
	vec3 over = max(col - vec3(0.86), vec3(0.0));
	col = min(col, vec3(0.86)) + 0.14 * (1.0 - exp(-over / 0.10));

	// Per-chapter shadow & highlight chiaroscuro grading
	lum = luma(col);
	float shadow_mask = 1.0 - smoothstep(0.06, 0.50, lum);
	col = mix(col, col * shadow_tint, shadow_mask * 0.38);
	float hi_mask = smoothstep(0.55, 0.95, lum);
	col = mix(col, col * highlight_tint, hi_mask * 0.26);

	// Mignola graphic-novel stepped tonal compression (gentle 5-band snap preserving color hue)
	if (chiaroscuro_steps > 0.001) {
		float clum = max(luma(col), 0.0001);
		float bands = 5.0;
		float q = (floor(clum * bands) + smoothstep(0.32, 0.68, fract(clum * bands))) / bands;
		float stepped_lum = mix(clum, q, chiaroscuro_steps * (1.0 - bg_quiet * 0.42) * (1.0 - dyer_core) * 0.52);
		col *= stepped_lum / clum;
	}

	// Engraving / pen-and-ink diagonal cross-hatching strictly inside mid-to-deep shadows
	vec3 ink_color = vec3(0.008, 0.012, 0.018);
	if (hatch_strength > 0.001) {
		float hlum = luma(col);
		float mid_sh = smoothstep(0.34, 0.14, hlum) * smoothstep(0.015, 0.06, hlum);
		float deep_sh = smoothstep(0.18, 0.06, hlum) * smoothstep(0.01, 0.04, hlum);
		// Pen strokes are laid out in 720p pixels, so the hatch keeps its pitch at 1440p and 4K
		// instead of shrinking to a grey film. A slow wobble breaks the ruler-straight lines.
		vec2 hp = FRAGCOORD.xy * (720.0 * SCREEN_PIXEL_SIZE.y);
		float wob = sin(hp.x * 0.021 + hp.y * 0.013) * 1.6;
		float s1 = smoothstep(0.62, 0.90, sin((hp.x + hp.y + wob) * 0.98));
		float s2 = smoothstep(0.68, 0.92, sin((hp.x - hp.y - wob) * 0.98));
		float hatch = clamp(s1 * mid_sh * 0.55 + s2 * deep_sh * 0.45, 0.0, 1.0);
		float eff_hatch = hatch_strength * (1.0 - bg_quiet * 0.68) * (1.0 - dyer_core);
		col = mix(col, ink_color, hatch * eff_hatch * 0.48);
	}

	// Apply crisp dark ink outlines along detected geometric creases & silhouettes.
	// Thickest along the foreground/play-lane (characters & usable objects), thinner on distant backdrops.
	float far_ink_fade = smoothstep(0.52, 0.08, uv.y) * 0.48;
	float eff_sobel_ink = edge_strength * (1.0 - bg_quiet * 0.58) * (1.0 - far_ink_fade) * (1.0 - dyer_core * 0.65);
	col = mix(col, ink_color, clamp(edge * eff_sobel_ink, 0.0, 1.0));

	// 4x4 Bayer ordered dither + 12fps 16mm silver-halide film grain
	float bayer = bayer4(ivec2(FRAGCOORD.xy));
	float film_t = floor(TIME * 12.0);
	float grain = film_hash(FRAGCOORD.xy * 0.5, film_t);
	col += vec3(bayer * dither_strength + grain * (grain_strength + sanity_strain * 0.022)) * (1.0 - dyer_core);

	// Subtle crimson/amber lens kiss when standing near a burning flare
	if (flare_kiss > 0.001) {
		float f_edge = smoothstep(0.28, 0.96, dist);
		col += vec3(0.24, 0.06, 0.03) * flare_kiss * f_edge * 0.55;
	}

	// Polar lens vignette (tightens subtly with low Sanity)
	float vig = smoothstep(0.38, 0.98 - sanity_strain * 0.14, dist);
	col *= 1.0 - vig * (vignette_strength + sanity_strain * 0.24);

	// Katabatic crystalline frost vignette around screen edges during whiteouts
	if (frost_amount > 0.001) {
		float crystal = film_hash(floor(uv * vec2(160.0, 90.0)), 3.0) * 0.5 + 0.5;
		float f_mask = smoothstep(0.42, 0.98, dist) * (0.65 + 0.35 * crystal);
		vec3 frost_col = vec3(0.76, 0.89, 0.98);
		col = mix(col, frost_col, clamp(f_mask * frost_amount * 0.52, 0.0, 0.65));
	}

	col *= brightness;
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
