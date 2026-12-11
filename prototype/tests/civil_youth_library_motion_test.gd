extends SceneTree
## The civil youth plays clips of the motion library in the game's own figure
## script: reachable by cue, shown as the library holds them (hands, feet and
## head where the carried clip puts them), and over when the clip is over.
##
## Needs the private civil youth and the motion packs; a run without them
## fails, because nothing would be measured. Accepted only as
## `checks=20 failures=0 measured=6`. It compares the shown pose with the
## carried clip; it is no proof of ground contact and no device evidence.
const Person = preload("res://scripts/visuals/village_person.gd")
const Library = preload("res://scripts/visuals/meshy_motion_library.gd")
const CLIPS := ["left_jab_from_guard", "right_uppercut_from_guard", "simple_kick", "right_hand_sword_slash", "archery_shot", "wave_one_hand"]
const POINTS := ["Hand_L", "Hand_R", "Foot_L", "Foot_R", "Head"]
## Most a hand, foot or head may stand away from the carried clip.
const LIMIT_M := 0.004

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(passed: bool, text: String) -> void:
	checks += 1
	if not passed:
		failures.append(text)
		print("FAIL: " + text)


func _run() -> void:
	var measured := 0
	var actor := Person.new()
	root.add_child(actor)
	actor.set_process(false)
	actor.configure("player", "italia", 12)
	actor.configure_meshy_youth(true, "civil")
	if not actor.active_model_path.begins_with(Person.CIVIL_YOUTH_FILES) or not Library.has_clip(CLIPS[0]):
		_check(false, "The civil youth (private) and the motion packs are installed (without them nothing is measured, so this run is no pass)")
	else:
		_check(not Library.bridge(Person.CIVIL_YOUTH_LIBRARY).is_empty(), "The civil youth has a bridge to the motion library")
		var rig: Skeleton3D = actor._motion.skeleton
		var frame: Dictionary = Library._frame(rig)
		for clip: String in CLIPS:
			_check(actor.can_play(clip), "%s: the civil youth can play it" % clip)
			actor.cue(clip)
			_check(actor.clip == clip and actor.animator.current_animation == clip, "%s: a cue starts it" % clip)
			if not actor.animator.has_animation(clip):
				continue
			var animation: Animation = actor.animator.get_animation(clip)
			var tracks: Dictionary = Library._tracks(animation)
			var worst := 0.0
			for phase: float in [0.1, 0.3, 0.5, 0.7, 0.9]:
				actor.sample_pose(clip, phase)
				var expected: Array = Library._pose(frame, animation, tracks, phase * animation.length)
				var pelvis_shown := rig.get_bone_global_pose(rig.find_bone("Pelvis")).origin
				var pelvis_expected: Vector3 = (expected[int(frame.index.Pelvis)] as Transform3D).origin
				for point: String in POINTS:
					var shown := rig.get_bone_global_pose(rig.find_bone(point)).origin - pelvis_shown
					worst = maxf(worst, shown.distance_to((expected[int(frame.index[point])] as Transform3D).origin - pelvis_expected))
			measured += 1
			print("CIVIL_YOUTH_LIBRARY_ROW %s worst=%.1f mm" % [clip, worst * 1000.0])
			_check(worst <= LIMIT_M, "%s: shown as the library holds it (worst %.1f mm from the carried clip)" % [clip, worst * 1000.0])
		actor.cue(CLIPS[1])
		var length: float = actor.animator.get_animation(CLIPS[1]).length
		for step in int(ceilf((length + 0.6) * 60.0)):
			actor._process(1.0 / 60.0)
		_check(actor.clip == "idle", "After the clip the youth stands again (clip %s)" % actor.clip)
	actor.free()
	print("CIVIL_YOUTH_LIBRARY_RESULT checks=%d failures=%d measured=%d" % [checks, failures.size(), measured])
	print("CIVIL_YOUTH_LIBRARY_PASS" if failures.is_empty() else "CIVIL_YOUTH_LIBRARY_FAIL")
	quit(0 if failures.is_empty() else 1)
