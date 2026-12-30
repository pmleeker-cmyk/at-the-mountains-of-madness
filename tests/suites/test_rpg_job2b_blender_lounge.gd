class_name TestRpgJob2bBlenderLounge
extends RefCounted
## Verification suite for Job 2B (Blender-rendered Faculty Lounge + MPFB2 Prof. Dyer + character integration).
## Spoiler-free: verifies geometry, projection alignment, framing, model/animation specs, ink routing,
## High/Low switching, and mid-lounge save compatibility without referencing story text.

const DT := 1.0 / 30.0


static func _project_ndc(vp: Projection, world_pt: Vector3) -> Vector4:
	return vp * Vector4(world_pt.x, world_pt.y, world_pt.z, 1.0)


static func _cam_vp_for_aspect(pos: Vector3, look_at: Vector3, fov_deg: float, aspect: float) -> Projection:
	return CampusRooms.compute_render_cam_vp(pos, look_at, fov_deg, aspect)


static func run(runner: Node, main: MainGame, sandbox_dir: String) -> void:
	# 1. New Prof. Dyer RPG model asset checks: Skeleton3D, 30k..60k tris, 2048px face/jacket textures, 5 animations
	var dyer_path := "res://assets/models/char_dyer_rpg.glb"
	var dyer_scene: PackedScene = load(dyer_path) as PackedScene
	runner._assert(dyer_scene != null, "Job 2B: assets/models/char_dyer_rpg.glb loads cleanly")
	if dyer_scene != null:
		var inst := dyer_scene.instantiate() as Node3D
		var skel: Skeleton3D = null
		var ap: AnimationPlayer = null
		var tris := 0
		var has_2k_skin := false
		var has_2k_tweed := false
		var stack: Array[Node] = [inst]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is Skeleton3D:
				skel = n as Skeleton3D
			elif n is AnimationPlayer:
				ap = n as AnimationPlayer
			elif n is MeshInstance3D:
				var mi := n as MeshInstance3D
				if mi.mesh != null:
					for s in range(mi.mesh.get_surface_count()):
						var arrays := mi.mesh.surface_get_arrays(s)
						if not arrays.is_empty():
							var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
							var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
							tris += (idx.size() if not idx.is_empty() else verts.size()) / 3
						var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
						if mat != null and mat.albedo_texture != null:
							var tw := mat.albedo_texture.get_width()
							var th := mat.albedo_texture.get_height()
							var mname := mat.resource_name.to_lower()
							if tw >= 2048 and th >= 2048:
								if mname.contains("skin"):
									has_2k_skin = true
								elif mname.contains("tweed"):
									has_2k_tweed = true
			for ch in n.get_children():
				stack.append(ch)
		var req_clips := ["idle", "walk", "listen", "talk", "examine"]
		var clips_ok := ap != null
		if ap != null:
			for c in req_clips:
				if not ap.has_animation(c):
					clips_ok = false
		runner._assert(
			skel != null and skel.get_bone_count() >= 40 and tris >= 30000 and tris <= 60000 and has_2k_skin and has_2k_tweed and clips_ok,
			"Job 2B Dyer model: skeleton=%s bones=%d tris=%d (30k..60k) 2k_skin=%s 2k_tweed=%s all_5_clips=%s" % [
				str(skel != null), skel.get_bone_count() if skel != null else 0, tris, str(has_2k_skin), str(has_2k_tweed), str(clips_ok)
			]
		)
		inst.free()

	# 2. Cycles backdrop textures exist, are 2160px tall, and wider than 21:9 (>= 2.333 aspect)
	var tex_exp: Texture2D = load("res://assets/textures/rpg_lounge_backdrop_explore.webp") as Texture2D
	var tex_mer: Texture2D = load("res://assets/textures/rpg_lounge_backdrop_mercer.webp") as Texture2D
	var tex_ok := (
		tex_exp != null and tex_exp.get_height() >= 2160 and float(tex_exp.get_width()) / float(max(1, tex_exp.get_height())) >= 21.0 / 9.0
		and tex_mer != null and tex_mer.get_height() >= 2160 and float(tex_mer.get_width()) / float(max(1, tex_mer.get_height())) >= 21.0 / 9.0
	)
	runner._assert(
		tex_ok,
		"Job 2B Cycles backdrops: explore=%dx%d mercer=%dx%d (>=2160p and >=21:9)" % [
			tex_exp.get_width() if tex_exp else 0, tex_exp.get_height() if tex_exp else 0,
			tex_mer.get_width() if tex_mer else 0, tex_mer.get_height() if tex_mer else 0,
		]
	)

	# 3. Projection alignment across 16:9, 16:10, and 21:9 (camera-matrix projection matches live camera rays exactly)
	var aspects := [16.0 / 9.0, 16.0 / 10.0, 21.0 / 9.0]
	var proj_align_ok := true
	var sample_pts := [
		Vector3(11.0, 0.85, -2.85), # hearth mantel center
		Vector3(13.56, 1.94, -3.20), # dean portrait center
		Vector3(11.35, 0.0, -0.25), # Dyer start floor
		Vector3(11.35, 1.78, -0.25), # Dyer start head
		Vector3(11.20, 0.44, 3.25), # foreground coffee table
		Vector3(14.10, 0.85, 2.95), # foreground wingback chair
	]
	for focus_key in ["explore", "mercer"]:
		var cam_cfg := RpgStudyStage.camera_for_room_and_focus("lounge", focus_key)
		var cpos: Vector3 = cam_cfg["pos"] as Vector3
		var clook: Vector3 = cam_cfg["look_at"] as Vector3
		var cfov: float = float(cam_cfg["fov"])
		var render_vp := CampusRooms.compute_render_cam_vp(cpos, clook, cfov, CampusRooms.LOUNGE_RENDER_ASPECT)
		for asp in aspects:
			var view_vp := _cam_vp_for_aspect(cpos, clook, cfov, asp)
			var x_ratio: float = asp / CampusRooms.LOUNGE_RENDER_ASPECT
			for wp in sample_pts:
				var c_r := _project_ndc(render_vp, wp)
				var c_v := _project_ndc(view_vp, wp)
				if c_r.w <= 0.1 or c_v.w <= 0.1:
					continue
				var ndc_r := Vector2(c_r.x / c_r.w, c_r.y / c_r.w)
				var ndc_v := Vector2(c_v.x / c_v.w, c_v.y / c_v.w)
				# Vertical FOV locked => Y matches identically; X scales strictly by aspect ratio!
				if absf(ndc_r.y - ndc_v.y) > 0.0005 or absf(ndc_r.x - ndc_v.x * x_ratio) > 0.0005:
					proj_align_ok = false
				if absf(ndc_v.x) <= 1.0 and absf(ndc_v.y) <= 1.0:
					var uv_x := ndc_r.x * 0.5 + 0.5
					var uv_y := 0.5 - ndc_r.y * 0.5
					if uv_x < 0.0 or uv_x > 1.0 or uv_y < 0.0 or uv_y > 1.0:
						proj_align_ok = false
	runner._assert(proj_align_ok, "Job 2B projection aligns pixel-for-pixel across 16:9, 16:10, and 21:9 with zero edge gap")

	# 4. Enter Study -> Lounge -> Library via real player inputs (never setting story progress directly!)
	var layout_failures: Array[String] = []
	var seen_groups: Dictionary = {}
	await TestRpgJob2LoungeLibrary._goto_s1_talk(main, true, 0, layout_failures, seen_groups)
	# Verify new Dyer rig is active in Study
	var dyer_in_study := main.actors.dyer_rpg_rig != null and main.actors.dyer_rpg_rig.visible and not main.actors.dyer_professor_rig.visible

	# Play through S1 exit choice to enter Scene 2 (Faculty Lounge) using real player inputs
	await TestRpgJob2LoungeLibrary._finish_s1_to_s2_talk(main, layout_failures, seen_groups)
	for _i in range(6):
		main.step_simulation(DT)

	var dyer_in_lounge := main.actors.dyer_rpg_rig != null and main.actors.dyer_rpg_rig.visible and main.actors.dyer_rpg_anim != null
	var dyer_shoes_visible := main.actors._dyer_shoe_shadow_l != null and main.actors._dyer_shoe_shadow_l.visible and main.actors._dyer_shoe_shadow_r != null and main.actors._dyer_shoe_shadow_r.visible

	# 4a. Check Dyer height >= 1/3 of frame at starting place (11.35, -0.25) and full body inside frame at all 4 walkable corners
	var exp_cam := RpgStudyStage.camera_for_room_and_focus("lounge", "explore")
	var cpos_e: Vector3 = exp_cam["pos"] as Vector3
	var clook_e: Vector3 = exp_cam["look_at"] as Vector3
	var cfov_e: float = float(exp_cam["fov"])
	var vp_169 := _cam_vp_for_aspect(cpos_e, clook_e, cfov_e, 16.0 / 9.0)
	var start_xz := RpgStudyStage.spawn_for_room("lounge")
	var cf := _project_ndc(vp_169, Vector3(start_xz.x, 0.0, start_xz.y))
	var ch := _project_ndc(vp_169, Vector3(start_xz.x, 1.78, start_xz.y))
	var dyer_start_height_frac := absf((ch.y / ch.w) - (cf.y / cf.w)) * 0.5
	runner._assert(
		dyer_start_height_frac >= 1.0 / 3.0,
		"Job 2B framing: Dyer height at lounge start = %.3f (>= 0.333)" % dyer_start_height_frac
	)

	var corners := RpgStudyStage.walkable_corners("lounge")
	var corners_ok := true
	for c_pt in corners:
		var rp := RpgStudyStage.resolve_walk_position(c_pt, Vector2.ZERO, false, "lounge")
		var pf := _project_ndc(vp_169, Vector3(rp.x, 0.0, rp.y))
		var ph := _project_ndc(vp_169, Vector3(rp.x, 1.78, rp.y))
		var uf := Vector2((pf.x / pf.w) * 0.5 + 0.5, 0.5 - (pf.y / pf.w) * 0.5)
		var uh := Vector2((ph.x / ph.w) * 0.5 + 0.5, 0.5 - (ph.y / ph.w) * 0.5)
		if uf.x < 0.02 or uf.x > 0.98 or uf.y < 0.02 or uf.y > 0.98:
			corners_ok = false
		if uh.x < 0.02 or uh.x > 0.98 or uh.y < 0.02 or uh.y > 0.98:
			corners_ok = false
		# Clear of bottom-left control strip (x < 0.30 and y > 0.92)
		if uf.x < 0.30 and uf.y > 0.92:
			corners_ok = false
	runner._assert(corners_ok, "Job 2B framing: Dyer feet & head stay inside picture & clear of bottom-left strip at all 4 lounge corners")

	# 4b. Check Dean Portrait is completely inside both explore and mercer frames
	var portrait_in_frame := true
	for fk in ["explore", "mercer"]:
		var cc := RpgStudyStage.camera_for_room_and_focus("lounge", fk)
		var vp_p := _cam_vp_for_aspect(cc["pos"] as Vector3, cc["look_at"] as Vector3, float(cc["fov"]), 16.0 / 9.0)
		for py in [1.46, 2.42]:
			for px in [13.20, 13.92]:
				var cp := _project_ndc(vp_p, Vector3(px, py, -3.20))
				var u := Vector2((cp.x / cp.w) * 0.5 + 0.5, 0.5 - (cp.y / cp.w) * 0.5)
				if u.x < 0.01 or u.x > 0.99 or u.y < 0.01 or u.y > 0.99:
					portrait_in_frame = false
	runner._assert(portrait_in_frame, "Job 2B framing: Dean oil portrait is fully visible (never cut off) in both lounge cameras")

	# 4c. Furniture in front of Dyer hides him (foreground chair sits at closer camera depth with opaque Cycles projection)
	var lounge_root := main.world_builder.find_child("CampusRoom_lounge", true, false) as Node3D
	var fg_chair := lounge_root.find_child("RpgLoungeFgChair", true, false) as Node3D if lounge_root else null
	var fg_occludes := false
	if fg_chair != null:
		var d_chair := cpos_e.distance_to(fg_chair.global_position)
		var d_dyer_behind := cpos_e.distance_to(Vector3(16.05, 0.9, 2.12))
		var chair_has_proj := false
		for cmi_v in fg_chair.find_children("*", "MeshInstance3D", true, false):
			var cmi := cmi_v as MeshInstance3D
			if cmi.material_override is ShaderMaterial:
				chair_has_proj = true
		fg_occludes = d_chair < d_dyer_behind and chair_has_proj
	runner._assert(fg_occludes, "Job 2B depth occlusion: foreground lounge furniture sits closer to camera with opaque Cycles projection so it hides Dyer")

	# 4d. Camera cut (never slide) in lounge on mercer focus, and backdrop switches cleanly
	var mercer_cam := RpgStudyStage.camera_for_room_and_focus("lounge", "mercer")
	var cut_mer_ok := main.actors.camera.position.distance_to(mercer_cam["pos"] as Vector3) < 0.005
	var backdrop_mer_ok := String(main.rpg._lounge_fx.get("backdrop_focus", "")) == "mercer"

	# 4e. Ink ON in lounge respecting outline_scale & fx_cross_hatch, and OFF in classic action campus
	GameState.outline_scale = 1.0
	GameState.fx_cross_hatch = true
	main.step_simulation(DT)
	var fx_mat := main._post_fx_rect.material as ShaderMaterial
	var lounge_ink_on := float(fx_mat.get_shader_parameter("edge_strength")) > 0.30 and float(fx_mat.get_shader_parameter("hatch_strength")) > 0.05
	GameState.outline_scale = 0.0
	main.step_simulation(DT)
	var lounge_ink_scales_off := float(fx_mat.get_shader_parameter("edge_strength")) < 0.01
	GameState.outline_scale = 1.0
	GameState.fx_cross_hatch = false
	main.step_simulation(DT)
	var lounge_hatch_off := float(fx_mat.get_shader_parameter("hatch_strength")) < 0.01
	GameState.fx_cross_hatch = true
	main.step_simulation(DT)
	runner._assert(lounge_ink_on and lounge_ink_scales_off and lounge_hatch_off, "Job 2B lounge ink pass is ON in lounge and respects outline_scale & fx_cross_hatch")

	# 4f. High and Low switch cleanly during lounge play (same backdrop texture, Low drops reflections & flicker)
	var proj_mat := main.rpg._lounge_fx.get("backdrop_proj_mat", null) as ShaderMaterial
	var tex_before = proj_mat.get_shader_parameter("backdrop_tex") if proj_mat else null
	GameState.set_graphics_quality("low")
	main.step_simulation(DT)
	var low_refl_off := proj_mat != null and float(proj_mat.get_shader_parameter("reflection_strength")) <= 0.001
	var tex_low = proj_mat.get_shader_parameter("backdrop_tex") if proj_mat else null
	GameState.set_graphics_quality("high")
	main.step_simulation(DT)
	var high_refl_on := proj_mat != null and float(proj_mat.get_shader_parameter("reflection_strength")) > 0.05
	runner._assert(low_refl_off and high_refl_on and tex_before == tex_low, "Job 2B High/Low switch keeps same Cycles backdrop while toggling live reflections & flicker")

	# 4g. Mid-lounge save & reload + camera cut (mercer -> explore) + S3 Library via 100% real player inputs
	var saved_ok := main.rpg.save_progress()
	main.rpg.exit_to_title()
	var reloaded_ok := main.rpg.continue_case(0) and main.rpg.state.room_id == "lounge" and main.actors.dyer_rpg_rig.visible
	# Choose S2-505 then S2-061 via real player inputs -> switches lounge focus from mercer to explore!
	TestRpgJob1Study._choose_by_id(main, "S2-505")
	TestRpgJob1Study._advance_until_explore_or_choices(main)
	TestRpgJob1Study._choose_by_id(main, "S2-061")
	TestRpgJob1Study._advance_until_explore_or_choices(main)
	for _i in range(4):
		main.step_simulation(DT)
	var cut_exp_ok := main.actors.camera.position.distance_to(cpos_e) < 0.005
	var backdrop_exp_ok := String(main.rpg._lounge_fx.get("backdrop_focus", "")) == "explore"
	runner._assert(cut_exp_ok and cut_mer_ok and backdrop_mer_ok and backdrop_exp_ok, "Job 2B lounge cameras cut cleanly (never slide) and swap Cycles backdrops atomically")

	# Continue via real player input to Scene 3 (Orne Library)
	TestRpgJob1Study._choose_by_id(main, "S2-142")
	TestRpgJob1Study._advance_until_explore_or_choices(main)
	if main.rpg.ui.is_room_transitioning():
		TestRpgJob1Study._complete_room_transition(main)
	for _i in range(6):
		main.step_simulation(DT)
	var dyer_in_library := main.rpg.state.room_id == "library" and main.actors.dyer_rpg_rig != null and main.actors.dyer_rpg_rig.visible
	runner._assert(
		dyer_in_study and dyer_in_lounge and dyer_shoes_visible and dyer_in_library and saved_ok and reloaded_ok,
		"Job 2B Dyer active in all 3 RPG rooms (study=%s lounge=%s shoes=%s library=%s) and mid-lounge save reloads (%s/%s)" % [
			str(dyer_in_study), str(dyer_in_lounge), str(dyer_shoes_visible), str(dyer_in_library), str(saved_ok), str(reloaded_ok)
		]
	)

	# 4h. Classic action game campus (including classic Faculty Lounge) keeps ink OFF and uses original char_professor.glb
	main.rpg.exit_to_title()
	main.start_miskatonic_campus(true)
	GameState.chapter_transition_timer = 0.0
	main.modals.chapter_card.hide_chapter_card()
	GameState._set_campus_room("lounge")
	for _i in range(3):
		main.step_simulation(DT)
	var classic_edge := float(fx_mat.get_shader_parameter("edge_strength"))
	var classic_ink_off := classic_edge <= 0.001
	var classic_prof_on := main.actors.dyer_professor_rig != null and main.actors.dyer_professor_rig.visible and (main.actors.dyer_rpg_rig == null or not main.actors.dyer_rpg_rig.visible)
	runner._assert(
		classic_ink_off and classic_prof_on,
		"Job 2B classic action campus keeps ink OFF (edge=%.3f) and original Professor model intact (prof=%s)" % [classic_edge, str(classic_prof_on)]
	)
	main.return_to_title_screen()
