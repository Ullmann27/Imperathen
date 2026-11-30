extends SceneTree
## Real native resource tests plus an EditorScenePostImport round trip.
## No GLTFDocument work runs in _initialize (the scene tree is not ready there).
const Policy: Script = preload("res://scripts/visuals/gltf_vertex_colors.gd")
const FIXTURE: String = "res://fixtures/vertex_color_fixture.glb"
const POST_IMPORT: String = "res://import/gltf_vertex_color_post_import.gd"
var _mode: String = ""
var _output: String = ""
var _checks: int = 0
var _failures: Array[String] = []
var _report: Dictionary = {}

func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	for index: int in range(arguments.size() - 1):
		if arguments[index] == "--mode":
			_mode = arguments[index + 1]
		elif arguments[index] == "--output":
			_output = arguments[index + 1]
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1" or _mode not in ["unit", "configure", "imported"] or _output.is_empty():
		printerr("Requires isolated fixture, --mode unit|configure|imported and --output")
		quit(2)
		return
	_run.call_deferred()

func _check(condition: bool, label: String) -> bool:
	_checks += 1
	if not condition:
		_failures.append(label)
		printerr("VERTEX_COLOR_FAIL ", label)
	return condition

func _surface(mesh: ArrayMesh, material: Material, colored: bool, offset: float = 0.0) -> void:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(offset, 0.0, 0.0), Vector3(offset + 1.0, 0.0, 0.0), Vector3(offset, 1.0, 0.0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN])
	if colored:
		arrays[Mesh.ARRAY_COLOR] = PackedColorArray([Color(0.2, 0.4, 0.6, 1.0), Color(0.8, 0.7, 0.6, 1.0), Color.WHITE])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)

func _instance(label: String, material: Material, colored: bool) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = label
	var mesh: ArrayMesh = ArrayMesh.new()
	_surface(mesh, material, colored)
	instance.mesh = mesh
	return instance

func _unit() -> void:
	_check(not bool(Policy.apply_to_scene(null).get("passed", true)), "Invalid root is rejected")
	var stage: Node3D = Node3D.new()
	stage.name = "VertexColorFixture"
	root.add_child(stage)
	var shared: StandardMaterial3D = StandardMaterial3D.new()
	shared.resource_name = "SharedOpaquePBR"
	shared.albedo_color = Color(0.8, 0.7, 0.6, 1.0)
	shared.roughness = 0.63
	shared.metallic = 0.17
	shared.cull_mode = BaseMaterial3D.CULL_DISABLED
	var texture: GradientTexture1D = GradientTexture1D.new()
	texture.gradient = Gradient.new()
	shared.albedo_texture = texture
	var colored: MeshInstance3D = _instance("ColoredSingle", shared, true)
	var plain: MeshInstance3D = _instance("PlainSingle", shared, false)
	var second: MeshInstance3D = _instance("ColoredSecond", shared, true)
	for item: MeshInstance3D in [colored, plain, second]:
		stage.add_child(item)
		item.owner = stage
	var before: Array = colored.mesh.surface_get_arrays(0)
	var result: Dictionary = Policy.apply_to_scene(stage)
	_check(bool(result.get("passed", false)), "Valid native meshes accepted")
	_check(result.get("colored_surfaces") == 2 and result.get("repaired_surfaces") == 2 and result.get("copied_materials") == 1, "Two colored surfaces share one preserved-material copy")
	var changed: StandardMaterial3D = colored.get_active_material(0) as StandardMaterial3D
	_check(changed != null and changed != shared, "Original shared material is never modified")
	_check(changed.vertex_color_use_as_albedo and not changed.vertex_color_is_srgb, "glTF colors use linear albedo multiplication")
	_check(not shared.vertex_color_use_as_albedo and plain.get_active_material(0) == shared, "Uncolored surface and shared source remain unchanged")
	_check(second.get_active_material(0) == changed, "Identical colored users reuse one material copy")
	_check(changed.albedo_texture == texture and changed.albedo_color == shared.albedo_color, "Original texture reference and albedo factor retained")
	_check(is_equal_approx(changed.roughness, 0.63) and is_equal_approx(changed.metallic, 0.17) and changed.cull_mode == shared.cull_mode, "PBR values and culling retained")
	_check(before == colored.mesh.surface_get_arrays(0), "Geometry and authored color arrays are byte-equivalent")
	var again: Dictionary = Policy.apply_to_scene(stage)
	_check(bool(again.get("passed", false)) and again.get("repaired_surfaces") == 0 and again.get("copied_materials") == 0, "Repeated application is idempotent")
	_check(colored.get_active_material(0) == changed, "Repeated application retains material identity")
	var mixed: MeshInstance3D = _instance("MixedOverride", shared, true)
	_surface(mixed.mesh as ArrayMesh, shared, false, 2.0)
	mixed.material_override = shared
	var mixed_result: Dictionary = Policy.apply_to_scene(mixed)
	_check(bool(mixed_result.get("passed", false)) and mixed_result.get("repaired_surfaces") == 1, "Root mesh and mixed surfaces supported")
	_check(mixed.material_override == null and mixed.get_active_material(1) == shared, "Global override converted without recoloring uncolored surface")
	var mixed_colored: BaseMaterial3D = mixed.get_active_material(0) as BaseMaterial3D
	_check(mixed_colored != shared and mixed_colored.vertex_color_use_as_albedo and not mixed_colored.vertex_color_is_srgb, "Only actual colored surface receives corrected variant")
	mixed.free()
	var srgb_source: StandardMaterial3D = StandardMaterial3D.new()
	srgb_source.vertex_color_use_as_albedo = true
	srgb_source.vertex_color_is_srgb = true
	var srgb_mesh: MeshInstance3D = _instance("WrongSrgb", srgb_source, true)
	_check(bool(Policy.apply_to_scene(srgb_mesh).get("passed", false)), "Incorrect sRGB flag corrected on a copy")
	_check(srgb_source.vertex_color_is_srgb and not (srgb_mesh.get_active_material(0) as BaseMaterial3D).vertex_color_is_srgb, "Input source retained while glTF output remains linear")
	srgb_mesh.free()
	var invalid: Node3D = Node3D.new()
	var repairable: MeshInstance3D = _instance("ValidBeforeInvalid", shared, true)
	var unsupported: MeshInstance3D = _instance("UnsupportedShader", ShaderMaterial.new(), true)
	invalid.add_child(repairable)
	invalid.add_child(unsupported)
	var rejected: Dictionary = Policy.apply_to_scene(invalid)
	_check(not bool(rejected.get("passed", true)) and rejected.get("repaired_surfaces") == 0, "Unsupported colored material rejects the whole transaction")
	_check(repairable.get_active_material(0) == shared and repairable.get_surface_override_material(0) == null, "No partial mutation before rejection")
	invalid.free()
	# Export real mesh data with the intentionally unmodified source material.
	for item: MeshInstance3D in [colored, second]:
		item.set_surface_override_material(0, null)
	# A generated texture is tested by native identity above; a stable numeric
	# PBR material keeps this GLB fixture independent of texture encoders.
	shared.albedo_texture = null
	var directory_error: Error = DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://fixtures"))
	_check(directory_error == OK, "Fixture directory created")
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var appended: Error = document.append_from_scene(stage, state)
	_check(appended == OK, "Real GLTFDocument serializes authored native scene")
	if appended == OK:
		_check(document.write_to_filesystem(state, FIXTURE) == OK, "Real GLB fixture exported")
	stage.free()

func _imported(configure: bool) -> void:
	var packed: PackedScene = load(FIXTURE) as PackedScene
	if not _check(packed != null, "Actual editor-imported PackedScene loads"):
		return
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	var rows: Array[Dictionary] = []
	var colored_count: int = 0
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var instance: MeshInstance3D = node as MeshInstance3D
		var material: BaseMaterial3D = instance.get_active_material(0) as BaseMaterial3D
		if not _check(material != null, "Actual imported material exists: " + instance.name):
			continue
		var colors: Variant = instance.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var colored: bool = colors is PackedColorArray and not (colors as PackedColorArray).is_empty()
		rows.append({"mesh": String(instance.name), "has_color": colored, "use_as_albedo": material.vertex_color_use_as_albedo, "is_srgb": material.vertex_color_is_srgb})
		if colored:
			colored_count += 1
			if not configure:
				_check(material.vertex_color_use_as_albedo and not material.vertex_color_is_srgb, "Serialized post-import material preserves linear COLOR_0: " + instance.name)
		else:
			_check(not material.vertex_color_use_as_albedo, "Actual uncolored imported material unchanged")
		_check(is_equal_approx(material.roughness, 0.63) and is_equal_approx(material.metallic, 0.17), "Actual glTF round trip retains PBR factors")
	_check(rows.size() == 3 and colored_count == 2, "Actual GLB contains expected three meshes and two color streams")
	_report["imported_surfaces"] = rows
	_report["fixture_sha256"] = FileAccess.get_sha256(FIXTURE)
	if configure:
		_check(not scene.has_meta("imperathen_vertex_color_import"), "Raw import control has no post-import policy receipt")
		var configuration: ConfigFile = ConfigFile.new()
		if _check(configuration.load(FIXTURE + ".import") == OK, "Editor generated its real import settings"):
			_report["import_settings_mtime_seconds_before"] = FileAccess.get_modified_time(FIXTURE + ".import")
			configuration.set_value("params", "import_script/path", POST_IMPORT)
			_check(configuration.save(FIXTURE + ".import") == OK, "Configure actual documented Import Script / Path")
			_report["import_settings_mtime_seconds_after"] = FileAccess.get_modified_time(FIXTURE + ".import")
	else:
		_check(scene.has_meta("imperathen_vertex_color_import"), "Editor actually invoked production EditorScenePostImport")
		var receipt: Variant = scene.get_meta("imperathen_vertex_color_import", {})
		_check(receipt is Dictionary and bool((receipt as Dictionary).get("passed", false)), "Serialized production policy receipt reports valid transaction")
		_report["post_import_receipt"] = receipt
		var repeated: Dictionary = Policy.apply_to_scene(scene)
		_check(bool(repeated.get("passed", false)) and repeated.get("repaired_surfaces") == 0, "Runtime import policy agrees with editor-imported result")
	scene.free()

func _run() -> void:
	_report = {"mode": _mode, "engine": Engine.get_version_info(), "gpu_render": "NOT_PERFORMED", "android": "NOT_PERFORMED"}
	if _mode == "unit":
		_unit()
	else:
		_imported(_mode == "configure")
	_report["checks"] = _checks
	_report["failures"] = _failures
	_report["passed"] = _failures.is_empty()
	var file: FileAccess = FileAccess.open(_output, FileAccess.WRITE)
	if file == null:
		printerr("Cannot write vertex-color receipt")
		quit(2)
		return
	file.store_string(JSON.stringify(_report, "\t") + "\n")
	file.close()
	print("GLTF_VERTEX_COLOR_RESULT mode=", _mode, " checks=", _checks, " failures=", _failures.size())
	quit(0 if _failures.is_empty() else 1)
