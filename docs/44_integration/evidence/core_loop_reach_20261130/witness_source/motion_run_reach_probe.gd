extends SceneTree
const Witness = preload("res://tests/diagnostics/motion_run_reach_witness.gd")
const SOURCE: String = "assets/meshy/characters/unit_legacy_gladiator_0.glb"
var receipt: String = "user://run-reach-witness.json"

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST")!="1":
		quit(2)
		return
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--receipt="):
			receipt = argument.trim_prefix("--receipt=")
	_run.call_deferred()

func _sources() -> Dictionary:
	var hashes: Dictionary = {}
	for path: String in [SOURCE,"scripts/character_core/character_core.gd","scripts/character_core/locomotion_graph.gd",
		"scripts/character_core/foot_placement.gd","scripts/character_core/foot_alignment_modifier.gd",
		"scripts/character_core/meshy_core_adapter.gd","tests/motion_core_sources.gd","tests/motion_core_measurement.gd",
		"tests/motion_core_observer.gd","tests/motion_core_loops.gd","tests/motion_skin_measurement.gd",
		"tests/diagnostics/motion_run_reach_witness.gd","tests/diagnostics/motion_run_reach_probe.gd"]:
		hashes[path] = FileAccess.get_sha256("res://"+path)
	return hashes

func _run() -> void:
	var before: Dictionary = _sources()
	var witness: RefCounted = Witness.new()
	var measured: Dictionary = await witness.measure(self,SOURCE)
	var after: Dictionary = _sources()
	var complete: bool = before == after and (measured.errors as Array).is_empty() and (measured.clips as Array).size()==9 and (witness.trace as Array).size()==31
	var file: FileAccess = FileAccess.open(receipt,FileAccess.WRITE)
	if file == null:
		quit(2)
		return
	file.store_string(JSON.stringify({"scope":"Read-only original nine-command native witness; no changed product metric, limit or runtime",
		"engine":Engine.get_version_info(),"source_sha256":before,"source_sha256_after":after,
		"complete":complete,"product_accepted":false,"trace":witness.trace,"measurement":measured},"\t"))
	file.close()
	print("RUN_REACH_WITNESS_COMPLETE=%s trace_frames=%d report_sha256=%s" % [complete,witness.trace.size(),FileAccess.get_sha256(receipt)])
	quit(0 if complete else 1)
