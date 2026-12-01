extends SceneTree
## Original Runway GLB import verification, isolated from the active game world.
## Run only after authentic binaries and all derived LODs are staged/imported.
## A successful headless run is NOT visual, collision or Android acceptance.

const IDS := [
	"valdora_farmhouse_a", "valdora_forge", "valdora_taberna",
	"valdora_granary", "valdora_domus", "valdora_well",
	"valdora_market_stall", "legion_tent", "supply_cart"
]
const LOD_SUFFIXES := ["", "_lod1", "_lod2"]
var checks: int = 0
var failures: Array[String] = []


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("RUNWAY3D_GODOT_IMPORT_BLOCKED: isolated test environment required")
		quit(2)
		return
	_run.call_deferred()


func _require(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		printerr("RUNWAY3D_GODOT_IMPORT_FAIL: " + message)


func _triangles_and_materials(instance: Node3D) -> Dictionary:
	var geometry := 0
	var used_materials := 0
	var textured_materials := 0
	var meshes := 0
	for child: Node in instance.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := child as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		meshes += 1
		var mesh: Mesh = mesh_instance.mesh
		for surface_index: int in mesh.get_surface_count():
			if mesh.surface_get_primitive_type(surface_index) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var indices: int = mesh.surface_get_array_index_len(surface_index)
			var vertices: int = mesh.surface_get_array_len(surface_index)
			var triangle_vertices: int = indices if indices > 0 else vertices
			geometry += int(triangle_vertices / 3)
			var material := mesh_instance.get_surface_override_material(surface_index)
			if material == null:
				material = mesh.surface_get_material(surface_index)
			if material is BaseMaterial3D:
				used_materials += 1
				if material.albedo_texture != null or material.normal_texture != null or material.roughness_texture != null:
					textured_materials += 1
	return {"triangles": geometry, "materials": used_materials, "textured_materials": textured_materials, "meshes": meshes}


func _run() -> void:
	var result := {}
	for slug: String in IDS:
		var levels: Array[Dictionary] = []
		for suffix: String in LOD_SUFFIXES:
			var resource_path: String = "res://assets/runway3d/" + slug + suffix + ".glb"
			if not ResourceLoader.exists(resource_path, "PackedScene"):
				_require(false, "Missing imported original resource: " + resource_path)
				break
			var packed := load(resource_path) as PackedScene
			if packed == null:
				_require(false, "Not a loadable PackedScene: " + resource_path)
				break
			var instance := packed.instantiate() as Node3D
			if instance == null:
				_require(false, "Invalid 3D root: " + resource_path)
				break
			root.add_child(instance)
			var measured := _triangles_and_materials(instance)
			_require(int(measured.meshes) > 0 and int(measured.triangles) > 0,
				"Real imported triangle geometry required: " + resource_path)
			_require(int(measured.materials) > 0 and int(measured.textured_materials) > 0,
				"Real imported texture-bearing PBR material assignments required: " + resource_path)
			levels.append(measured)
			instance.free()
		if levels.size() == LOD_SUFFIXES.size():
			_require(int(levels[1].triangles) < float(levels[0].triangles) * 0.65,
				"LOD1 must reduce triangles: " + slug)
			_require(int(levels[2].triangles) < float(levels[1].triangles) * 0.70,
				"LOD2 must reduce triangles: " + slug)
			result[slug] = levels
	print("RUNWAY3D_GODOT_IMPORT_RESULT " + JSON.stringify({
		"checks": checks,
		"failure_count": failures.size(),
		"assets_loaded": result.size(),
		"geometry": result,
		"visual_review_completed": false,
		"colliders_reviewed": false,
		"android_device_reviewed": false
	}))
	if failures.is_empty() and result.size() == IDS.size():
		print("RUNWAY3D_GODOT_IMPORT_PASS")
		quit(0)
	else:
		printerr("RUNWAY3D_GODOT_IMPORT_BLOCKED: incomplete original resources")
		quit(1)
