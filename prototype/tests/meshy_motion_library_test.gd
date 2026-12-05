extends SceneTree
## Library clips carried over to a figure, against Meshy's own result for the
## same motion on that figure. Both come from Meshy's animation service: the
## library clip was ordered on the donor rig, the figure's own clip on its own
## rig. Hands, feet and head are compared in the figure's skeleton space.
##
## Needs the private story figures and motion packs; a run without them
## fails, because nothing would be measured. Both sides stand on the floor
## the way the game shows them (ground_own and the figure's measured lifts).
## Headless measurement, no device evidence.
const Library = preload("res://scripts/visuals/meshy_motion_library.gd")
const MODEL := "res://assets/meshy/characters/%s_0.glb"
## Figure, and its own clips a later build step has not altered.
const FIGURES := {
	# Each of these limited hand rigs shares Meshy's same Idle 4 with the
	# donor. Compare independent frame samples across all 13.967 seconds.
	"story_terentia_r2": ["idle"], "story_philon": ["idle"],
	"story_rutilus": ["idle"], "story_malchio": ["idle"],
	"story_marcus": ["sit_down", "sit_idle", "stand_up"],
	"story_cassia": ["sit_down", "sit_idle", "stand_up", "wave", "talk2", "talk3", "agree", "listen", "idle2"],
	"story_decimus": ["sit_down", "sit_idle", "stand_up", "wave", "talk2", "talk3", "agree", "listen", "idle2"],
	"story_aurelia": ["sit_down", "wave", "talk3", "agree"],
	## Fighting moves Meshy animated on the drill master's own rig.
	"story_titus": ["own_sword_slash", "own_jab", "own_archery_shot"],
	## Town pool (04.12.2026): build_story_parent.py straightens the stand of
	## idle, talk and look on six of them, so those compare only their
	## untouched pick-up; the woman keeps all four as Meshy delivered them.
	"story_town_freedman": ["pick_up"], "story_town_servant": ["pick_up"],
	"story_town_farmer": ["pick_up"], "story_town_greying_man": ["pick_up"],
	"story_town_cloth_merchant": ["pick_up"], "story_town_townsman": ["pick_up"],
	"story_town_woman": ["idle", "talk", "look", "pick_up"],
	## The player boy of 05.12.2026: idle, look and wave are straightened by the
	## build, kneel and catch_breath stay as Meshy delivered them.
	"story_player_youth": ["kneel", "catch_breath"],
}
const SAME := {"idle": "idle_4", "sit_down": "stand_to_sit_transition_male", "sit_idle": "chair_sit_idle_male", "stand_up": "sit_to_stand_transition_male",
	"wave": "wave_one_hand", "talk2": "talk_passionately", "talk3": "talk_with_left_hand_on_hip", "agree": "agree_gesture",
	"listen": "listening_gesture", "idle2": "idle_4",
	"own_sword_slash": "right_hand_sword_slash", "own_jab": "left_jab_from_guard", "own_archery_shot": "archery_shot",
	"talk": "talk_with_hands_open", "look": "short_breathe_and_look_around", "pick_up": "male_bend_over_pick_up",
	"kneel": "kneel_on_one_knee_and_stand", "catch_breath": "catching_breath"}
const POINTS := ["Hand_L", "Hand_R", "Foot_L", "Foot_R", "Head"]
## Most a hand, foot or head may stand away from Meshy's own result. Measured
## on 03.12.2026 after each figure kept its own place of hips and ankles:
## 9 to 34 mm at worst, 3 to 18 mm on average per clip (before: 33 to 53 mm
## and 17 to 30 mm).
const LIMIT_M := 0.045
const MEAN_LIMIT_M := 0.025
const FOOT_LIMIT_M := 0.035
## Gestures in which Meshy's own results differ between bodies (it leans one
## figure further forward than another): the carried clip keeps the donor's
## posture. Measured up to 178 mm at a hand; the limit only guards against a
## broken pose.
const BODY_SPECIFIC := {"agree": 0.22, "talk3": 0.13}

var checks := 0
var failures: Array[String] = []
var rows: Array = []
var output := ""


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	_run.call_deferred()


func _check(passed: bool, text: String) -> void:
	checks += 1
	if not passed:
		failures.append(text)
		print("FAIL: " + text)


func _run() -> void:
	_check(not Library.catalog().is_empty(), "The motion catalog is installed")
	var measured := 0
	for asset: String in FIGURES:
		if not ResourceLoader.exists(MODEL % asset, "PackedScene"):
			_check(false, "%s is installed (private model; without it nothing is measured, so this run is no pass)" % asset)
			continue
		var scene: Node3D = (load(MODEL % asset) as PackedScene).instantiate()
		root.add_child(scene)
		var animator: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		var frame: Dictionary = Library._frame(skeleton)
		Library.ground_own(animator, skeleton, asset)
		for own_name: String in FIGURES[asset]:
			var key: String = SAME[own_name]
			if not animator.has_animation(own_name) or not Library.has_clip(key):
				_check(false, "%s %s: the figure's own clip and the library clip are both there" % [asset, own_name])
				continue
			_check(Library.ensure(animator, skeleton, asset, key), "%s takes the library clip %s" % [asset, key])
			if not animator.has_animation(key):
				continue
			var own := animator.get_animation(own_name)
			var carried := animator.get_animation(key)
			_check(absf(own.length - carried.length) < 0.12, "%s %s: same length as Meshy's own clip (%.2f s, %.2f s)" % [asset, own_name, carried.length, own.length])
			var own_tracks: Dictionary = Library._tracks(own)
			var carried_tracks: Dictionary = Library._tracks(carried)
			var worst := {}
			var sum := 0.0
			var count := 0
			var time := 0.0
			while time < minf(own.length, carried.length):
				var a: Array = Library._pose(frame, own, own_tracks, time)
				var b: Array = Library._pose(frame, carried, carried_tracks, time)
				for point: String in POINTS:
					var bone: int = int(frame.index[point])
					var apart := (a[bone] as Transform3D).origin.distance_to((b[bone] as Transform3D).origin)
					worst[point] = maxf(float(worst.get(point, 0.0)), apart)
					sum += apart
					count += 1
				time += 0.25
			var top := 0.0
			for point: String in worst:
				top = maxf(top, float(worst[point]))
			var mean := sum / maxf(float(count), 1.0)
			measured += 1
			rows.append({"figure": asset, "clip": own_name, "library": key, "worst_mm": snappedf(top * 1000.0, 0.1), "mean_mm": snappedf(mean * 1000.0, 0.1), "per_point_mm": worst.keys().map(func(point: String) -> String: return "%s %.0f" % [point, float(worst[point]) * 1000.0])})
			print("MESHY_MOTION_LIBRARY_ROW %s %s worst=%.1f mm mean=%.1f mm %s" % [asset, own_name, top * 1000.0, mean * 1000.0, str(rows[-1].per_point_mm)])
			var limit: float = float(BODY_SPECIFIC.get(own_name, LIMIT_M))
			_check(top <= limit, "%s %s: hands, feet and head within %.0f mm of Meshy's own result (worst %.1f mm)" % [asset, own_name, limit * 1000.0, top * 1000.0])
			_check(maxf(float(worst.Foot_L), float(worst.Foot_R)) <= FOOT_LIMIT_M, "%s %s: both feet within 35 mm (%.1f, %.1f mm)" % [asset, own_name, float(worst.Foot_L) * 1000.0, float(worst.Foot_R) * 1000.0])
			if not BODY_SPECIFIC.has(own_name):
				_check(mean <= MEAN_LIMIT_M, "%s %s: on average within %.0f mm (%.1f mm)" % [asset, own_name, MEAN_LIMIT_M * 1000.0, mean * 1000.0])
		scene.queue_free()
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		file.store_string(JSON.stringify({"schema": "imperathen.meshy-motion-library/v1", "android_device_test": false, "measured_clips": measured, "checks": checks, "failures": failures, "rows": rows}, " ") + "\n")
		file.close()
	print("MESHY_MOTION_LIBRARY_RESULT checks=%d failures=%d measured=%d" % [checks, failures.size(), measured])
	print("MESHY_MOTION_LIBRARY_PASS" if failures.is_empty() else "MESHY_MOTION_LIBRARY_FAIL")
	quit(0 if failures.is_empty() else 1)
