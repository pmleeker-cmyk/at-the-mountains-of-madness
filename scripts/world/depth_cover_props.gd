class_name DepthCoverProps
extends RefCounted
## Lightweight 2.5D foreground cover silhouettes (wharf pilings, timber crates,
## dry-stone walls, and basalt plinths at z = +1.42) so stepping into the
## foreground depth lane (K / Shift+S / Left-Stick Down) tucks Dyer behind
## tangible physical cover across Chapters I-VIII.


const COVER_START_X := 10.5
const COVER_STEP_X := 12.5
const COVER_END_MARGIN := 8.0
const COVER_REACH_X := 1.45


static func is_near_cover(chapter: int, world_len: float, px: float, pz: float) -> bool:
	if chapter == 0 or pz < 0.72:
		return false
	var x := COVER_START_X
	while x < world_len - COVER_END_MARGIN:
		if absf(px - x) <= COVER_REACH_X:
			return true
		x += COVER_STEP_X
	return false


static func build(parent: Node3D, chapter: int, world_len: float) -> int:
	if chapter == 0 or parent == null:
		return 0
	var root := Node3D.new()
	root.name = "DepthCoverProps"
	parent.add_child(root)

	var mat := StandardMaterial3D.new()
	match chapter:
		5:
			mat.albedo_color = Color(0.11, 0.14, 0.13) # rain-slicked wharf timber
			mat.roughness = 0.34
			mat.metallic_specular = 0.58
		6:
			mat.albedo_color = Color(0.14, 0.13, 0.11) # New England fieldstone
			mat.roughness = 0.82
			mat.metallic_specular = 0.28
		4:
			mat.albedo_color = Color(0.17, 0.11, 0.08) # polished walnut reading tables/crates
			mat.roughness = 0.38
			mat.metallic_specular = 0.52
		7:
			mat.albedo_color = Color(0.10, 0.15, 0.22) # frost-glazed Hyperborean basalt
			mat.roughness = 0.36
			mat.metallic_specular = 0.62
		8:
			mat.albedo_color = Color(0.13, 0.10, 0.11) # charred Carpathian slate
			mat.roughness = 0.54
			mat.metallic_specular = 0.42
		_:
			mat.albedo_color = Color(0.09, 0.12, 0.16) # frost-rimmed Antarctic basalt
			mat.roughness = 0.42
			mat.metallic_specular = 0.54

	var sil_mat := StandardMaterial3D.new()
	sil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sil_mat.albedo_color = Color(0.022, 0.026, 0.034)

	var cover_path := "res://assets/models/kit_fg_cover_basalt.glb"
	if chapter == 4:
		cover_path = "res://assets/models/kit_fg_cover_library.glb"
	elif chapter == 5:
		cover_path = "res://assets/models/kit_fg_cover_wharf.glb"
	elif chapter == 6 or chapter == 8:
		cover_path = "res://assets/models/kit_fg_cover_fieldstone.glb"
	var cover_scene: PackedScene = load(cover_path) if ResourceLoader.exists(cover_path) else null
	var arch_scene: PackedScene = load("res://assets/models/kit_fg_silhouette_arch.glb") if ResourceLoader.exists("res://assets/models/kit_fg_silhouette_arch.glb") else null

	var count := 0
	var x := 10.5
	while x < world_len - 8.0:
		if cover_scene != null:
			var cov := cover_scene.instantiate() as Node3D
			cov.name = "FgCover_%d" % count
			cov.position = Vector3(x, 0.0, 1.48)
			cov.rotation.y = PI if (count % 2 == 1) else 0.0
			root.add_child(cov)
		else:
			var m := MeshInstance3D.new()
			var b := BoxMesh.new()
			if chapter == 5:
				b.size = Vector3(1.15, 0.92, 0.42)
			elif chapter == 6:
				b.size = Vector3(1.65, 0.78, 0.38)
			else:
				b.size = Vector3(1.30, 0.86, 0.40)
			b.material = mat
			m.mesh = b
			m.name = "FgCover_%d" % count
			m.position = Vector3(x, b.size.y * 0.5, 1.42)
			root.add_child(m)

			# Sculpted top cap / piling bollard for a richer foreground silhouette
			var cap := MeshInstance3D.new()
			var cb := BoxMesh.new()
			cb.size = Vector3(b.size.x * 0.36, 0.24, b.size.z * 0.86) if chapter == 5 else Vector3(b.size.x * 1.06, 0.12, b.size.z * 1.08)
			cb.material = mat
			cap.mesh = cb
			cap.name = "FgCoverCap_%d" % count
			cap.position = Vector3(x + (-0.28 if chapter == 5 else 0.0), b.size.y + cb.size.y * 0.5, 1.42)
			root.add_child(cap)

		# Overhead 2.5D foreground framing silhouette (z = +2.65, high above walking lane)
		if count % 2 == 0:
			if arch_scene != null:
				var ov_n := arch_scene.instantiate() as Node3D
				ov_n.name = "FgSilhouette_%d" % count
				ov_n.position = Vector3(x + 2.2, 4.78, 2.65)
				ov_n.rotation_degrees.z = -9.0 if (count % 4 == 0) else 8.0
				ov_n.rotation.y = PI if (count % 4 == 2) else 0.0
				root.add_child(ov_n)
			else:
				var ov := MeshInstance3D.new()
				var ob := BoxMesh.new()
				if chapter == 5:
					ob.size = Vector3(2.8, 0.26, 0.24) # slanted wharf timber davit
				elif chapter == 6 or chapter == 8:
					ob.size = Vector3(3.4, 0.32, 0.28) # sweeping elm / pine bough overhang
				else:
					ob.size = Vector3(2.4, 0.44, 0.30) # jagged ice-arch rib / beam overhang
				ob.material = sil_mat
				ov.mesh = ob
				ov.name = "FgSilhouette_%d" % count
				ov.position = Vector3(x + 2.2, 4.75, 2.65)
				ov.rotation_degrees.z = -11.0 if (count % 4 == 0) else 9.0
				ov.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(ov)

		count += 1
		x += 12.5
	return count
