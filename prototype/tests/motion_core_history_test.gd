extends SceneTree
## Execute the unchanged complete production recorder, including its real
## two-pose history across all nine commands. This is a wiring regression;
## all raw product metrics/errors remain in the receipt, never a release pass.
const Measurement = preload("res://tests/motion_core_measurement.gd")
const SOURCE: String = "assets/meshy/characters/unit_legacy_gladiator_0.glb"
const ORIGINAL_SHA256: String = "85dc66b0f0162955d8d17e90f6c8722697e10bca1fa7495eaf27d5f09cb47123"
const COMMANDS: Array[String] = ["idle","talk","march","run","stop","work","block","attack","hit"]
const SOURCES: Array[String] = [
	SOURCE,"scenes/character_core/imperathen_character.tscn",
	"scripts/character_core/character_core.gd","scripts/character_core/meshy_core_adapter.gd",
	"scripts/character_core/locomotion_graph.gd","scripts/character_core/foot_placement.gd",
	"scripts/character_core/foot_alignment_modifier.gd","tests/motion_core_measurement.gd",
	"tests/motion_core_sources.gd","tests/motion_core_observer.gd","tests/motion_core_loops.gd",
	"tests/motion_skin_measurement.gd","tests/motion_core_history_test.gd"]
var checks: int = 0
var failures: Array[String] = []
var _receipt: String = "user://core-history-wiring.json"


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("CORE_HISTORY_WIRING_FAIL isolated-test environment required")
		quit(2)
		return
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--receipt="):
			_receipt = argument.trim_prefix("--receipt=")
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("CORE_HISTORY_WIRING_FAIL ",label)
	return ok


func _source_hashes() -> Dictionary:
	var result: Dictionary = {}
	for path: String in SOURCES:
		var digest: String = FileAccess.get_sha256("res://"+path)
		_check(digest.length()==64,"actual source bytes are available: "+path)
		result[path] = digest
	return result


func _run() -> void:
	var before: Dictionary = _source_hashes()
	if not _check(Engine.physics_ticks_per_second==60,"actual production physics clock is 60 Hz") or not _check(before[SOURCE]==ORIGINAL_SHA256,"exact independently verified original Gladiator LOD0 bytes"):
		quit(2)
		return
	# No surrogate observer, direct AnimationPlayer or shortened command loop.
	var measured: Dictionary = await Measurement.new().measure(self,SOURCE)
	var binding: Dictionary = measured.get("source_binding",{})
	_check(binding.get("loaded_source","")=="res://"+SOURCE and binding.get("source_sha256","")==ORIGINAL_SHA256,"actual recorder binds the exact original scene/model")
	_check(binding.get("adapter","")=="res://scripts/character_core/meshy_core_adapter.gd" and binding.get("runtime_script","")=="res://scripts/character_core/character_core.gd","existing factory and authoritative CharacterCore execute")
	_check(bool(binding.get("native_graph",false)),"actual existing AnimationTree is active")
	var clips: Array = measured.get("clips",[])
	_check(clips.size()==COMMANDS.size(),"all nine actual production commands returned")
	_check((measured.get("observations",[]) as Array).size()==COMMANDS.size()*3,"all existing command/contact/skin observations retained")
	var previous_first: int = -1
	var previous_count: int = 0
	var recorded_errors: Array[String] = []
	for message: String in measured.get("errors",[]):
		recorded_errors.append("measurement: "+message)
	for index: int in range(clips.size()):
		var clip: Dictionary = clips[index]
		var name: String = String(clip.get("core_command",""))
		_check(index<COMMANDS.size() and name==COMMANDS[index],"unchanged production command order: "+name)
		_check(int(clip.get("sample_hz",0))==60 and int(clip.get("sample_count",0))>=121,"complete native command window: "+name)
		var evidence: Dictionary = clip.get("transition_evidence",{})
		_check(bool(evidence.get("valid",false)) and (evidence.get("errors",[]) as Array).is_empty(),"actual pre/post command history is valid: "+name)
		var frames: Array = evidence.get("physics_frames",[])
		if _check(frames.size()==3,"three recorded actual frame identifiers: "+name):
			_check(int(frames[0])>=0 and int(frames[1])-int(frames[0])==1 and int(frames[2])-int(frames[1])==1,"consecutive actual 60-Hz poses: "+name)
			if previous_first>=0:
				_check(int(frames[2])==previous_first+previous_count,"history advances continuously across the actual command boundary: "+name)
			previous_first = int(frames[2])
		previous_count = int(clip.get("sample_count",0))
		var poses: Array = evidence.get("actual_rig_poses",[])
		if _check(poses.size()==3,"all three actual rig poses are preserved: "+name):
			for pose: Array in poses:
				_check(pose.size()==int(measured.get("bones",0)) and not pose.is_empty(),"complete actual bone hierarchy preserved: "+name)
		if not bool(clip.get("finite",false)):
			recorded_errors.append(name+": actual production measurement contains nonfinite data")
		for message: String in clip.get("errors",[]):
			recorded_errors.append(name+": "+message)
	var after: Dictionary = _source_hashes()
	_check(before==after,"all bound original/runtime/recorder bytes remain unchanged during execution")
	var output: FileAccess = FileAccess.open(_receipt,FileAccess.WRITE)
	if output==null:
		printerr("CORE_HISTORY_WIRING_FAIL receipt path cannot be written")
		quit(2)
		return
	output.store_string(JSON.stringify({"schema_version":1,"scope":"Complete original nine-command producer/history wiring regression; no product or release acceptance",
		"engine":Engine.get_version_info(),"checks":checks,"wiring_passed":failures.is_empty(),"wiring_failures":failures,
		"product_accepted":false,"recorded_measurement_errors":recorded_errors,"source_files_sha256":before,
		"source_files_after_sha256":after,"measurement":measured},"\t"))
	output.close()
	var proof: FileAccess = FileAccess.open(_receipt+".binding.json",FileAccess.WRITE)
	if proof==null:
		printerr("CORE_HISTORY_WIRING_FAIL raw-report hash binding cannot be written")
		quit(2)
		return
	proof.store_string(JSON.stringify({"raw_report_sha256":FileAccess.get_sha256(_receipt),"source_files_sha256":before,
		"wiring_passed":failures.is_empty(),"product_accepted":false},"\t"))
	proof.close()
	print("CORE_HISTORY_WIRING_RESULT checks=%d failures=%d commands=%d recorded_measurement_errors=%d product_accepted=false" % [checks,failures.size(),clips.size(),recorded_errors.size()])
	print("CORE_HISTORY_WIRING_PASS" if failures.is_empty() else "CORE_HISTORY_WIRING_FAIL")
	quit(0 if failures.is_empty() else 1)
