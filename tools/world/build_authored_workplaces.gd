extends SceneTree
## Offline only: retain every transformed triangle from each pinned original.
## Runtime instantiates these PackedScenes; it never rebuilds mesh collision.

const Catalog = preload("res://scripts/world/village/authored_workplace_catalog.gd")
const FABRICA_MANIFEST: String = Catalog.DIRECTORY + "fabrica_r4_manifest.json"
var _errors: Array[String] = []
var _sites: Array[Dictionary] = []
var _fabrica_resources: Array[Dictionary] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var directory_error: Error = DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Catalog.DIRECTORY))
	if directory_error != OK:
		_errors.append("Cannot create workplace output directory: " + error_string(directory_error))
	# Invalidate a previous successful bake before changing any output. A failed
	# run must never leave an old pass manifest certifying partly replaced files.
	_write_manifest(false)
	if _errors.is_empty():
		for item: Dictionary in Catalog.SITES:
			_bake(item)
		_validate_fabrica_resources()
	var passed: bool = _errors.is_empty() and _sites.size() == Catalog.SITES.size() and _fabrica_resources.size() == 9
	_write_manifest(passed)
	passed = passed and _errors.is_empty()
	for error: String in _errors:
		printerr("AUTHORED_WORKPLACES_BUILD_ERROR ", error)
	print("AUTHORED_WORKPLACES_BUILD ", "PASS" if passed else "FAIL", " sites=", _sites.size(), " errors=", _errors.size())
	quit(0 if passed else 1)


func _save(resource: Resource, path: String) -> bool:
	var result: Error = ResourceSaver.save(resource, path, ResourceSaver.FLAG_CHANGE_PATH)
	if result != OK:
		_errors.append("Cannot save " + path + ": " + error_string(result))
		return false
	resource.take_over_path(path)
	return true


func _bake(item: Dictionary) -> void:
	var id: String = item["id"]
	var source: String = Catalog.source_path(id)
	if not FileAccess.file_exists(source) or FileAccess.get_sha256(source) != String(item["source_sha256"]):
		_errors.append("Pinned original source missing or changed: " + source)
		return
	var packed: PackedScene = load(source) as PackedScene
	if packed == null:
		_errors.append("Source has no native Godot import: " + source)
		return
	var scene_root: Node3D = Node3D.new()
	scene_root.name = id
	root.add_child(scene_root)
	var visual: Node3D = packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	if visual == null:
		_errors.append("Source root is not Node3D: " + source)
		scene_root.free()
		return
	visual.name = "OriginalVisuals"
	scene_root.add_child(visual)
	visual.owner = scene_root
	scene_root.set_editable_instance(visual,true)
	if not visual.find_children("*", "CollisionObject3D", true, false).is_empty():
		_errors.append("Original unexpectedly contains collision authority: " + source)
		scene_root.free()
		return
	var layout: Array[Dictionary] = []
	var offsets: Dictionary = Catalog.layout_translations(id)
	for node_name: String in offsets:
		var matches: Array[Node] = visual.find_children(node_name,"MeshInstance3D",true,false)
		if matches.size()!=1:
			_errors.append("Original furniture assembly is missing or ambiguous: "+id+"/"+node_name)
			scene_root.free()
			return
		var part: MeshInstance3D = matches[0] as MeshInstance3D
		var original_position: Vector3 = part.position
		var delta: Vector3 = offsets[node_name]
		part.position += delta
		# Save an override of this instance node, preserving the original GLB
		# and its mesh/material resources. The same transform is baked below.
		layout.append({"node":node_name,"source_position":[original_position.x,original_position.y,original_position.z],
			"translation":[delta.x,delta.y,delta.z],"baked_position":[part.position.x,part.position.y,part.position.z]})
	var meshes: Array[MeshInstance3D] = []
	if visual is MeshInstance3D:
		meshes.append(visual as MeshInstance3D)
	for child: Node in visual.find_children("*", "MeshInstance3D", true, false):
		meshes.append(child as MeshInstance3D)
	var faces: PackedVector3Array = PackedVector3Array()
	var mesh_count: int = 0
	for mesh: MeshInstance3D in meshes:
		if mesh.mesh == null:
			continue
		var local_faces: PackedVector3Array = mesh.mesh.get_faces()
		if local_faces.is_empty() or local_faces.size() % 3 != 0:
			_errors.append("Invalid source triangle array: " + id + "/" + String(mesh.name))
			scene_root.free()
			return
		var transform: Transform3D = scene_root.global_transform.affine_inverse() * mesh.global_transform
		for vertex: Vector3 in local_faces:
			var transformed: Vector3 = transform * vertex
			if not transformed.is_finite():
				_errors.append("Nonfinite source vertex: " + id + "/" + String(mesh.name))
				scene_root.free()
				return
			faces.append(transformed)
		mesh_count += 1
	if faces.size()!=int(item["triangles"])*3 or mesh_count!=int(item["meshes"]):
		_errors.append("Original geometry count changed: "+id+" meshes="+str(mesh_count)+" triangles="+str(faces.size()/3))
		scene_root.free()
		return
	var collision: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	collision.set_faces(faces)
	if not _save(collision, Catalog.collision_path(id)):
		scene_root.free()
		return
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "BuildingCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	scene_root.add_child(body)
	body.owner = scene_root
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	shape.shape = collision
	body.add_child(shape)
	shape.owner = scene_root
	scene_root.set_meta("source_sha256",String(item["source_sha256"]))
	scene_root.set_meta("source_triangles",int(item["triangles"]))
	scene_root.set_meta("layout_transform_count",layout.size())
	var output: PackedScene = PackedScene.new()
	var packed_error: Error = output.pack(scene_root)
	if packed_error != OK:
		_errors.append("Cannot pack authored workplace " + id + ": " + error_string(packed_error))
	elif _validate_packed_layout(output,layout,id) and _save(output, Catalog.scene_path(id)):
		_sites.append({
			"id": id, "source_sha256": FileAccess.get_sha256(source),
			"source": source, "meshes": mesh_count, "triangles": faces.size() / 3,
			"layout_transforms":layout, "layout_reference":"tools/art/valdora_taberna01/traversal_layout.json (complete table groups only)" if not layout.is_empty() else "unaltered source placement",
			"collision_mode": "all_transformed_source_triangles", "static_bodies": 1,
			"collision_triangles": collision.get_faces().size() / 3,
			"scene_sha256": FileAccess.get_sha256(Catalog.scene_path(id)),
			"collision_sha256": FileAccess.get_sha256(Catalog.collision_path(id)),
		})
	scene_root.free()


func _write_manifest(passed: bool) -> void:
	var file: FileAccess = FileAccess.open(Catalog.MANIFEST, FileAccess.WRITE)
	if file == null:
		_errors.append("Cannot write build manifest: " + error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify({
		"schema_version": 1, "scope": "offline_exact_authored_geometry_bake",
		"passed": passed, "errors": _errors, "sites": _sites,
		"fabrica_r4": {"manifest_sha256": FileAccess.get_sha256(FABRICA_MANIFEST), "files": _fabrica_resources},
		"engine_version": Engine.get_version_info()["string"],
	}, "\t", true, true) + "\n")
	file.close()


func _validate_fabrica_resources() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FABRICA_MANIFEST))
	if not parsed is Dictionary or int(parsed.get("revision", 0)) != 4:
		_errors.append("Missing Fabrica R4 source manifest")
		return
	var manifest: Dictionary = parsed
	var files: Array = manifest.get("files", [])
	if files.size() != 10:
		_errors.append("Fabrica R4 manifest must contain ten original resources")
		return
	var seen: Dictionary = {}
	for value: Variant in files:
		if not value is Dictionary:
			_errors.append("Invalid Fabrica R4 resource record")
			return
		var item: Dictionary = value
		var id: String = String(item.get("id", ""))
		if seen.has(id):
			_errors.append("Duplicate Fabrica R4 resource: " + id)
			return
		seen[id] = true
		if id == "valdora_fabrica_01":
			continue
		var source: String = "res://" + String(item.get("path", "")).trim_prefix("prototype/")
		if not source.begins_with(Catalog.DIRECTORY + "fabrica_r4/") or not FileAccess.file_exists(source) or FileAccess.get_sha256(source) != String(item.get("sha256", "")):
			_errors.append("Missing or changed reusable Fabrica R4 original: " + id)
			continue
		var packed: PackedScene = load(source) as PackedScene
		if packed == null:
			_errors.append("Reusable Fabrica R4 resource has no native import: " + id)
			continue
		var instance: Node3D = packed.instantiate() as Node3D
		if instance == null:
			_errors.append("Reusable Fabrica R4 root is not Node3D: " + id)
			continue
		var before: int = _errors.size()
		var triangles: int = 0
		var surfaces: int = 0
		var meshes: Array[Node] = instance.find_children("*", "MeshInstance3D", true, false)
		if instance is MeshInstance3D:
			meshes.push_front(instance)
		for node: Node in meshes:
			var mesh: MeshInstance3D = node as MeshInstance3D
			if mesh.mesh == null:
				_errors.append("Empty reusable Fabrica R4 mesh: " + id)
				continue
			triangles += mesh.mesh.get_faces().size() / 3
			surfaces += mesh.mesh.get_surface_count()
		if meshes.size() != int(item.get("meshes", 0)) or surfaces != int(item.get("surfaces", 0)) or triangles != int(item.get("triangles", 0)):
			_errors.append("Reusable Fabrica R4 geometry differs: " + id)
		for marker: String in item.get("required_markers", []):
			var matches: Array[Node] = instance.find_children(marker, "Node3D", true, false)
			if matches.size() != 1:
				_errors.append("Reusable Fabrica R4 grip is missing or ambiguous: " + id + "/" + marker)
		var clips: Array[String] = []
		for node: Node in instance.find_children("*", "AnimationPlayer", true, false):
			var player: AnimationPlayer = node as AnimationPlayer
			for clip: String in player.get_animation_list():
				if player.get_animation(clip).length > 0.0:
					clips.append(clip)
		for clip: String in item.get("animations", []):
			if clips.count(clip) != 1:
				_errors.append("Reusable Fabrica R4 animation is missing or ambiguous: " + id + "/" + clip)
		if _errors.size() == before:
			_fabrica_resources.append({"id": id, "source": source, "source_sha256": FileAccess.get_sha256(source),
				"meshes": meshes.size(), "surfaces": surfaces, "triangles": triangles,
				"required_markers": item.get("required_markers", []), "animations": item.get("animations", []), "passed": true})
		instance.free()


func _validate_packed_layout(scene: PackedScene, layout: Array[Dictionary], id: String) -> bool:
	var instance: Node3D = scene.instantiate() as Node3D
	if instance==null:
		_errors.append("Cannot reinstantiate the baked scene: "+id)
		return false
	var visual: Node = instance.get_node("OriginalVisuals")
	var valid: bool = true
	for entry: Dictionary in layout:
		var part: Node3D = visual.find_child(String(entry["node"]),true,false) as Node3D
		var coordinates: Array = entry["baked_position"]
		var expected: Vector3 = Vector3(float(coordinates[0]),float(coordinates[1]),float(coordinates[2]))
		if part==null or part.position.distance_to(expected)>0.00001:
			_errors.append("PackedScene lost its furniture transform override: "+id+"/"+String(entry["node"]))
			valid = false
	instance.free()
	return valid
