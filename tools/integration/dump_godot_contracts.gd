extends SceneTree
## ClassDB includes script-visible native methods omitted by GDExtension JSON.
## This metadata dump does not compile or run the game.

func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if arguments.size() != 2 or arguments[0] != "--output" or FileAccess.file_exists(arguments[1]):
		printerr("Requires --output /absolute/new-native-contracts.json")
		quit(2)
		return
	var records: Array[Dictionary] = []
	var classes: PackedStringArray = ClassDB.get_class_list()
	classes.sort()
	for name: String in classes:
		var methods: Array[Dictionary] = []
		for entry: Dictionary in ClassDB.class_get_method_list(name, true):
			methods.append({"name": String(entry["name"])})
		var signals: Array[Dictionary] = []
		for entry: Dictionary in ClassDB.class_get_signal_list(name, true):
			signals.append({"name": String(entry["name"])})
		records.append({"name": name, "inherits": String(ClassDB.get_parent_class(name)), "methods": methods, "signals": signals})
	var script: Script = get_script() as Script
	var report: Dictionary = {"metadata_source": "ClassDB", "header": Engine.get_version_info(), "classes": records, "generator_sha256": FileAccess.get_sha256(script.resource_path)}
	var file: FileAccess = FileAccess.open(arguments[1], FileAccess.WRITE)
	if file == null:
		printerr("Cannot write native contract metadata")
		quit(2)
		return
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	print("NATIVE_CONTRACT_DUMP_PASS classes=", records.size())
	quit(0)
