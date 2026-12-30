extends Node
## Exports the RPG Faculty Lounge static 3D geometry from Godot via GLTFDocument
## so Blender Cycles renders the exact matching geometry (without people, flames,
## lights, particles, halos, light shafts, or contact shadows).
##
## Usage:
##   godot --headless --path . res://tests/tools/export_lounge_gltf.tscn -- /tmp/lounge_room_export.glb

func _ready() -> void:
	call_deferred("_run")


func _should_strip(node: Node) -> bool:
	if node is Light3D or node is CPUParticles3D or node is GPUParticles3D or node is Camera3D:
		return true
	var nm := String(node.name)
	if nm.begins_with("Flame") or nm.begins_with("Halo") or nm.begins_with("RpgCoffeeSteam"):
		return true
	if nm.begins_with("RpgNpc_") or nm.begins_with("Faculty_") or nm == "RpgMercerShadow" or nm.begins_with("ContactShadow"):
		return true
	if nm == "RpgMercerSatchel":
		return true
	if node is Node3D:
		if not (node as Node3D).visible:
			return true
		var part := String(node.get_meta("campus_part", ""))
		if part in ["TwilightShaft", "TwilightPool", "WindowMist", "WindowRain", "LampBounce", "RugRunner", "RugCarpet"]:
			return true
	return false


func _strip_recursive(node: Node) -> void:
	var children := node.get_children()
	for ch in children:
		if _should_strip(ch):
			node.remove_child(ch)
			ch.free()
		else:
			_strip_recursive(ch)


func _run() -> void:
	var out_path := "/tmp/lounge_room_export.glb"
	var uargs := OS.get_cmdline_user_args()
	if uargs.size() > 0:
		out_path = uargs[0]

	var room_root := Node3D.new()
	room_root.name = "CampusRoom_lounge"
	var amb := CampusAmbience.new()
	amb.name = "Ambience"
	room_root.add_child(amb)
	add_child(room_root)

	CampusRooms._build_lounge(room_root, amb)
	CampusRooms.enhance_lounge_for_rpg(room_root)

	room_root.remove_child(amb)
	amb.free()
	_strip_recursive(room_root)

	var mesh_count := 0
	for mi_v in room_root.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_v as MeshInstance3D
		if mi.mesh == null:
			continue
		mesh_count += 1
		var part := String(mi.get_meta("campus_part", ""))
		if part != "" and not mi.name.begins_with(part):
			mi.name = part + "_" + mi.name

	var gltf := GLTFDocument.new()
	var state := GLTFState.new()
	var err := gltf.append_from_scene(room_root, state)
	if err != OK:
		printerr("[export_lounge] append_from_scene failed: ", err)
		get_tree().quit(1)
		return
	err = gltf.write_to_filesystem(state, out_path)
	if err != OK:
		printerr("[export_lounge] write_to_filesystem failed: ", err)
		get_tree().quit(1)
		return
	print("[export_lounge] Exported %d meshes to %s" % [mesh_count, out_path])
	room_root.free()
	get_tree().quit(0)
