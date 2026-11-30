extends SceneTree
## Resource-only diagnostic of an unchanged private source. This does not grant
## cleanup, rendering, deformation, material or Android acceptance.
var _asset: String = ""
var _expected_path: String = ""
var _report_path: String = ""
var _expected: Dictionary = {}
var _checks: int = 0
var _failures: Array[String] = []
var _report: Dictionary = {}


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for index: int in range(args.size() - 1):
		if args[index] == "--asset":
			_asset = args[index + 1]
		elif args[index] == "--expected":
			_expected_path = args[index + 1]
		elif args[index] == "--report":
			_report_path = args[index + 1]
	if _asset.is_empty() or _expected_path.is_empty() or _report_path.is_empty():
		printerr("Requires --asset, --expected and --report absolute file paths")
		quit(2)
		return
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(_expected_path)) != OK or not json.data is Dictionary:
		printerr("Invalid expected resource contract")
		quit(2)
		return
	_expected = json.data as Dictionary
	_run.call_deferred()


func _check(condition: bool, label: String) -> bool:
	_checks += 1
	if not condition:
		_failures.append(label)
		printerr("CHARACTER_RESOURCE_FAIL ", label)
	return condition


func _inspect_mesh(instance: MeshInstance3D) -> Dictionary:
	var result: Dictionary = {"node": String(instance.name)}
	var skeleton: Skeleton3D = instance.get_node_or_null(instance.skeleton) as Skeleton3D
	_check(skeleton != null, "Mesh resolves its real Skeleton3D: " + instance.name)
	if not _check(instance.skin != null, "Mesh has an imported Skin resource: " + instance.name):
		return result
	var skin: Skin = instance.skin
	result["skin_binds"] = skin.get_bind_count()
	_check(skin.get_bind_count() == int(_expected.get("joint_count", -1)), "Skin bind count: " + instance.name)
	var valid_binds: bool = skeleton != null
	if skeleton != null:
		for index: int in range(skin.get_bind_count()):
			var name: StringName = skin.get_bind_name(index)
			var bone: int = skeleton.find_bone(name) if not name.is_empty() else skin.get_bind_bone(index)
			valid_binds = valid_binds and bone >= 0 and bone < skeleton.get_bone_count()
	_check(valid_binds, "Every skin bind resolves a bone: " + instance.name)
	if not _check(instance.mesh is ArrayMesh, "Real imported ArrayMesh: " + instance.name):
		return result
	var mesh: ArrayMesh = instance.mesh as ArrayMesh
	var morphs: Array[String] = []
	for index: int in range(mesh.get_blend_shape_count()):
		morphs.append(String(mesh.get_blend_shape_name(index)))
	result["morph_names"] = morphs
	var expected_morphs: Dictionary = _expected.get("morph_names", {}) as Dictionary
	var expected_names: Array = expected_morphs.get(String(instance.name), []) as Array
	_check(morphs == expected_names, "Exact imported morph names: " + instance.name)
	var maximum: int = 0
	var minimum: float = INF
	var vertices_total: int = 0
	var positive_weights: int = 0
	var finite_nonnegative: bool = true
	var normalized: bool = true
	var valid_indices: bool = true
	for surface: int in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		if not _check(vertices.size() > 0 and weights.size() == joints.size() and weights.size() % vertices.size() == 0,
				"Imported joint/weight array layout: " + instance.name):
			continue
		var stride: int = int(weights.size() / vertices.size())
		if not _check(stride == 4 or stride == 8, "Imported joint array stride: " + instance.name):
			continue
		vertices_total += vertices.size()
		for vertex: int in range(vertices.size()):
			var count: int = 0
			var sum: float = 0.0
			for influence: int in range(stride):
				var offset: int = vertex * stride + influence
				var weight: float = weights[offset]
				finite_nonnegative = finite_nonnegative and is_finite(weight) and weight >= 0.0
				sum += weight
				if weight > 0.0:
					count += 1
					positive_weights += 1
					minimum = minf(minimum, weight)
					valid_indices = valid_indices and joints[offset] >= 0 and joints[offset] < skin.get_bind_count()
			maximum = maxi(maximum, count)
			normalized = normalized and absf(sum - 1.0) <= 0.0001
	_check(finite_nonnegative and normalized and valid_indices, "Finite normalized skin weights and valid indices: " + instance.name)
	_check(maximum > 0 and maximum <= 4, "Actual positive influences remain within four: " + instance.name)
	result["vertices"] = vertices_total
	result["positive_weight_count"] = positive_weights
	result["positive_influences_max"] = maximum
	result["minimum_positive_weight"] = minimum if is_finite(minimum) else 0.0
	result["weights_finite_nonnegative"] = finite_nonnegative
	result["weights_normalized_within_1e_4"] = normalized
	return result


func _run() -> void:
	var before: String = FileAccess.get_sha256(_asset)
	_report = {"engine": Engine.get_version_info().get("string", ""), "source_sha256_before": before,
		"scope": "Unchanged raw-source resource diagnostic; does not validate cleanup output",
		"cleanup_acceptance": "NOT_EVALUATED_RAW_SOURCE_DIAGNOSTIC", "final_acceptance": "NOT_GRANTED"}
	_check(before == String(_expected.get("source_sha256", "")), "Raw source matches verified SHA-256")
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if not _check(document.append_from_file(_asset, state) == OK, "Actual GLTFDocument import"):
		_finish()
		return
	var model: Node3D = document.generate_scene(state) as Node3D
	if not _check(model != null, "Actual generated character scene"):
		_finish()
		return
	root.add_child(model)
	await process_frame
	var skeletons: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
	_check(skeletons.size() == 1, "Exactly one imported skeleton")
	if skeletons.size() == 1:
		var skeleton: Skeleton3D = skeletons[0] as Skeleton3D
		var names: Array[String] = []
		for index: int in range(skeleton.get_bone_count()):
			names.append(skeleton.get_bone_name(index))
		var expected_bones: Array = _expected.get("bone_names", []) as Array
		names.sort()
		expected_bones.sort()
		_check(names == expected_bones, "Exact imported bone names")
		_report["bone_names"] = names
	var instances: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	_check(instances.size() == int(_expected.get("mesh_count", -1)), "Expected imported skinned mesh count")
	var meshes: Array[Dictionary] = []
	for item: Node in instances:
		meshes.append(_inspect_mesh(item as MeshInstance3D))
	_report["meshes"] = meshes
	var clips: Array[String] = []
	var players: Array[Node] = model.find_children("*", "AnimationPlayer", true, false)
	_check(not players.is_empty(), "Imported AnimationPlayer exists")
	for item: Node in players:
		var player: AnimationPlayer = item as AnimationPlayer
		for clip: String in player.get_animation_list():
			if clip == "RESET":
				continue
			clips.append(clip)
			var animation: Animation = player.get_animation(clip)
			_check(animation != null and animation.length > 0.0 and animation.get_track_count() > 0, "Real populated clip: " + clip)
	var expected_clips: Array = _expected.get("animation_clips", []) as Array
	clips.sort()
	expected_clips.sort()
	_check(clips == expected_clips, "Exact imported animation clip names")
	_report["animation_clips"] = clips
	_report["source_sha256_after"] = FileAccess.get_sha256(_asset)
	_check(before == String(_report["source_sha256_after"]), "Raw source file remains unchanged")
	model.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	_report["checks"] = _checks
	_report["failures"] = _failures
	_report["resource_checks_passed"] = _failures.is_empty()
	_report["engine_render"] = "NOT_PERFORMED_HEADLESS"
	_report["deformation"] = "NOT_VISUALLY_TESTED"
	_report["android"] = "NOT_PERFORMED"
	var file: FileAccess = FileAccess.open(_report_path, FileAccess.WRITE)
	if file == null:
		printerr("Cannot write resource diagnostic report")
		quit(2)
		return
	file.store_string(JSON.stringify(_report, "\t") + "\n")
	file.close()
	print("CHARACTER_RESOURCE_RESULT ", JSON.stringify({"checks": _checks, "failures": _failures, "passed": _failures.is_empty()}))
	quit(0 if _failures.is_empty() else 1)
