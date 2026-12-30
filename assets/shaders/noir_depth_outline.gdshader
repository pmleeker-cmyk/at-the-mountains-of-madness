shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled;
// Dyer's materials write 1 to the stencil buffer. Skipping those pixels keeps ink lines off his face
// and coat; the outline around him stays, because it is drawn on the pixels just behind him.
stencil_mode read, compare_not_equal, 1;

// Forward+ 3D depth + normal-buffer Mignola ink outline pass.
// Inks real 3D silhouettes and sharp architectural creases only — never floor
// shadows or surface texture grain — and fades smoothly into distant mist.

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D norm_rough_tex : hint_normal_roughness_texture, repeat_disable, filter_nearest;

uniform float outline_strength : hint_range(0.0, 1.5) = 0.84;
uniform float depth_threshold : hint_range(0.05, 1.5) = 0.34;
uniform float normal_threshold : hint_range(0.15, 1.2) = 0.52;
uniform float depth_fade_start : hint_range(5.0, 40.0) = 12.2;
uniform float depth_fade_end : hint_range(15.0, 80.0) = 25.5;
uniform float near_boost_start : hint_range(2.0, 20.0) = 8.5;
uniform float near_boost_end : hint_range(4.0, 30.0) = 16.5;
uniform float far_normal_cut : hint_range(0.0, 1.0) = 0.0;
// Line weight in pixels at 720p. It scales with the viewport height, so the ink is the same
// weight on a 1440p or 4K desktop instead of thinning to a hair.
uniform float ink_width : hint_range(0.5, 3.0) = 1.5;
uniform vec3 ink_color : source_color = vec3(0.008, 0.012, 0.018);
// Stage 1: soften distracting ink on background surfaces behind Dyer while keeping
// Dyer and the walkable/interactive lane razor-crisp.
uniform vec2 dyer_screen_uv = vec2(-10.0, -10.0);
uniform float dyer_depth : hint_range(2.0, 40.0) = 11.4;
uniform float dyer_focus_strength : hint_range(0.0, 1.6) = 1.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float linear_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).x;
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
	vec4 view = inv_proj * vec4(ndc, 1.0);
	return -view.z / max(view.w, 0.0001);
}

vec3 view_normal(vec2 uv) {
	vec3 n = texture(norm_rough_tex, uv).xyz * 2.0 - 1.0;
	return normalize(n + vec3(0.0, 0.0, 0.0001));
}

void fragment() {
	if (outline_strength <= 0.001) {
		discard;
	}
	vec2 uv = SCREEN_UV;
	vec2 px = ink_width * max(1.0, VIEWPORT_SIZE.y / 720.0) / VIEWPORT_SIZE;

	float dc = linear_depth(uv, INV_PROJECTION_MATRIX);
	float dl = linear_depth(uv + vec2(-px.x, 0.0), INV_PROJECTION_MATRIX);
	float dr = linear_depth(uv + vec2( px.x, 0.0), INV_PROJECTION_MATRIX);
	float dt = linear_depth(uv + vec2(0.0, -px.y), INV_PROJECTION_MATRIX);
	float db = linear_depth(uv + vec2(0.0,  px.y), INV_PROJECTION_MATRIX);
	// The nearest surface under this pixel's cross decides how far away the line is. Leave the sky and
	// the far background un-inked, but still ink the pixel just outside a near shape that stands against them.
	float d_near = min(dc, min(min(dl, dr), min(dt, db)));
	if (d_near >= depth_fade_end) {
		discard;
	}

	// One-sided depth jump: ink only the pixel BEHIND a silhouette (the centre is farther than a
	// neighbour). A symmetric test inks both sides of every edge, so a thin grate bar or railing was
	// drawn as two lines that merged into a blob; this draws one line a side and leaves the bar clean.
	float d_diff = max(max(dc - dl, dc - dr), max(dc - dt, dc - db));
	dc = d_near;
	vec3 nc = view_normal(uv);
	float grazing = clamp(1.0 - abs(nc.z), 0.0, 1.0);
	float d_thresh = depth_threshold * (1.0 + grazing * 1.8) * (0.04 * dc + 0.35);
	float depth_edge = smoothstep(d_thresh, d_thresh * 1.9, d_diff);

	// Normal discontinuity catches crisp stone facets & architectural creases
	vec3 nl = view_normal(uv + vec2(-px.x, 0.0));
	vec3 nr = view_normal(uv + vec2( px.x, 0.0));
	vec3 nt = view_normal(uv + vec2(0.0, -px.y));
	vec3 nb = view_normal(uv + vec2(0.0,  px.y));
	float n_diff = max(max(length(nc - nl), length(nc - nr)), max(length(nc - nt), length(nc - nb)));
	float normal_edge = smoothstep(normal_threshold, normal_threshold + 0.32, n_diff);

	// Distance fade: bold ink on characters/usable lane, thin on midground scenery, almost none in distance
	float near_boost = mix(1.28, 0.62, smoothstep(near_boost_start, near_boost_end, dc));
	float dist_fade = (1.0 - smoothstep(depth_fade_start, depth_fade_end - 2.5, dc));
	float normal_far_fade = 1.0 - smoothstep(near_boost_start + 0.8, depth_fade_end - 2.2, dc) * far_normal_cut;

	// Reduce ink clutter on background surfaces strictly behind Dyer's plane
	float bg_quiet = 1.0;
	if (dyer_focus_strength > 0.001 && dyer_screen_uv.x >= -0.5) {
		float behind_dyer = smoothstep(dyer_depth + 0.35, dyer_depth + 1.85, dc);
		vec2 d_delta = (uv - dyer_screen_uv) * vec2(1.55, 0.82);
		float halo = 1.0 - smoothstep(0.06, 0.36, length(d_delta));
		float cut = clamp(behind_dyer * (0.34 + 0.48 * halo) * clamp(dyer_focus_strength, 0.0, 1.5), 0.0, 0.84);
		bg_quiet = 1.0 - cut;
	}

	float edge = max(depth_edge, normal_edge * 0.68 * normal_far_fade) * dist_fade * bg_quiet * near_boost;
	float alpha = clamp(edge * outline_strength, 0.0, 0.96);

	if (alpha <= 0.01) {
		discard;
	}
	ALBEDO = ink_color;
	ALPHA = alpha;
}
