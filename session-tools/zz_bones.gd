extends SceneTree
func _initialize() -> void:
	for path: String in ["res://assets/characters/hero_meshy_italia_civil_0.glb", "res://assets/meshy/characters/story_marcus_0.glb"]:
		var scene: Node3D = (load(path) as PackedScene).instantiate()
		root.add_child(scene)
		var sk: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		var names := []
		for i in sk.get_bone_count():
			var g := sk.get_bone_global_rest(i)
			names.append("%s<%s (%.2f,%.2f,%.2f)" % [sk.get_bone_name(i), sk.get_bone_name(sk.get_bone_parent(i)) if sk.get_bone_parent(i) >= 0 else "-", g.origin.x, g.origin.y, g.origin.z])
		print("BONES %s %d scale=%s\n  %s" % [path.get_file(), sk.get_bone_count(), str(sk.global_transform.basis.get_scale()), "\n  ".join(names)])
		var ap: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0] if scene.find_children("*", "AnimationPlayer", true, false).size() > 0 else null
		print("CLIPS ", ap.get_animation_list() if ap else "none")
		var meshes := scene.find_children("*", "MeshInstance3D", true, false)
		for m: MeshInstance3D in meshes:
			var tris := 0
			for s in m.mesh.get_surface_count():
				tris += m.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX].size() / 3
			print("MESH ", m.name, " tris=", tris)
	quit(0)
