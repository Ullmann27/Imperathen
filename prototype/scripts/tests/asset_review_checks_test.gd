extends SceneTree
const Review: Script = preload("res://scripts/tests/asset_review_checks.gd")
const Materials: Script = preload("res://scripts/tests/asset_render_materials.gd")
var _output: String = ""
var _negative_asset: String = ""
var _negative_contract: String = ""
var _negative_image: String = ""
var _checks: int = 0
var _failures: Array[String] = []
var _report: Dictionary = {}

func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	for index: int in range(arguments.size() - 1):
		match arguments[index]:
			"--output": _output = arguments[index + 1]
			"--negative-asset": _negative_asset = arguments[index + 1]
			"--negative-contract": _negative_contract = arguments[index + 1]
			"--negative-image": _negative_image = arguments[index + 1]
	if _output.is_empty() or OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1" or _negative_asset.is_empty() != _negative_contract.is_empty():
		printerr("Requires isolated test and --output; negative asset requires its explicit contract")
		quit(2)
		return
	_run.call_deferred()

func _check(value: bool, label: String) -> void:
	_checks += 1
	if not value:
		_failures.append(label)
		printerr("ASSET_REVIEW_FAIL ", label)

func _plane(reverse: bool, reverse_one: bool = false, reverse_normals: bool = false) -> MeshInstance3D:
	var primitive: PlaneMesh = PlaneMesh.new()
	var arrays: Array = primitive.surface_get_arrays(0)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if reverse or reverse_one:
		for index: int in range(0, indices.size(), 3):
			if reverse_one and index > 0:
				break
			var saved: int = indices[index + 1]
			indices[index + 1] = indices[index + 2]
			indices[index + 2] = saved
		arrays[Mesh.ARRAY_INDEX] = indices
	if reverse_normals:
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for index: int in range(normals.size()):
			normals[index] = -normals[index]
		arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var result: MeshInstance3D = MeshInstance3D.new()
	result.mesh = mesh
	result.name = "AuthoredShell"
	return result

func _geometry() -> void:
	var stage: Node3D = Node3D.new()
	root.add_child(stage)
	var contract: Dictionary = {"oriented_exterior_meshes": [{"mesh": "AuthoredShell", "direction": [0, 1, 0], "minimum_absolute_dot": 0.5, "minimum_triangles": 2}]}
	var valid: MeshInstance3D = _plane(false)
	stage.add_child(valid)
	var result: Dictionary = Review.inspect_scene(stage, contract)
	_check(bool(result["passed"]), "Actual native PlaneMesh winding agrees with Godot clockwise front faces")
	_check((result["meshes"] as Array).size() == 1 and int(result["meshes"][0]["exterior_triangles"]) == 2, "Declared actual triangles are measured")
	valid.free()
	var reversed: MeshInstance3D = _plane(true, false, true)
	stage.add_child(reversed)
	result = Review.inspect_scene(stage, contract)
	_check(not bool(result["passed"]) and int(result["meshes"][0]["inward_exterior_triangles"]) == 2, "Whole inverted shell is rejected even when shading normals follow its winding")
	reversed.free()
	var seam: MeshInstance3D = _plane(false, true)
	stage.add_child(seam)
	result = Review.inspect_scene(stage, {"winding_consistency_meshes": ["AuthoredShell"]})
	_check(not bool(result["passed"]) and int(result["meshes"][0]["same_direction_shared_edges"]) == 1, "Single reversed triangle produces a real same-direction shared edge")
	seam.free()
	var wrong_normals: MeshInstance3D = _plane(false, false, true)
	stage.add_child(wrong_normals)
	result = Review.inspect_scene(stage, contract)
	_check(not bool(result["passed"]) and int(result["meshes"][0]["opposed_shading_normals"]) == 2, "Opposed shading normals are detected independently of index orientation")
	wrong_normals.free()
	_check(not bool(Review.inspect_scene(stage, contract)["passed"]), "Absent declared mesh is rejected")
	_check(not bool(Review.validate_contract({"oriented_exterior_meshes": [{"mesh": "Broken"}]})["passed"]), "Incomplete exterior declaration is rejected")
	_check(bool(Review.inspect_scene(stage, {})["passed"]), "No invented orientation contract applied to arbitrary assets")
	var overflow: Dictionary = contract.duplicate(true)
	overflow["oriented_exterior_meshes"][0]["direction"] = [0, 1e100, 0]
	_check(not bool(Review.validate_contract(overflow)["passed"]), "Finite float64 JSON direction overflowing actual Vector3 is rejected")
	overflow["oriented_exterior_meshes"][0]["direction"] = [0, 1e30, 0]
	_check(bool(Review.validate_contract(overflow)["passed"]), "Finite large Vector3 direction normalizes without length overflow")
	_check(not bool(Review.validate_contract({"interior_review": {"position": [0, 1e100, 0], "target": [0, 0, 0]}})["passed"]), "Interior camera Vector3 overflow is rejected")
	_check(not bool(Review.validate_contract({"roof_underside_probes": [{"id": "bad", "from": [0, 0, 0], "to": [0, 1, 0]}]})["passed"]), "Underside probe cannot omit its actual mesh contract")
	stage.free()

func _roof_physics() -> void:
	var stage: Node3D = Node3D.new()
	root.add_child(stage)
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(2.0, 0.3, 2.0)
	var body: StaticBody3D = StaticBody3D.new()
	body.set_meta("source_mesh", "RoofBoarding")
	body.position = Vector3(0.0, 2.0, 0.0)
	body.collision_layer = 1
	var collider: CollisionShape3D = CollisionShape3D.new()
	var shape: ConcavePolygonShape3D = box.create_trimesh_shape()
	shape.backface_collision = false
	collider.shape = shape
	body.add_child(collider)
	stage.add_child(body)
	await physics_frame
	await physics_frame
	var contract: Dictionary = {"roof_underside_probes": [{"id": "underside", "from": [0, 0, 0], "to": [0, 4, 0], "allowed_meshes": ["RoofBoarding"]}], "roof_opening_probes": [{"id": "opening", "from": [3, 0, 0], "to": [3, 4, 0]}]}
	var space: PhysicsDirectSpaceState3D = stage.get_world_3d().direct_space_state
	var result: Dictionary = Review.inspect_roof_space(space, contract)
	_check(bool(result["passed"]) and (result["probes"] as Array).size() == 2, "Real one-sided collision exposes a downward roof face and a clear opening")
	var blocked: Dictionary = contract.duplicate(true)
	blocked["roof_opening_probes"][0]["from"] = [0, 0, 0]
	blocked["roof_opening_probes"][0]["to"] = [0, 4, 0]
	_check(not bool(Review.inspect_roof_space(space, blocked)["passed"]), "Actual obstruction of declared smoke opening fails")
	var absent: Dictionary = contract.duplicate(true)
	absent["roof_underside_probes"][0]["from"] = [3, 0, 0]
	absent["roof_underside_probes"][0]["to"] = [3, 4, 0]
	_check(not bool(Review.inspect_roof_space(space, absent)["passed"]), "A missing physical underside fails instead of accepting a back face")
	stage.free()

func _material_visibility() -> void:
	var shader: Shader = load("res://shaders/valdora_prop_mobile.gdshader") as Shader
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_BACK
	var back: Dictionary = Materials.shader_variant(shader, material)
	_check(bool(back["passed"]) and back["shader"] == shader, "One-sided source retains the exact back-cull candidate")
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var double_sided: Dictionary = Materials.shader_variant(shader, material)
	_check(bool(double_sided["passed"]) and bool(double_sided["receipt"]["only_render_mode_changed"]) and (double_sided["shader"] as Shader).code != shader.code and material.cull_mode == BaseMaterial3D.CULL_DISABLED, "Legitimate double-sided material preserves visibility without changing source or PBR shader body")
	material.cull_mode = BaseMaterial3D.CULL_FRONT
	_check(not bool(Materials.shader_variant(shader, material)["passed"]), "Unsupported front-cull source is rejected")
	material.cull_mode = BaseMaterial3D.CULL_BACK
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_check(not bool(Materials.shader_variant(shader, material)["passed"]), "Transparent material is not silently converted to opaque")

func _images() -> void:
	var image: Image = Image.create(100, 100, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.4, 0.5, 0.6, 1.0))
	_check(bool(Review.clipping_metrics(image)["passed"]), "Ordinary bounded studio pixels pass")
	for index: int in range(5):
		image.set_pixel(index, 0, Color.WHITE)
	_check(bool(Review.clipping_metrics(image)["passed"]), "A small 0.05 percent highlight is allowed")
	image.fill(Color.WHITE)
	_check(not bool(Review.clipping_metrics(image)["passed"]), "Broad white clipping is rejected")
	image.fill(Color(1.0, 0.4, 0.3, 1.0))
	_check(not bool(Review.clipping_metrics(image)["passed"]), "Single-channel clipping is independently rejected")
	_check(not bool(Review.clipping_metrics(null)["passed"]), "Missing image never passes")
	if not _negative_image.is_empty():
		var actual: Image = Image.load_from_file(_negative_image)
		var measured: Dictionary = Review.clipping_metrics(actual)
		_report["actual_old_image"] = measured
		_check(not bool(measured["passed"]) and measured.has("pixels"), "Actual former CI image fails the new bounded technical-stage check")

func _old_asset() -> void:
	if _negative_asset.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_negative_contract))
	if not parsed is Dictionary:
		_check(false, "Actual negative contract must parse")
		return
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if document.append_from_file(_negative_asset, state) != OK:
		_check(false, "Actual negative GLB must import")
		return
	var model: Node3D = document.generate_scene(state) as Node3D
	if model == null:
		_check(false, "Actual negative GLB scene must exist")
		return
	root.add_child(model)
	var result: Dictionary = Review.inspect_scene(model, parsed as Dictionary)
	_report["actual_old_asset"] = result
	_report["actual_old_asset_sha256"] = FileAccess.get_sha256(_negative_asset)
	_check(not bool(result["passed"]) and not (result.get("meshes", []) as Array).is_empty(), "Actual former CI roof fails the exterior/winding gate")
	model.free()

func _run() -> void:
	_report = {"engine": Engine.get_version_info(), "gpu_render": "NOT_PERFORMED", "visual_acceptance": "NOT_GRANTED"}
	_geometry()
	await _roof_physics()
	_material_visibility()
	_images()
	_old_asset()
	_report["checks"] = _checks
	_report["failures"] = _failures
	_report["passed"] = _failures.is_empty()
	var file: FileAccess = FileAccess.open(_output, FileAccess.WRITE)
	if file == null:
		printerr("Cannot write review-check receipt")
		quit(2)
		return
	file.store_string(JSON.stringify(_report, "\t") + "\n")
	file.close()
	print("ASSET_REVIEW_CHECKS_RESULT checks=", _checks, " failures=", _failures.size())
	quit(0 if _failures.is_empty() else 1)
