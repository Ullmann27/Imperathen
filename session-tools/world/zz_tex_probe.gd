extends SceneTree
func _init() -> void:
	for dir_path: String in ["res://assets/world_expansion/architecture", "res://assets/world_expansion/vegetation", "res://assets/world"]:
		var with := 0
		var without := 0
		var files := 0
		var sample := ""
		var formats := {}
		var bytes := 0
		var seen := {}
		for file: String in DirAccess.get_files_at(dir_path):
			if not file.ends_with(".glb"):
				continue
			var scene := load(dir_path.path_join(file)) as PackedScene
			if scene == null:
				continue
			files += 1
			var node := scene.instantiate()
			var meshes: Array = node.find_children("*", "MeshInstance3D", true, false)
			if node is MeshInstance3D:
				meshes.append(node)
			for mesh: MeshInstance3D in meshes:
				for surface in mesh.mesh.get_surface_count():
					var material := mesh.get_active_material(surface) as BaseMaterial3D
					if material == null:
						continue
					if material.albedo_texture != null:
						with += 1
						var texture: Texture2D = material.albedo_texture
						if not seen.has(texture.get_rid()):
							seen[texture.get_rid()] = true
							var image := texture.get_image()
							var key := "%s/%s" % [texture.get_class(), image.get_format() if image != null else -1]
							formats[key] = int(formats.get(key, 0)) + 1
							bytes += image.get_data().size() if image != null else 0
					else:
						without += 1
						if sample.is_empty():
							sample = "%s:%s" % [file, material.resource_name]
			node.free()
		print("TEX_PROBE dir=%s glb=%d surfaces_with_texture=%d without=%d sample_without=%s textures=%d bytes=%d formats=%s" % [dir_path, files, with, without, sample, seen.size(), bytes, formats])
	quit()
