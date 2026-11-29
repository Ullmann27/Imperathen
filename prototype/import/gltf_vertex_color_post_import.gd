@tool
extends EditorScenePostImport
## Select this script in the glTF Import Script / Path option. It changes only
## actual colored surfaces through the same production policy used at runtime.
const VertexColorPolicy: Script = preload("res://scripts/visuals/gltf_vertex_colors.gd")

func _post_import(scene: Node) -> Object:
	if get_source_file().get_extension().to_lower() not in ["glb", "gltf"]:
		return scene
	var result: Dictionary = VertexColorPolicy.apply_to_scene(scene)
	if not bool(result.get("passed", false)):
		push_error("glTF vertex color import rejected: " + str(result.get("errors", [])))
		return null
	scene.set_meta("imperathen_vertex_color_import", result)
	return scene
