extends Node3D
## Renders turnaround screenshots of one or more .glb models on a neutral stage.
##   godot --path . res://tests/tools/model_viewer.tscn -- <out_dir> <model.glb> [more.glb ...]
## Options after the models: size=<metres shown vertically, default 2.2>

func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := String(args[0])
	DirAccess.make_dir_recursive_absolute(out_dir)
	var view_h := 2.2
	var models: Array[String] = []
	for a in args.slice(1):
		if String(a).begins_with("size="):
			view_h = float(String(a).substr(5))
		else:
			models.append(String(a))

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.20, 0.19, 0.18)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.9, 0.85, 0.8)
	e.ambient_light_energy = 0.40
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38.0, -35.0, 0.0)
	key.light_energy = 1.1
	key.light_color = Color(1.0, 0.92, 0.80)
	key.shadow_enabled = true
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-15.0, 140.0, 0.0)
	fill.light_energy = 0.5
	fill.light_color = Color(0.7, 0.8, 1.0)
	add_child(fill)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30.0, 30.0)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.26, 0.25, 0.24)
	pm.material = fm
	floor_mi.mesh = pm
	add_child(floor_mi)

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = view_h
	cam.current = true
	add_child(cam)

	for m in models:
		var path := m if m.begins_with("res://") else "res://assets/models/" + m
		var sc := load(path) as PackedScene
		if sc == null:
			printerr("Cannot load %s" % path)
			continue
		var holder := Node3D.new()
		add_child(holder)
		var views := [["side", 0.0], ["quarter", -35.0], ["front", -90.0], ["back", 145.0]]
		var spacing := view_h * 0.40
		for i in range(views.size()):
			var inst: Node3D = sc.instantiate()
			inst.rotation_degrees.y = float(views[i][1])
			var pick := inst.find_child("Rig_IcePick", true, false)
			if pick:
				(pick as Node3D).visible = false
			inst.position.x = (float(i) - 1.5) * spacing
			holder.add_child(inst)
		cam.position = Vector3(0.0, view_h * 0.46 + 12.0 * tan(deg_to_rad(4.0)), 12.0)
		cam.rotation_degrees = Vector3(-4.0, 0.0, 0.0)
		for _i in range(12):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var out := out_dir.path_join(m.get_file().get_basename() + ".png")
		get_viewport().get_texture().get_image().save_png(out)
		print("[SHOT] %s" % out)
		holder.queue_free()
		await get_tree().process_frame
	get_tree().quit(0)
