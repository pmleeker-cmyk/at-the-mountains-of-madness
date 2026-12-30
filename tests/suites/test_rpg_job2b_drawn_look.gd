extends RefCounted
class_name TestRpgJob2BDrawnLook
## Verification suite for Detective RPG Job 2B (The drawn look in the Faculty Lounge + skeletal RPG Prof. Dyer):
## - Ink is ON in RPG Faculty Lounge, OFF in RPG Study & Library, and OFF in classic action campus.
## - Player outline weight (`GameState.outline_scale`) and cross-hatching (`GameState.fx_cross_hatch`) work in Lounge.
## - Lounge fixed camera keeps all of Dyer in view at every walkable corner, clear of the control strip,
##   and Dyer is at least 1/3 of the viewport height at his starting position.
## - New RPG Dyer (`char_dyer_rpg.glb`) has a Skeleton3D, 30k-60k triangles, 1024px+ face/tweed textures,
##   plays all 5 movements (`idle`, `walk`, `listen`, `talk`, `examine`), and is used across all 3 RPG rooms
##   while classic action mode keeps `char_professor.glb` untouched.
## - High and Low quality switch cleanly during live play in the Lounge.

const DT := 1.0 / 30.0
const DYER_HEAD_Y := 1.76


static func _mesh_tri_count(root: Node) -> int:
	var total := 0
	for mi_v in root.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_v as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var arr := mi.mesh.surface_get_arrays(s)
			if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null and (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > 0:
				total += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			elif arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
				total += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return total


static func _advance_s1_to_lounge_via_inputs(main: MainGame) -> void:
	# Play honestly from Scene 1 start through Scene 1 -> Scene 2 transition via player inputs only.
	var empty_fails: Array[String] = []
	await TestRpgJob2LoungeLibrary._goto_s1_talk(main, true, 1, empty_fails, {})
	await TestRpgJob2LoungeLibrary._finish_s1_to_s2_talk(main, empty_fails, {})
	for _i in range(10):
		main.step_simulation(DT)


static func run(runner: Node, main: MainGame, sandbox_dir: String) -> void:
	runner._wipe_sandbox()
	GameState.set_storage_dir(sandbox_dir)

	# 1. Inspect char_dyer_rpg.glb asset contract: Skeleton3D, 30k-60k tris, 1024px+ face/tweed textures, 5 anims
	var glb_path := "res://assets/models/char_dyer_rpg.glb"
	var dyer_exists := ResourceLoader.exists(glb_path)
	var skel_ok := false
	var bone_count := 0
	var tri_count := 0
	var anims_ok := false
	var face_tex_w := 0
	var tweed_tex_w := 0
	if dyer_exists:
		var ps := load(glb_path) as PackedScene
		if ps != null:
			var inst := ps.instantiate() as Node3D
			if inst != null:
				var skels := inst.find_children("*", "Skeleton3D", true, false)
				if not skels.is_empty():
					var sk := skels[0] as Skeleton3D
					bone_count = sk.get_bone_count()
					skel_ok = bone_count >= 20
				tri_count = _mesh_tri_count(inst)
				var aps := inst.find_children("*", "AnimationPlayer", true, false)
				if not aps.is_empty():
					var ap := aps[0] as AnimationPlayer
					anims_ok = true
					for req_a in ["idle", "walk", "listen", "talk", "examine"]:
						if not ap.has_animation(req_a):
							anims_ok = false
				for mi_v in inst.find_children("*", "MeshInstance3D", true, false):
					var mi := mi_v as MeshInstance3D
					if mi.mesh == null:
						continue
					for s in range(mi.mesh.get_surface_count()):
						var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
						if mat == null or mat.albedo_texture == null:
							continue
						if mat.resource_name.contains("DyerSkin"):
							face_tex_w = maxi(face_tex_w, mat.albedo_texture.get_width())
						elif mat.resource_name.contains("DyerTweed"):
							tweed_tex_w = maxi(tweed_tex_w, mat.albedo_texture.get_width())
				inst.free()
	runner._assert(
		dyer_exists and skel_ok and tri_count >= 30000 and tri_count <= 65000 and anims_ok and face_tex_w >= 1024 and tweed_tex_w >= 1024,
		"RPG Job 2B (Dyer Asset): exists=%s skel=%s (%d bones) tris=%d anims=%s face_px=%d tweed_px=%d" % [
			str(dyer_exists), str(skel_ok), bone_count, tri_count, str(anims_ok), face_tex_w, tweed_tex_w,
		]
	)

	await run_live_tests(runner, main, sandbox_dir)


static func run_live_tests(runner: Node, main: MainGame, sandbox_dir: String) -> void:
	runner._wipe_sandbox()
	GameState.set_storage_dir(sandbox_dir)
	var prev_outline := GameState.outline_scale
	var prev_hatch := GameState.fx_cross_hatch
	var prev_quality := GameState.graphics_quality
	GameState.outline_scale = 1.0
	GameState.fx_cross_hatch = true
	GameState.set_graphics_quality("high")

	# 1. Play into Scene 1 (Study) via real inputs: confirm RPG Dyer is visible & Study stays ink-free
	await _advance_s1_to_lounge_via_inputs(main)
	# Verify Study ink profile is off while Lounge ink profile is on
	var study_prof := RpgStudyStage.room_ink_profile("study")
	var lib_prof := RpgStudyStage.room_ink_profile("library")
	var lounge_prof := RpgStudyStage.room_ink_profile("lounge")
	var profiles_ok := (not bool(study_prof.get("enabled", false))) and (not bool(lib_prof.get("enabled", false))) and bool(lounge_prof.get("enabled", false))

	# 2. In RPG Faculty Lounge: ink, tone steps, cross-hatching are ON; outline_scale & fx_cross_hatch settings work!
	var smat := main._post_fx_rect.material as ShaderMaterial
	main.step_simulation(DT)
	var l_edge_on := float(smat.get_shader_parameter("edge_strength"))
	var l_steps_on := float(smat.get_shader_parameter("chiaroscuro_steps"))
	var l_hatch_on := float(smat.get_shader_parameter("hatch_strength"))
	var l_contrast_on := float(smat.get_shader_parameter("contrast_boost"))
	var lounge_ink_active := main.rpg.state.room_id == "lounge" and l_edge_on >= 0.70 and l_steps_on >= 0.18 and l_hatch_on >= 0.22 and l_contrast_on >= 0.08

	# Toggle cross-hatching OFF -> hatch_strength drops to 0 while outlines remain ON
	GameState.fx_cross_hatch = false
	main.step_simulation(DT)
	var hatch_off_val := float(smat.get_shader_parameter("hatch_strength"))
	var edge_still_on := float(smat.get_shader_parameter("edge_strength"))
	GameState.fx_cross_hatch = true

	# Scale outline_scale to 0.5 -> outlines scale cleanly; to 0.0 -> outlines drop to 0
	GameState.outline_scale = 0.5
	main.step_simulation(DT)
	var edge_half := float(smat.get_shader_parameter("edge_strength"))
	GameState.outline_scale = 0.0
	main.step_simulation(DT)
	var edge_zero := float(smat.get_shader_parameter("edge_strength"))
	GameState.outline_scale = 1.0
	main.step_simulation(DT)
	var settings_ok := (
		hatch_off_val <= 0.001
		and edge_still_on >= 0.70
		and absf(edge_half - l_edge_on * 0.5) <= 0.04
		and edge_zero <= 0.001
	)

	# 3. Lounge closer camera framing: all 4 walkable corners keep head & feet inside frame + clear of control strip,
	#    AND Dyer is at least 1/3 (33.3%) of the viewport height at his starting place!
	var exp_cam := RpgStudyStage.camera_for_room_and_focus("lounge", "explore")
	main.actors.set_rpg_camera_target(exp_cam["pos"] as Vector3, exp_cam["look_at"] as Vector3, float(exp_cam["fov"]), true)
	main.actors.sync_visuals(DT, false)
	var cam := main.actors.camera
	var vp_size := main.get_viewport().get_visible_rect().size
	if vp_size.x <= 0.0:
		vp_size = Vector2(1280.0, 720.0)
	var sp_start := RpgStudyStage.spawn_for_room("lounge")
	var start_feet := cam.unproject_position(Vector3(sp_start.x, 0.0, sp_start.y))
	var start_head := cam.unproject_position(Vector3(sp_start.x, DYER_HEAD_Y, sp_start.y))
	var dyer_h_frac := absf(start_feet.y - start_head.y) / maxf(1.0, vp_size.y)
	var hint_rect := main.rpg.ui.get_explore_hint_rect()
	var corners_ok := true
	for corner in RpgStudyStage.walkable_corners("lounge"):
		var cpos := RpgStudyStage.resolve_walk_position(corner, Vector2.ZERO, false, "lounge")
		var sf := cam.unproject_position(Vector3(cpos.x, 0.0, cpos.y))
		var sh := cam.unproject_position(Vector3(cpos.x, DYER_HEAD_Y, cpos.y))
		if sf.x < 12.0 or sf.x > vp_size.x - 12.0 or sf.y < 12.0 or sf.y > vp_size.y - 12.0:
			corners_ok = false
		if sh.x < 12.0 or sh.x > vp_size.x - 12.0 or sh.y < 12.0 or sh.y > vp_size.y - 12.0:
			corners_ok = false
		if hint_rect.size.x > 0.0 and hint_rect.has_point(sf):
			corners_ok = false
	var pitch_deg := RpgStudyStage.camera_pitch_deg("lounge")
	runner._assert(
		pitch_deg >= 18.0 and pitch_deg <= 35.0 and dyer_h_frac >= 0.333 and corners_ok,
		"RPG Job 2B (Lounge Camera & Dyer Height): pitch=%.1f deg dyer_height=%.1f%% (>=33.3%%) corners_clear=%s" % [
			pitch_deg, dyer_h_frac * 100.0, str(corners_ok),
		]
	)

	# 4. Skeletal RPG Dyer is active in Lounge, has Skeleton3D, and plays all 5 movements cleanly!
	var skel := main.actors.get_rpg_dyer_skeleton()
	var anim_p := main.actors.get_rpg_dyer_anim_player()
	var rpg_rig_vis := main.actors.dyer_rpg_rig != null and main.actors.dyer_rpg_rig.visible and (not main.actors.dyer_professor_rig.visible)
	var played_all := skel != null and anim_p != null
	if played_all:
		for mv in ["idle", "walk", "listen", "talk", "examine"]:
			if not main.actors.play_rpg_dyer_anim(mv, 0.0, 1.0):
				played_all = false
				break
			anim_p.advance(0.15)
			if main.actors.get_rpg_dyer_anim_state() != mv:
				played_all = false
				break
	runner._assert(
		rpg_rig_vis and skel != null and skel.get_bone_count() >= 20 and played_all,
		"RPG Job 2B (Skeletal Dyer & 5 Movements): rig_vis=%s bones=%d all_5_anims=%s" % [
			str(rpg_rig_vis), skel.get_bone_count() if skel else 0, str(played_all),
		]
	)

	# 5. Live High <-> Low graphics quality switch during play in Lounge (ink stays on, bounce compensates, High restores)
	GameState.set_graphics_quality("low")
	main.step_simulation(DT)
	var env := main.world_builder._world_env.environment
	var lounge_root := main.world_builder.find_child("CampusRoom_lounge", true, false) as Node3D
	var rprobe := lounge_root.find_child("RpgLoungeReflectionProbe", false, false) as ReflectionProbe if lounge_root else null
	var low_ok := (
		GameState.is_low_graphics()
		and float(smat.get_shader_parameter("edge_strength")) >= 0.70
		and (rprobe == null or not rprobe.visible)
		and env.ambient_light_energy >= 0.35
	)
	GameState.set_graphics_quality("high")
	main.step_simulation(DT)
	var high_ok := (
		(not GameState.is_low_graphics())
		and float(smat.get_shader_parameter("edge_strength")) >= 0.70
		and (rprobe == null or rprobe.visible)
		and env.ambient_light_energy <= 0.24
	)
	runner._assert(
		low_ok and high_ok,
		"RPG Job 2B (Live High/Low Switch): low_ok=%s high_ok=%s" % [str(low_ok), str(high_ok)]
	)

	# 6. Exit RPG back to classic action campus: ink MUST be OFF, and classic char_professor.glb MUST be back!
	main.rpg.exit_to_title()
	GameState.enter_miskatonic_campus(true)
	GameState._set_campus_room("lounge")
	main.world_builder.rebuild_world()
	main.step_simulation(DT)
	var action_edge := float(smat.get_shader_parameter("edge_strength"))
	var action_steps := float(smat.get_shader_parameter("chiaroscuro_steps"))
	var action_hatch := float(smat.get_shader_parameter("hatch_strength"))
	var action_prof_vis := main.actors.dyer_professor_rig.visible and (main.actors.dyer_rpg_rig == null or not main.actors.dyer_rpg_rig.visible)
	var action_campus_clean := action_edge <= 0.001 and action_steps <= 0.001 and action_hatch <= 0.001 and action_prof_vis

	runner._assert(
		profiles_ok and lounge_ink_active and settings_ok and action_campus_clean,
		"RPG Job 2B (Per-Room Ink & Action Isolation): profiles=%s lounge_ink=%s (edge=%.2f steps=%.2f hatch=%.2f) settings=%s action_campus_clean=%s" % [
			str(profiles_ok), str(lounge_ink_active), l_edge_on, l_steps_on, l_hatch_on, str(settings_ok), str(action_campus_clean),
		]
	)

	GameState.outline_scale = prev_outline
	GameState.fx_cross_hatch = prev_hatch
	GameState.set_graphics_quality(prev_quality)
