shader_type spatial;
render_mode blend_mul, depth_draw_never, fog_disabled, ambient_light_disabled, cull_back;

// Real-time firelight shadow catcher for live 3D characters (Prof. Dyer & Dr. Mercer)
// over the Cycles-rendered Faculty Lounge floor and rugs.
// Lit exclusively by RpgLoungeCharShadowSpot (near-zero distance/angle attenuation inside cone),
// so ATTENUATION == 1.0 where unshadowed and drops smoothly to 0.0 inside character shadows.
uniform vec3 shadow_tint : source_color = vec3(0.26, 0.21, 0.24);
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.72;
uniform vec3 fire_origin = vec3(11.0, 0.85, -2.25);

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = vec3(1.0);
}

void light() {
	// Respond ONLY to RpgLoungeCharShadowSpot (tagged pure green) so world/character lights never overwrite DIFFUSE_LIGHT
	if (LIGHT_COLOR.g > 0.9 && LIGHT_COLOR.r < 0.05 && LIGHT_COLOR.b < 0.05) {
		float sh = smoothstep(0.08, 0.90, clamp(1.0 - ATTENUATION, 0.0, 1.0));
		// Soft radial distance fade away from the fire + smooth UV border fade so quad edges never show
		float dist_fire = length(v_world_pos.xz - fire_origin.xz);
		float dist_fade = 1.0 - smoothstep(6.0, 12.5, dist_fire);
		float edge_x = smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.92, UV.x);
		float edge_y = smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.92, UV.y);
		float mask = sh * shadow_strength * dist_fade * edge_x * edge_y;
		DIFFUSE_LIGHT = mix(vec3(1.0), shadow_tint, clamp(mask, 0.0, 0.85));
	}
}
