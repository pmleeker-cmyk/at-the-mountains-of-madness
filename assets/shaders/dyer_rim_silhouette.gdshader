shader_type spatial;
// Thin, pale warm-vellum silhouette edge for Prof. Dyer.
// Attached as next_pass on Dyer's opaque rig materials so it reads cleanly
// against both black-inked scenery and dark shadows in Forward+ and gl_compatibility,
// without splitting hard-edged geometry or altering base matte materials.
render_mode unshaded, fog_disabled, cull_back, depth_draw_never;

uniform vec3 rim_color : source_color = vec3(0.99, 0.95, 0.84);
uniform float rim_strength : hint_range(0.0, 2.2) = 1.15;
uniform float rim_power : hint_range(1.0, 5.0) = 1.85;
uniform float edge_inner : hint_range(0.02, 0.90) = 0.18;
uniform float edge_outer : hint_range(0.20, 0.98) = 0.68;

void fragment() {
	if (rim_strength <= 0.001) {
		discard;
	}
	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, rim_power);
	// Sharpen into a thin, crisp graphic-novel pale rim along Dyer's outer silhouette
	// Widen the ramp to at least two pixels so the line never breaks into stair-steps.
	float soft = max(fwidth(fresnel), 0.02);
	float band = smoothstep(edge_inner + 0.16 - soft, edge_outer + 0.20 + soft, fresnel);
	float alpha = clamp(band * rim_strength * 0.30, 0.0, 0.48);
	if (alpha <= 0.01) {
		discard;
	}
	ALBEDO = rim_color;
	ALPHA = alpha;
}
