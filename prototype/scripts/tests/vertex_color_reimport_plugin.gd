@tool
extends EditorPlugin
## Enabled only by the isolated Python fixture after external import settings
## have been saved. Reimport through the public native API, independent of the
## filesystem's timestamp resolution. No importer caches are deleted or edited.
const FIXTURE: String = "res://fixtures/vertex_color_fixture.glb"
const POST_IMPORT: String = "res://import/gltf_vertex_color_post_import.gd"
var _output: String = ""
var _checks: int = 0
var _failures: Array[String] = []
var _started: Array[PackedStringArray] = []
var _finished: Array[PackedStringArray] = []
var _report: Dictionary = {}

func _enter_tree() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		push_error("Native reimport fixture is restricted to the isolated test project")
		return
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	for index: int in range(arguments.size() - 1):
		if arguments[index] == "--reimport-report":
			_output = arguments[index + 1]
	if _output.is_empty():
		printerr("Native reimport fixture requires --reimport-report")
		get_tree().quit(2)
		return
	_run.call_deferred()

func _check(value: bool, label: String) -> bool:
	_checks += 1
	if not value:
		_failures.append(label)
		printerr("VERTEX_COLOR_REIMPORT_FAIL ", label)
	return value

func _on_started(paths: PackedStringArray) -> void:
	_started.append(paths)

func _on_finished(paths: PackedStringArray) -> void:
	_finished.append(paths)

func _run() -> void:
	_report = {"mode": "native_reimport", "engine": Engine.get_version_info(),
		"api": "EditorInterface.get_resource_filesystem().reimport_files",
		"gpu_render": "NOT_PERFORMED", "android": "NOT_PERFORMED"}
	var filesystem: EditorFileSystem = EditorInterface.get_resource_filesystem()
	if not _check(Engine.is_editor_hint() and filesystem != null, "Actual native editor filesystem is available"):
		_finish()
		return
	await get_tree().process_frame
	var deadline: int = Time.get_ticks_msec() + 30000
	while filesystem.is_scanning() or filesystem.is_importing() or filesystem.get_file_type(FIXTURE).is_empty():
		if Time.get_ticks_msec() > deadline:
			_check(false, "Editor startup scan and import complete before explicit reimport")
			_finish()
			return
		await get_tree().process_frame
	_check(not filesystem.is_scanning() and not filesystem.is_importing() and not filesystem.get_file_type(FIXTURE).is_empty(), "Editor startup scan and import complete before explicit reimport")
	var configuration: ConfigFile = ConfigFile.new()
	if not _check(configuration.load(FIXTURE + ".import") == OK and configuration.get_value("params", "import_script/path", "") == POST_IMPORT, "Actual import settings name the existing production post-import script"):
		_finish()
		return
	var before: String = FileAccess.get_sha256(FIXTURE)
	if not _check(not before.is_empty(), "Actual source GLB exists before reimport"):
		_finish()
		return
	filesystem.resources_reimporting.connect(_on_started)
	filesystem.resources_reimported.connect(_on_finished)
	filesystem.reimport_files(PackedStringArray([FIXTURE]))
	filesystem.resources_reimporting.disconnect(_on_started)
	filesystem.resources_reimported.disconnect(_on_finished)
	_check(_started.size() == 1 and _started[0] == PackedStringArray([FIXTURE]), "Native editor emitted the exact requested reimport start")
	_check(_finished.size() == 1 and _finished[0] == PackedStringArray([FIXTURE]), "Native editor emitted the exact completed reimport")
	_check(not filesystem.is_importing(), "Blocking native reimport has completed")
	var after: String = FileAccess.get_sha256(FIXTURE)
	_check(before == after, "Native reimport preserves the original GLB bytes")
	_report["fixture_sha256"] = after
	_report["resources_reimporting"] = _started
	_report["resources_reimported"] = _finished
	await get_tree().process_frame
	_finish()

func _finish() -> void:
	_report["checks"] = _checks
	_report["failures"] = _failures
	_report["passed"] = _failures.is_empty()
	var file: FileAccess = FileAccess.open(_output, FileAccess.WRITE)
	if file == null:
		printerr("Cannot write native reimport receipt")
		get_tree().quit(2)
		return
	file.store_string(JSON.stringify(_report, "\t") + "\n")
	file.close()
	print("VERTEX_COLOR_NATIVE_REIMPORT_RESULT checks=", _checks, " failures=", _failures.size())
	get_tree().quit(0 if _failures.is_empty() else 1)
