extends SceneTree
## Negative clip-contract checks; synthetic names are not motion evidence.

const Policy = preload("res://tests/motion_clip_policy.gd")
var _checks: int = 0
var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)


func _run() -> void:
	var horse: PackedStringArray = ["idle", "walk", "trot", "canter"]
	var human: PackedStringArray = ["idle", "march"]
	var horse_path: String = Policy.HORSE_SOURCE
	var human_path: String = "assets/soldiers/heavy_near.glb"
	_check(Policy.validation_errors("animal", horse_path, horse).is_empty(), "Production horse gait names are accepted")
	_check(Policy.validation_errors("human", human_path, human).is_empty(), "Human idle/march requirements are retained")
	_check(not Policy.validation_errors("human", human_path, horse).is_empty(), "Horse walk cannot satisfy human march")
	_check(not Policy.validation_errors("animal", horse_path, human).is_empty(), "Human march cannot satisfy horse gaits")
	_check(not Policy.validation_errors("unknown", horse_path, horse).is_empty(), "Unknown profiles fail closed")
	_check(not Policy.validation_errors("animal", "assets/horse/unknown.glb", horse).is_empty(), "New animal sources require their own clip contract")
	for clip: String in horse:
		var incomplete: PackedStringArray = horse.duplicate()
		incomplete.remove_at(incomplete.find(clip))
		_check(Policy.validation_errors("animal", horse_path, incomplete).size() == 1, "Missing horse clip is rejected: " + clip)
		_check(Policy.loop_expected("animal", horse_path, clip), "Horse loop is sampled: " + clip)
		_check(Policy.must_move("animal", horse_path, clip), "Frozen horse clip is rejected: " + clip)
	_check(not Policy.loop_expected("animal", horse_path, "RESET"), "RESET is not a gait loop")
	_check(not Policy.must_move("animal", horse_path, "RESET"), "RESET is not required to move")
	for path: String in ["assets/characters/hero_meshy_italia_0.glb", "assets/characters/hero_meshy_italia_civil_0.glb"]:
		_check(not Policy.loop_expected("human", path, "block"), "Original youth guard stays one-shot: " + path)
		_check(Policy.must_move("human", path, "block"), "Youth guard still requires actual movement")
	_check(Policy.loop_expected("human", human_path, "block"), "Soldier guard retains loop seam test")
	_check(Policy.loop_expected("human", "assets/characters/hero_meshy_italia_civil_0.glb", "march"), "Youth gait remains a loop")
	for failure: String in _failures:
		push_error(failure)
	print("MOTION_CLIP_POLICY_%s checks=%d failures=%d" % ["PASS" if _failures.is_empty() else "FAIL", _checks, _failures.size()])
	quit(0 if _failures.is_empty() else 1)
