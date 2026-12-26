class_name DepthCoverProps
extends RefCounted
## Lightweight 2.5D foreground cover silhouettes (wharf pilings, timber crates,
## dry-stone walls, and basalt plinths at z = +1.42) so stepping into the
## foreground depth lane (K / Shift+S / Left-Stick Down) tucks Dyer behind
## tangible physical cover across Chapters I-VIII.


static func build(parent: Node3D, chapter: int, world_len: float) -> int:
	if chapter == 0 or parent == null:
		return 0
	var root := Node3D.new()
	root.name = "DepthCoverProps"
	parent.add_child(root)

	var mat := StandardMaterial3D.new()
	match chapter:
		5:
			mat.albedo_color = Color(0.11, 0.13, 0.12) # weathered wharf timber
			mat.roughness = 0.88
		6:
			mat.albedo_color = Color(0.14, 0.13, 0.11) # New England fieldstone
			mat.roughness = 0.92
		4:
			mat.albedo_color = Color(0.16, 0.11, 0.08) # walnut reading tables/crates
			mat.roughness = 0.80
		_:
			mat.albedo_color = Color(0.09, 0.11, 0.14) # dark basalt / glacial plinth
			mat.roughness = 0.90

	var count := 0
	var x := 10.5
	while x < world_len - 8.0:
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
		count += 1
		x += 12.5
	return count
