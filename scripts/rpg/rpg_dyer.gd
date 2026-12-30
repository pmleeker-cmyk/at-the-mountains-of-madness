class_name RpgDyer
extends Node3D
## Prof. Dyer in the detective RPG: a realistic figure with a skeleton (blender/build_dyer_rpg.py).
## Actors3D owns him and calls sync() each step. He faces +X, like the other figures, with his feet on y = 0.

const MODEL_PATH := "res://assets/models/char_dyer_rpg.glb"
## Metres covered by one walk cycle at normal speed, and how long that cycle lasts (blender/dyer_rpg_motion.py).
const STRIDE := 1.56
const WALK_SECONDS := 1.0
const LOOPS: Array[String] = ["idle", "walk", "listen", "talk"]
const LOOK_BONES := {"neck01": 0.18, "neck03": 0.27, "head": 0.55}
const LOOK_MAX := 1.05

var player: AnimationPlayer
var skeleton: Skeleton3D
var current: String = ""
var look_yaw: float = 0.0
var _bones: Dictionary = {}


static func create() -> RpgDyer:
	if not ResourceLoader.exists(MODEL_PATH):
		return null
	var figure := RpgDyer.new()
	figure.name = "RpgDyer"
	var model := (load(MODEL_PATH) as PackedScene).instantiate()
	figure.add_child(model)
	figure._setup(model)
	return figure


func _setup(model: Node) -> void:
	player = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip in LOOPS:
		if player.has_animation(clip):
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	for bone: String in LOOK_BONES:
		_bones[bone] = skeleton.find_bone(bone)
	play("idle", 0.0)


func has_all_movements() -> bool:
	for clip in LOOPS + (["reach"] as Array[String]):
		if not player.has_animation(clip):
			return false
	return true


func play(clip: String, blend: float = 0.30) -> void:
	if clip == current and (clip != "reach" or player.is_playing()):
		return
	current = clip
	player.play(clip, blend)


## Gives his materials the game's settings, and keeps the drawn ink lines around him and off his face.
func apply_finish(light_layer: int, stencil_ref: int) -> void:
	for node in find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		mi.layers = light_layer
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for s in range(mi.mesh.get_surface_count()):
			var mat := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if mat == null:
				continue
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			if mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if mi.mesh.get_surface_count() > 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				continue
			mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
			mat.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
			mat.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
			mat.stencil_reference = stencil_ref


## One step. `speed` is in metres a second; `speaker` is "self", "other" or ""; `target_yaw` is where to look, from the body.
func sync(delta: float, moving: bool, speed: float, speaker: String, interacting: bool, target_yaw: float) -> void:
	var clip := "idle"
	if interacting or (current == "reach" and player.is_playing() and not moving and speaker == ""):
		clip = "reach"
	elif moving and speed > 0.15:
		clip = "walk"
	elif speaker == "self":
		clip = "talk"
	elif speaker == "other":
		clip = "listen"
	play(clip, 0.18 if clip == "walk" or current == "walk" else 0.35)
	player.speed_scale = clampf(speed * WALK_SECONDS / STRIDE, 0.35, 2.2) if clip == "walk" else (1.35 if clip == "reach" else 1.0)
	player.advance(delta)
	look_yaw = lerpf(look_yaw, clampf(target_yaw, -LOOK_MAX, LOOK_MAX), clampf(delta * 5.0, 0.0, 1.0))
	if absf(look_yaw) > 0.002:
		for bone: String in LOOK_BONES:
			_turn_bone(int(_bones[bone]), look_yaw * float(LOOK_BONES[bone]))


func _turn_bone(bone: int, yaw: float) -> void:
	if bone < 0:
		return
	var parent := skeleton.get_bone_parent(bone)
	var up := (skeleton.global_basis if is_inside_tree() else Basis()).orthonormalized().inverse() * Vector3.UP
	var frame := skeleton.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
	var turn := Quaternion((frame.inverse() * up).normalized(), yaw)
	skeleton.set_bone_pose_rotation(bone, turn * skeleton.get_bone_pose_rotation(bone))
