extends SceneTree
## Real complete original recorder with unchanged product loop limits.
## Fault controls mutate copies of its four actual poses and are labelled as
## arithmetic controls; they are never submitted as production engine samples.
const Measurement = preload("res://tests/motion_core_measurement.gd")
const Loops = preload("res://tests/motion_core_loops.gd")
const SOURCE: String = "assets/meshy/characters/unit_legacy_gladiator_0.glb"
const SOURCE_SHA256: String = "85dc66b0f0162955d8d17e90f6c8722697e10bca1fa7495eaf27d5f09cb47123"
const MAX_LOOP_M: float = 0.03
const MAX_LOOP_DEG: float = 12.0
var checks: int = 0
var failures: Array[String] = []
var receipt: String = "user://motion-core-loop.json"

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST")!="1":
		printerr("CORE_LOOP_FAIL isolated-test environment required")
		quit(2)
		return
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--receipt="): receipt = argument.trim_prefix("--receipt=")
	_run.call_deferred()

func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("CORE_LOOP_FAIL ",label)
	return ok

func _sources() -> Dictionary:
	var result: Dictionary = {}
	for path: String in [SOURCE,"scripts/character_core/character_core.gd","scripts/character_core/locomotion_graph.gd",
		"scripts/character_core/foot_placement.gd","scripts/character_core/foot_alignment_modifier.gd",
		"scripts/character_core/meshy_core_adapter.gd","tests/motion_core_sources.gd","tests/motion_core_measurement.gd",
		"tests/motion_core_observer.gd","tests/motion_core_loops.gd","tests/motion_skin_measurement.gd","tests/motion_core_loop_test.gd"]:
		result[path] = FileAccess.get_sha256("res://"+path)
		_check(String(result[path]).length()==64,"actual source bytes available: "+path)
	return result

func _control(edge: Dictionary, displacement: Vector3, turn_degrees: float) -> Dictionary:
	var observer: RefCounted = Loops.new()
	for frame: int in range(4):
		var pose: Array[Transform3D] = []
		for encoded: Dictionary in edge.actual_rig_poses[frame]:
			var p: Array = encoded.position
			var q: Array = encoded.rotation
			pose.append(Transform3D(Basis(Quaternion(float(q[0]),float(q[1]),float(q[2]),float(q[3]))),Vector3(float(p[0]),float(p[1]),float(p[2]))))
		# Preserve actual native clocks and all unmodified bones. Apply a
		# disclosed persistent fault to only one bone on the two after poses.
		if frame>=2:
			pose[0].origin += displacement
			pose[0].basis = Basis(Vector3.UP,deg_to_rad(turn_degrees))*pose[0].basis
		observer.call("_sample_stream","actual_wrap_arithmetic_control",float(edge.positions_s[frame]),float(edge.length_s),pose)
		observer.set("_frame",frame+1)
	var result: Dictionary = observer.result()
	result["scope"] = "Fault-injected copies of four recorded native poses; measurement control, not a production engine observation"
	result["injected_translation_m"] = [displacement.x,displacement.y,displacement.z]
	result["injected_rotation_deg"] = turn_degrees
	result["method"] = "Unchanged production four-pose loop calculation, with explicitly disclosed arithmetic fault injection"
	return result

func _run() -> void:
	var before: Dictionary = _sources()
	_check(before[SOURCE]==SOURCE_SHA256,"exact original Gladiator LOD0")
	var measured: Dictionary = await Measurement.new().measure(self,SOURCE)
	_check((measured.get("errors",[]) as Array).is_empty(),"actual production fixture has no setup errors")
	var clips: Array = measured.get("clips",[])
	_check(clips.size()==9,"all nine production commands retained")
	var worst: Dictionary = {}
	for clip: Dictionary in clips:
		var name: String = String(clip.core_command)
		_check(bool(clip.finite) and (clip.errors as Array).is_empty(),name+" native producer remains finite and complete")
		var loops: Dictionary = clip.runtime_loop_measurement
		_check((loops.errors as Array).is_empty() and not (loops.observations as Array).is_empty(),name+" actual four-pose native wraps exist")
		_check(float(clip.metrics.max_loop_seam_m)<=MAX_LOOP_M,name+" actual loop seam <= 0.03 m")
		_check(float(clip.metrics.max_loop_seam_deg)<=MAX_LOOP_DEG,name+" actual loop seam <= 12 degrees")
		for edge: Dictionary in loops.observations:
			if worst.is_empty() or float(edge.max_loop_seam_m)>float(worst.max_loop_seam_m): worst = edge
	var controls: Array[Dictionary] = []
	if _check(not worst.is_empty(),"real wrap available for independently labelled fault controls"):
		var unchanged: Dictionary = _control(worst,Vector3.ZERO,0.0)
		_check(absf(float(unchanged.metrics.max_loop_seam_m)-float(worst.max_loop_seam_m))<0.000001,"unmodified actual poses reproduce the original recorded seam")
		controls.append(unchanged)
		for direction: float in [-1.0,1.0]:
			var shifted: Dictionary = _control(worst,Vector3.RIGHT*0.07*direction,0.0)
			_check((shifted.errors as Array).is_empty() and float(shifted.metrics.max_loop_seam_m)>MAX_LOOP_M,"injected real-scale seven-centimetre discontinuity rejected in either direction")
			controls.append(shifted)
		var rotated: Dictionary = _control(worst,Vector3.ZERO,20.0)
		_check((rotated.errors as Array).is_empty() and float(rotated.metrics.max_loop_seam_deg)>MAX_LOOP_DEG,"injected twenty-degree rotation discontinuity rejected")
		controls.append(rotated)
	var after: Dictionary = _sources()
	_check(before==after,"all original/runtime/recorder sources unchanged during execution")
	var file: FileAccess = FileAccess.open(receipt,FileAccess.WRITE)
	if file==null:
		printerr("CORE_LOOP_FAIL receipt cannot be written")
		quit(2)
		return
	file.store_string(JSON.stringify({"scope":"Selected original nine-command loop product regression; no full inventory or release approval",
		"engine":Engine.get_version_info(),"checks":checks,"failures":failures,"passed":failures.is_empty(),"product_accepted":false,
		"limits":{"max_loop_seam_m":MAX_LOOP_M,"max_loop_seam_deg":MAX_LOOP_DEG},"sources_sha256":before,
		"sources_after_sha256":after,"measurement":measured,"arithmetic_fault_controls":controls},"\t"))
	file.close()
	print("CORE_LOOP_RESULT checks=%d failures=%d report_sha256=%s" % [checks,failures.size(),FileAccess.get_sha256(receipt)])
	print("CORE_LOOP_PASS" if failures.is_empty() else "CORE_LOOP_FAIL")
	quit(0 if failures.is_empty() else 1)
