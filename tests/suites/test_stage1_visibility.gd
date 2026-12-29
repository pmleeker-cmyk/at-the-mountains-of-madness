class_name TestStage1Visibility
extends RefCounted
## Verification suite for Stage 1 (Make Dyer Easy to See):
##   - Highlight Dyer setting (Off / Subtle default / Strong) + settings.cfg persistence + UI controls
##   - Thin pale silhouette rim overlay on both parka & professor rigs (Forward+ & gl_compatibility)
##   - Consistent warm rust-ochre scarf accent on both rigs
##   - Stealth readability (dims when hidden/hidden_full without vanishing)
##   - Foreground occluder fading behind cover props and clean restore when clear
##   - Post-FX shader focus uniforms (dyer_screen_uv, dyer_focus_strength)
##   - HUD prompt, danger warning, and floating text clearance off Dyer's head & body


static func run(runner: Node, main: MainGame, sandbox_dir: String) -> void:
	runner._wipe_sandbox()
	GameState.set_storage_dir(sandbox_dir)

	# 1. Highlight Dyer setting default, validation, persistence & JournalScreen controls
	var default_ok := GameState.dyer_highlight == "subtle" and is_equal_approx(GameState.get_dyer_highlight_factor(), 1.0)
	GameState.set_dyer_highlight("strong")
	var strong_ok := GameState.dyer_highlight == "strong" and GameState.get_dyer_highlight_factor() > 1.3
	GameState.set_dyer_highlight("bogus_mode")
	var fallback_ok := GameState.dyer_highlight == "subtle"
	GameState.set_dyer_highlight("off")
	GameState.dyer_highlight = "subtle"
	GameState.load_settings()
	var persist_ok := GameState.dyer_highlight == "off"
	GameState.set_dyer_highlight("subtle")
	var j_btns: Dictionary = main.modals.journal._highlight_btns
	var ui_ok := j_btns.has("off") and j_btns.has("subtle") and j_btns.has("strong")
	if ui_ok:
		for k in ["off", "subtle", "strong"]:
			var b: Button = j_btns[k]
			if b == null or b.focus_mode != Control.FOCUS_ALL:
				ui_ok = false
	runner._assert(default_ok and strong_ok and fallback_ok and persist_ok and ui_ok,
		"Stage 1 Setting: Highlight Dyer defaults to subtle, validates modes, persists in settings.cfg, and exposes focusable OFF/SUBTLE/STRONG UI buttons")

	# 2. Pale silhouette rim overlay & warm scarf accent on both rigs
	var parka_has_rim := false
	for mi_n in main.actors.dyer_parka_rig.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi.material_overlay == main.actors._dyer_rim_mat and main.actors._dyer_rim_mat != null:
			parka_has_rim = true
			break
	var prof_has_rim := false
	for mi_n in main.actors.dyer_professor_rig.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi.material_overlay == main.actors._dyer_rim_mat and main.actors._dyer_rim_mat != null:
			prof_has_rim = true
			break
	var has_parka_accent := main.actors.dyer_parka_rig.find_child("DyerAccentScarf", true, false) != null
	var has_prof_accent := main.actors.dyer_professor_rig.find_child("ProfAccentScarf", true, false) != null
	runner._assert(parka_has_rim and prof_has_rim and has_parka_accent and has_prof_accent,
		"Stage 1 Silhouette & Accent: Both parka and professor rigs carry the pale rim silhouette overlay and consistent warm rust-ochre scarf accent")

	# 2b. Clean finish: every opaque Dyer surface marks the stencil buffer (no ink drawn over him) and sits on
	# his own light layer, his carried lamps skip that layer, and his portrait light touches only him
	var finish_ok := true
	var finish_count := 0
	for rig in [main.actors.dyer_parka_rig, main.actors.dyer_professor_rig]:
		for mi_n in (rig as Node3D).find_children("*", "MeshInstance3D", true, false):
			var fmi := mi_n as MeshInstance3D
			finish_ok = finish_ok and fmi.layers == Actors3D.DYER_LIGHT_LAYER
			for s in range(fmi.mesh.get_surface_count() if fmi.mesh else 0):
				var fmat := fmi.mesh.surface_get_material(s) as BaseMaterial3D
				if fmat != null and fmat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
					finish_count += 1
					finish_ok = finish_ok and fmat.stencil_reference == Actors3D.DYER_STENCIL_REF and fmat.stencil_flags == BaseMaterial3D.STENCIL_FLAG_WRITE
	var lamps_ok := (main.actors.dyer_halo.light_cull_mask & Actors3D.DYER_LIGHT_LAYER) == 0 and (main.actors.dyer_belt_lantern.light_cull_mask & Actors3D.DYER_LIGHT_LAYER) == 0
	var key_ok := main.actors.dyer_key != null and main.actors.dyer_key.light_cull_mask == Actors3D.DYER_LIGHT_LAYER
	runner._assert(finish_ok and finish_count >= 20 and lamps_ok and key_ok,
		"Dyer Clean Finish: %d opaque surfaces carry the no-ink stencil mark and Dyer's own light layer; carried lamps skip him and his portrait light touches only him" % finish_count)

	# 3. Rim strength responds to Off / Subtle / Strong and stays readable in Stealth
	GameState.build_expedition("81S-777", "standard")
	main.rebuild_all()
	main.start_expedition()
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState.hidden = false
	GameState.hidden_full = false
	GameState.set_dyer_highlight("off")
	main.actors.sync_visuals(0.05, false)
	var rim_off := main.actors.get_dyer_rim_strength()
	GameState.set_dyer_highlight("subtle")
	main.actors.sync_visuals(0.05, false)
	var rim_subtle := main.actors.get_dyer_rim_strength()
	GameState.set_dyer_highlight("strong")
	main.actors.sync_visuals(0.05, false)
	var rim_strong := main.actors.get_dyer_rim_strength()
	GameState.set_dyer_highlight("subtle")
	GameState.hidden = true
	GameState.hidden_full = true
	main.actors.sync_visuals(0.05, false)
	var rim_hidden := main.actors.get_dyer_rim_strength()
	var halo_dimmed := main.actors.dyer_belt_lantern.light_energy < 0.6
	GameState.hidden = false
	GameState.hidden_full = false
	runner._assert(rim_off <= 0.001 and rim_subtle > 0.5 and rim_strong > rim_subtle and rim_hidden < rim_subtle and rim_hidden >= 0.30 and halo_dimmed,
		"Stage 1 Stealth & Modes: Rim scales Off(%.2f) < Subtle(%.2f) < Strong(%.2f) and dims in full stealth(%.2f) without vanishing" % [rim_off, rim_subtle, rim_strong, rim_hidden])

	# 4. Foreground occluder fading behind FgCover_0 and clean restore when clear
	GameState.player_x = 10.5
	GameState.player_y = 0.0
	GameState.player_z = 0.0
	var occ_behind := main.world_builder.update_occluder_fades(Vector3(10.5, 0.0, 0.0))
	var faded_count_behind := main.world_builder.faded_occluder_count
	var occ_clear := main.world_builder.update_occluder_fades(Vector3(3.5, 0.0, 0.0))
	var faded_count_clear := main.world_builder.faded_occluder_count
	runner._assert(occ_behind and faded_count_behind >= 1 and (not occ_clear) and faded_count_clear == 0,
		"Stage 1 Occlusion Fade: Foreground cover fades when Dyer stands behind FgCover_0 (faded=%d) and restores cleanly when clear (faded=%d)" % [faded_count_behind, faded_count_clear])

	# 5. Post-FX shader receives Dyer screen UV and highlight focus strength
	GameState.player_x = 8.0
	GameState.player_y = 0.0
	GameState.player_z = 0.0
	main.actors.snap_camera()
	GameState.set_dyer_highlight("subtle")
	main.step_simulation(0.05)
	var smat := main._post_fx_rect.material as ShaderMaterial
	var uv_param: Vector2 = smat.get_shader_parameter("dyer_screen_uv")
	var focus_subtle: float = float(smat.get_shader_parameter("dyer_focus_strength"))
	GameState.set_dyer_highlight("off")
	main.step_simulation(0.05)
	var focus_off: float = float(smat.get_shader_parameter("dyer_focus_strength"))
	GameState.set_dyer_highlight("subtle")
	runner._assert(uv_param.x > 0.05 and uv_param.x < 0.95 and uv_param.y > 0.05 and uv_param.y < 0.95 and is_equal_approx(focus_subtle, 1.0) and is_equal_approx(focus_off, 0.0),
		"Stage 1 Post-FX Focus: antarctic_noir shader receives live dyer_screen_uv=%s and dyer_focus_strength (subtle=%.2f, off=%.2f)" % [str(uv_param), focus_subtle, focus_off])

	# 6. Prompts, danger warnings, and floating texts stay clear of Dyer's head and body
	var hx := float(GameState.hotspots[0]["x"]) if GameState.hotspots.size() > 0 else 8.0
	GameState.player_x = hx
	GameState.player_y = 0.0
	GameState.player_z = 0.0
	GameState.shoggoth_stun = 0.0
	GameState.shoggoth_state = "HUNT"
	GameState.shoggoth_windup = 0.45
	GameState.shoggoth_x = hx + 4.2
	main.actors.snap_camera()
	main.hud._on_float_text(hx, 1.2, "+TEST", Color.WHITE)
	main.step_simulation(0.05)
	var cam := main.get_viewport().get_camera_3d()
	var dyer_rect := main.hud.get_dyer_screen_rect(cam)
	var prompt_ok := true
	if main.hud._prompt_panel.visible:
		var pr := Rect2(main.hud._prompt_panel.position, main.hud._prompt_panel.get_combined_minimum_size().max(main.hud._prompt_panel.size))
		prompt_ok = not pr.intersects(dyer_rect)
	var danger_ok := true
	if main.hud._danger_panel.visible:
		var dr := Rect2(main.hud._danger_panel.position, main.hud._danger_panel.get_combined_minimum_size().max(main.hud._danger_panel.size))
		danger_ok = not dr.intersects(dyer_rect)
	var float_ok := true
	for it in main.hud._float_items:
		var lbl: Label = it["label"]
		var fr := Rect2(lbl.position, lbl.get_combined_minimum_size().max(lbl.size))
		if fr.intersects(dyer_rect):
			float_ok = false
	GameState.shoggoth_stun = 99.0
	runner._assert(dyer_rect.size.x > 30.0 and prompt_ok and danger_ok and float_ok,
		"Stage 1 HUD Clearance: Prompt, danger tag, and floating labels stay completely clear of Dyer's head/body rect (%s)" % str(dyer_rect))

	# 7. Part 3 Polish: 512px parka & tweed textures, smooth 0.15s uniform light-tint cover fade, and ink-free companions
	var parka_tex_w := 0
	for mi_n in main.actors.dyer_parka_rig.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
				if mat != null and mat.resource_name == "DyerParka" and mat.albedo_texture != null:
					parka_tex_w = maxi(parka_tex_w, mat.albedo_texture.get_width())
	var tweed_tex_w := 0
	for mi_n in main.actors.dyer_professor_rig.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
				if mat != null and mat.resource_name == "ProfTweed" and mat.albedo_texture != null:
					tweed_tex_w = maxi(tweed_tex_w, mat.albedo_texture.get_width())

	# Smooth 0.15s cover fade & uniform light tint behind Lake's Camp crate (x = 10.5)
	main.world_builder.update_occluder_fades(Vector3(3.5, 0.0, 0.0), -1.0)
	main.world_builder.update_occluder_fades(Vector3(10.5, 0.0, 0.0), 0.075)
	var mid_fade_ok := false
	var uniform_mat_ok := false
	for e in main.world_builder._occluder_entries:
		if float(e.get("fade_t", 0.0)) > 0.25 and float(e.get("fade_t", 0.0)) < 0.75:
			mid_fade_ok = true
			var fm := e.get("fade_mat") as StandardMaterial3D
			if fm != null and fm.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_ALWAYS and fm.albedo_texture == null and fm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				uniform_mat_ok = true
	main.world_builder.update_occluder_fades(Vector3(10.5, 0.0, 0.0), 0.20)
	main.world_builder.update_occluder_fades(Vector3(3.5, 0.0, 0.0), 0.20)
	var restored_ok := main.world_builder.faded_occluder_count == 0

	# Companion clean ink: field companion carries stencil mark (no ink over face/clothes) while staying off Dyer's portrait light layer
	var comp_rig := main.actors.build_field_companion_rig("armitage")
	var comp_stencil_ok := comp_rig != null
	var comp_surfaces := 0
	if comp_rig != null:
		for mi_n in comp_rig.find_children("*", "MeshInstance3D", true, false):
			var cmi := mi_n as MeshInstance3D
			comp_stencil_ok = comp_stencil_ok and cmi.layers != Actors3D.DYER_LIGHT_LAYER
			for s in range(cmi.mesh.get_surface_count() if cmi.mesh else 0):
				var cmat := cmi.mesh.surface_get_material(s) as BaseMaterial3D
				if cmat != null and cmat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
					comp_surfaces += 1
					comp_stencil_ok = comp_stencil_ok and cmat.stencil_reference == Actors3D.DYER_STENCIL_REF and cmat.stencil_flags == BaseMaterial3D.STENCIL_FLAG_WRITE
		comp_rig.queue_free()
	runner._assert(parka_tex_w >= 512 and tweed_tex_w >= 512 and mid_fade_ok and uniform_mat_ok and restored_ok and comp_stencil_ok and comp_surfaces >= 5,
		"Part 3 Dyer Polish: Parka(%dpx) & Tweed(%dpx) >=512px, smooth 0.15s uniform cover fade (mid=%s, mat=%s), and companion clean ink (%d surfaces off Dyer light layer)" % [parka_tex_w, tweed_tex_w, str(mid_fade_ok), str(uniform_mat_ok), comp_surfaces])
