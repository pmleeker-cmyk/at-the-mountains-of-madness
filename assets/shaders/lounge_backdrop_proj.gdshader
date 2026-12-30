shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_back;

// Projects a Blender Cycles render onto the real 3D Faculty Lounge geometry using
// the render camera's own View-Projection matrix so alignment stays exact across
// 16:9, 16:10, and 21:9 aspect ratios without sliding or edge gaps.
uniform sampler2D backdrop_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform mat4 render_cam_vp;

// Subtle live warm firelight flicker on the hearth, floor, and nearest chairs (0 on Low)
uniform float fire_flicker : hint_range(-0.25, 0.25) = 0.0;
uniform vec3 fire_origin = vec3(11.0, 0.78, -2.25);

// Faint reflection of Prof. Dyer in the polished herringbone floorboards (High only)
uniform sampler2D dyer_refl_tex : source_color, filter_linear, repeat_disable;
uniform float reflection_strength : hint_range(0.0, 0.4) = 0.0;
uniform vec4 rug_hearth_rect = vec4(9.18, 12.52, -1.48, 0.58);
uniform vec4 rug_fg_rect = vec4(9.95, 12.75, 2.22, 4.20);

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 clip = render_cam_vp * vec4(v_world_pos, 1.0);
	vec2 ndc = clip.xy / max(clip.w, 0.0001);
	// Godot clip +Y is up; texture UV.y = 0 is top
	vec2 proj_uv = vec2(ndc.x * 0.5 + 0.5, 0.5 - ndc.y * 0.5);
	proj_uv = clamp(proj_uv, vec2(0.001), vec2(0.999));

	vec3 col = texture(backdrop_tex, proj_uv).rgb;

	// Live slow warm flicker from the coal fire onto hearth, floor, and nearest chairs
	if (abs(fire_flicker) > 0.0005) {
		vec3 to_fire = fire_origin - v_world_pos;
		float d = length(to_fire);
		float ndotl = max(0.0, dot(normalize(v_world_normal), normalize(to_fire)));
		float falloff = exp(-d * 0.40) * (0.28 + 0.72 * ndotl);
		col *= vec3(1.0) + vec3(1.0, 0.50, 0.14) * (fire_flicker * falloff);
	}

	// Faint blurred reflection of Prof. Dyer in exposed polished floorboards (masked off rugs!)
	if (reflection_strength > 0.001 && v_world_pos.y < 0.035 && v_world_normal.y > 0.85) {
		bool on_hearth_rug = (v_world_pos.x > rug_hearth_rect.x && v_world_pos.x < rug_hearth_rect.y &&
			v_world_pos.z > rug_hearth_rect.z && v_world_pos.z < rug_hearth_rect.w);
		bool on_fg_rug = (v_world_pos.x > rug_fg_rect.x && v_world_pos.x < rug_fg_rect.y &&
			v_world_pos.z > rug_fg_rect.z && v_world_pos.z < rug_fg_rect.w);
		if (!on_hearth_rug && !on_fg_rug) {
			vec2 r_uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
			vec2 r_px = vec2(1.0 / 480.0, 1.0 / 270.0) * 1.8;
			vec4 r0 = texture(dyer_refl_tex, r_uv);
			vec4 r1 = texture(dyer_refl_tex, r_uv + vec2(r_px.x, 0.0));
			vec4 r2 = texture(dyer_refl_tex, r_uv - vec2(r_px.x, 0.0));
			vec4 r3 = texture(dyer_refl_tex, r_uv + vec2(0.0, r_px.y * 1.6));
			vec4 r4 = texture(dyer_refl_tex, r_uv - vec2(0.0, r_px.y * 1.6));
			vec4 refl = (r0 * 2.0 + r1 + r2 + r3 + r4) / 6.0;
			float fresnel = pow(1.0 - max(0.0, dot(NORMAL, VIEW)), 1.6);
			float r_mix = clamp(refl.a * reflection_strength * (0.55 + 0.45 * fresnel), 0.0, 0.28);
			col = mix(col, refl.rgb * vec3(0.88, 0.78, 0.66), r_mix);
		}
	}

	ALBEDO = max(col, vec3(0.0));
}
