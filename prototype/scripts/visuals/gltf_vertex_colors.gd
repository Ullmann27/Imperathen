@tool
class_name GltfVertexColors
extends RefCounted
## Opt-in glTF COLOR_0 normalization for the confirmed Godot 4.7.2 importer
## regression (godotengine/godot#120625, fixed upstream by #122315).
## Preserve shared originals and texture resources. Validate before mutation.

static func apply_to_scene(scene: Node) -> Dictionary:
	var errors: Array[String] = []
	var plans: Array[Dictionary] = []
	var copies: Dictionary = {}
	var colored_surfaces: int = 0
	var repaired_surfaces: int = 0
	if not is_instance_valid(scene):
		return {"passed": false, "errors": ["Scene is invalid"], "repaired_surfaces": 0}
	var meshes: Array[MeshInstance3D] = []
	if scene is MeshInstance3D:
		meshes.append(scene as MeshInstance3D)
	for child: Node in scene.find_children("*", "MeshInstance3D", true, false):
		meshes.append(child as MeshInstance3D)
	for instance: MeshInstance3D in meshes:
		if instance.mesh == null:
			continue
		var desired: Array[Material] = []
		var modified: Array[int] = []
		for surface: int in range(instance.mesh.get_surface_count()):
			var material: Material = instance.get_active_material(surface)
			desired.append(material)
			var arrays: Array = instance.mesh.surface_get_arrays(surface)
			var raw: Variant = arrays[Mesh.ARRAY_COLOR]
			if raw == null or (raw is PackedColorArray and (raw as PackedColorArray).is_empty()):
				continue
			colored_surfaces += 1
			var label: String = String(instance.name) + ":" + str(surface)
			if not raw is PackedColorArray or not arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
				errors.append("Invalid color/position array: " + label)
				continue
			var colors: PackedColorArray = raw as PackedColorArray
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if colors.size() != vertices.size():
				errors.append("Color count differs from vertex count: " + label)
				continue
			var valid: bool = true
			for color: Color in colors:
				for value: float in [color.r, color.g, color.b, color.a]:
					valid = valid and is_finite(value) and value >= 0.0 and value <= 1.0
			if not valid:
				errors.append("Invalid normalized glTF color data: " + label)
				continue
			if not material is BaseMaterial3D:
				errors.append("Colored glTF surface requires BaseMaterial3D: " + label)
				continue
			var source: BaseMaterial3D = material as BaseMaterial3D
			if source.vertex_color_use_as_albedo and not source.vertex_color_is_srgb:
				continue
			var key: int = source.get_instance_id()
			if not copies.has(key):
				var copy: BaseMaterial3D = source.duplicate(false) as BaseMaterial3D
				if copy == null:
					errors.append("Cannot preserve and duplicate material: " + label)
					continue
				copy.vertex_color_use_as_albedo = true
				copy.vertex_color_is_srgb = false
				copies[key] = copy
			desired[surface] = copies[key] as BaseMaterial3D
			modified.append(surface)
		if not modified.is_empty():
			plans.append({"instance": instance, "materials": desired, "modified": modified})
	if not errors.is_empty():
		return {"passed": false, "errors": errors, "colored_surfaces": colored_surfaces, "repaired_surfaces": 0, "mutated": false}
	for plan: Dictionary in plans:
		var instance: MeshInstance3D = plan["instance"] as MeshInstance3D
		var materials: Array[Material] = plan["materials"]
		var modified: Array[int] = plan["modified"]
		if instance.material_override != null:
			# Preserve the formerly global material on every unaffected surface.
			instance.material_override = null
			for surface: int in range(materials.size()):
				instance.set_surface_override_material(surface, materials[surface])
		else:
			for surface: int in modified:
				instance.set_surface_override_material(surface, materials[surface])
		repaired_surfaces += modified.size()
	return {"passed": true, "errors": errors, "colored_surfaces": colored_surfaces, "repaired_surfaces": repaired_surfaces, "copied_materials": copies.size(), "mutated": not plans.is_empty(), "color_space": "linear_glTF_COLOR_0"}
