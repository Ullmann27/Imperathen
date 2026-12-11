extends SceneTree
## The player as the Meshy village boy walks and runs on his own Meshy clips
## through the real VillagePerson pipeline: clip choice, playback rate,
## crossfades and the world foot lock, on a flat floor under the player's
## 1.8 m capsule at a fixed 60 fps. Reference: the same file sampled at the
## figure's own clip and clip time, without any lock.
##
## Gate (05.12.2026, owner report "Gehen extrem schlecht"): while walking at
## 1.45 m/s (straight and on a 1.2 rad/s curve) and running at 3.8 m/s
##  - a sole the Meshy clip has on the ground travels at most 3.5 cm in the
##    world during one contact window (the project's planted-foot standard),
##  - the solved ankle stays within 8 cm of the Meshy clip's ankle,
##  - the pelvis is lowered by the lock at most 3 cm,
##  - no ankle jumps between two frames (a hitch at the loop, a lock
##    snapping), and every fast ankle step is one the Meshy clip makes itself.
## On the code before 05.12.2026 evening (lock timed for "right heel strike =
## phase 0", loops open) the walk measured 24.0 cm travel, 69.5 cm ankle off
## the clip, 16 cm pelvis, 62 fast steps none of them Meshy's; the curve
## 22.7 / 67.9 / 16 cm; the run 50.9 / 96.7 / 16 cm and 5 jumps. With the lock
## timed but the loops still open: 5 jumps walking, 8 running. Measures the
## Meshy clips only; no pose is made here. Needs the private boy figure:
## missing is a failure. Start, stop and gait changes are printed, not gated.
##
## --person-script=PATH runs the same gate on another VillagePerson script
## (used to show the gate fails on the earlier contact timing).

const MeshyCharacters := preload("res://scripts/visuals/meshy_character_registry.gd")
const PERSON := "res://scripts/visuals/village_person.gd"
const WALK_SPEED := 1.45
const RUN_SPEED := 3.8
const CURVE_TURN := 1.2
const PLANTED_TRAVEL_MAX_M := 0.035
const ANKLE_OFF_CLIP_MAX_M := 0.08
const PELVIS_DROP_MAX_M := 0.03
const CONTACT_BAND_M := 0.025

var checks := 0
var failures: Array[String] = []
var stage: Node3D
var person_script := PERSON


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--person-script="):
			person_script = arg.trim_prefix("--person-script=")
	_run.call_deferred()


func _check(passed: bool, text: String) -> void:
	checks += 1
	if not passed:
		failures.append(text)
		print("FAIL: " + text)


func _box(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	stage.add_child(body)


func _actor() -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.position = Vector3(0, 1.0, 0)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.8
	shape.shape = capsule
	body.add_child(shape)
	stage.add_child(body)
	var figure: Node3D = (load(person_script) as GDScript).new()
	figure.name = "Figure"
	body.add_child(figure)
	figure.configure("player", "italia", 12)
	figure._check_lod = 100000.0
	figure.configure_meshy_youth(true, "meshy")
	return body


func _support(body: CharacterBody3D) -> float:
	if not body.is_on_floor():
		return INF
	var space := body.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(body.global_position, body.global_position + Vector3.DOWN * 1.2, 1, [body.get_rid()])
	var hit := space.intersect_ray(query)
	return float(hit.position.y) if not hit.is_empty() else INF


func _bone(rig: Skeleton3D, name: String) -> Vector3:
	return rig.get_bone_global_pose(rig.find_bone(name)).origin


func _run() -> void:
	_check(MeshyCharacters.has_complete_set(MeshyCharacters.PLAYER_YOUTH), "The Meshy boy's four tiers are installed")
	if failures.is_empty():
		await _walk_and_run()
	print("MESHY_BOY_GAIT_RESULT checks=%d failures=%d" % [checks, failures.size()])
	print("MESHY_BOY_GAIT_PASS" if failures.is_empty() else "MESHY_BOY_GAIT_FAIL")
	quit(0 if failures.is_empty() else 1)


func _walk_and_run() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	_box(Vector3(0, -0.1, -60), Vector3(80, 0.2, 160))
	var body := _actor()
	var figure: Node = body.get_node("Figure")
	_check(figure.meshy_asset_id == MeshyCharacters.PLAYER_YOUTH and str(figure.active_model_path).begins_with(MeshyCharacters.family_prefix(MeshyCharacters.PLAYER_YOUTH)), "The player wears the Meshy boy")
	var ref := (load(figure.active_model_path) as PackedScene).instantiate() as Node3D
	stage.add_child(ref)
	ref.position = Vector3(30, 0, 0)
	var ref_anim := ref.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var ref_rig := ref.find_child("Skeleton3D", true, false) as Skeleton3D
	ref_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var rig: Skeleton3D = figure._motion.skeleton
	var reach := {}
	for side: String in ["L", "R"]:
		reach[side] = rig.get_bone_rest(rig.find_bone("Shin_" + side)).origin.length() + rig.get_bone_rest(rig.find_bone("Foot_" + side)).origin.length()
	# [speed, turn rad/s, frames, segment]; the body accelerates at 6 m/s2 and
	# brakes at 9 m/s2 like the player controller.
	var plan := [[0.0, 0.0, 30, "settle"], [WALK_SPEED, 0.0, 60, "start_walk"], [WALK_SPEED, 0.0, 240, "walk"], [WALK_SPEED, CURVE_TURN, 150, "walk_curve"],
		[0.0, 0.0, 60, "stop_walk"], [RUN_SPEED, 0.0, 90, "start_run"], [RUN_SPEED, 0.0, 180, "run"], [WALK_SPEED, 0.0, 90, "run_to_walk"], [0.0, 0.0, 60, "stop"]]
	var delta := 1.0 / 60.0
	var frames: Array = []
	var yaw := 0.0
	for step: Array in plan:
		var target_speed: float = step[0]
		var turn: float = step[1]
		for i in int(step[2]):
			yaw += turn * delta
			body.rotation.y = yaw
			var forward := Vector3.FORWARD.rotated(Vector3.UP, yaw)
			var planar := Vector3(body.velocity.x, 0, body.velocity.z)
			planar = planar.move_toward(forward * target_speed, (6.0 if target_speed > planar.length() else 9.0) * delta)
			if turn != 0.0:
				planar = forward * planar.length()
			body.velocity = Vector3(planar.x, -0.3 if body.is_on_floor() else body.velocity.y - 19.6 * delta, planar.z)
			body.move_and_slide()
			var real := body.get_real_velocity()
			figure.drive(Vector2(real.x, real.z).length(), turn)
			figure.youth_ground_floor_y = _support(body)
			await physics_frame
			await process_frame
			var rec := {"tag": step[3], "clip": figure.clip, "speed": Vector2(real.x, real.z).length()}
			for side: String in ["L", "R"]:
				rec["w" + side] = rig.global_transform * _bone(rig, "Foot_" + side)
				rec["s" + side] = _bone(rig, "Foot_" + side)
				rec["h" + side] = _bone(rig, "Thigh_" + side)
			rec["pel"] = _bone(rig, "Pelvis")
			var playing: String = figure.animator.current_animation
			if playing != "" and ref_anim.has_animation(playing):
				ref_anim.play(playing, 0.0)
				ref_anim.seek(figure.animator.current_animation_position, true)
				ref_anim.advance(0.0)
				for side: String in ["L", "R"]:
					rec["a" + side] = _bone(ref_rig, "Foot_" + side)
				rec["apel"] = _bone(ref_rig, "Pelvis")
			frames.append(rec)
	var result := _evaluate(frames, reach)
	stage.queue_free()
	await process_frame
	for tag: String in ["start_walk", "walk", "walk_curve", "stop_walk", "start_run", "run", "run_to_walk", "stop"]:
		if result.has(tag):
			print("MESHY_BOY_GAIT ", tag, " ", JSON.stringify(result[tag]))
	for gait: Array in [["walk", "march", WALK_SPEED], ["walk_curve", "march", WALK_SPEED], ["run", "run", RUN_SPEED]]:
		var m: Dictionary = result.get(gait[0], {})
		var label: String = gait[0]
		_check(int((m.get("clips", {}) as Dictionary).get(gait[1], 0)) == int(m.get("frames", -1)), "%s: the boy plays his own Meshy %s throughout" % [label, gait[1]])
		_check(int(m.get("contacts", 0)) >= 4, "%s: the Meshy clip's contact windows are measured (%d)" % [label, int(m.get("contacts", 0))])
		_check(float(m.get("planted_travel_max_m", INF)) <= PLANTED_TRAVEL_MAX_M, "%s: a planted sole travels at most %.3f m per contact (%.3f m)" % [label, PLANTED_TRAVEL_MAX_M, float(m.get("planted_travel_max_m", INF))])
		_check(float(m.get("ankle_off_clip_max_m", INF)) <= ANKLE_OFF_CLIP_MAX_M, "%s: the solved ankle stays within %.2f m of the Meshy clip (%.3f m)" % [label, ANKLE_OFF_CLIP_MAX_M, float(m.get("ankle_off_clip_max_m", INF))])
		_check(float(m.get("pelvis_drop_max_m", INF)) <= PELVIS_DROP_MAX_M, "%s: the lock lowers the pelvis at most %.2f m (%.3f m)" % [label, PELVIS_DROP_MAX_M, float(m.get("pelvis_drop_max_m", INF))])
		_check(int(m.get("ankle_jumps", -1)) == 0, "%s: no ankle jumps between two frames (%d, largest step %.3f m)" % [label, int(m.get("ankle_jumps", -1)), float(m.get("ankle_step_max_m", INF))])
		_check(int(m.get("fast_steps_beyond_clip", -1)) == 0, "%s: every fast ankle step is the Meshy clip's own (%d of %d faster than the clip)" % [label, int(m.get("fast_steps_beyond_clip", -1)), int(m.get("fast_steps", -1))])


func _evaluate(frames: Array, reach: Dictionary) -> Dictionary:
	var out := {}
	# Lowest ankle of the Meshy clip per gait and side: a sole within 2.5 cm
	# of it is on the ground (the rule of build_story_parent.ground_stride).
	var lowest := {}
	for r: Dictionary in frames:
		if r.has("aL") and r.clip in ["march", "run"]:
			for side: String in ["L", "R"]:
				var key: String = str(r.clip) + side
				lowest[key] = minf(float(lowest.get(key, INF)), float(Vector3(r["a" + side]).y))
	var tags := {}
	for r: Dictionary in frames:
		tags[r.tag] = true
	for tag: String in tags:
		var sel: Array = frames.filter(func(r: Dictionary) -> bool: return r.tag == tag)
		var m := {"frames": sel.size()}
		var clips := {}
		for r: Dictionary in sel:
			clips[r.clip] = int(clips.get(r.clip, 0)) + 1
		m.clips = clips
		var off_clip := 0.0
		var pelvis := 0.0
		var stretched := 0
		for r: Dictionary in sel:
			if r.has("aL"):
				for side: String in ["L", "R"]:
					off_clip = maxf(off_clip, Vector3(r["s" + side]).distance_to(r["a" + side]))
				pelvis = maxf(pelvis, float(r.apel.y) - float(r.pel.y))
			for side: String in ["L", "R"]:
				if Vector3(r["h" + side]).distance_to(r["s" + side]) >= float(reach[side]) * 0.995:
					stretched += 1
		m.ankle_off_clip_max_m = snappedf(off_clip, 0.001)
		m.pelvis_drop_max_m = snappedf(pelvis, 0.001)
		m.stretched_leg_frames = stretched
		# World travel of the solved ankle inside each contact window of the
		# Meshy clip (idle: both soles down).
		var travel: Array = []
		for side: String in ["L", "R"]:
			var run: Array = []
			var run_clip := ""
			for r: Dictionary in sel + [{}]:
				var on := false
				if not r.is_empty() and r.has("a" + side):
					if r.clip == "idle":
						on = true
					elif r.clip in ["march", "run"]:
						on = float(Vector3(r["a" + side]).y) <= float(lowest.get(str(r.clip) + side, -INF)) + CONTACT_BAND_M
				if on and (run.is_empty() or r.clip == run_clip):
					run.append(r["w" + side])
					run_clip = r.clip
				else:
					if run.size() >= 3:
						var a: Vector3 = run[0]
						var b: Vector3 = run[-1]
						travel.append(Vector2(b.x - a.x, b.z - a.z).length())
					run = [r["w" + side]] if on else []
					run_clip = r.clip if on else ""
		travel.sort()
		m.contacts = travel.size()
		m.planted_travel_median_m = snappedf(float(travel[travel.size() / 2]), 0.001) if not travel.is_empty() else -1.0
		m.planted_travel_max_m = snappedf(float(travel[-1]), 0.001) if not travel.is_empty() else INF
		# Frame-to-frame steps of the solved ankle in skeleton space. A fast
		# step is more than 2.5x the segment's median step and more than 3 cm.
		# A jump is a fast step that is also a single-frame discontinuity:
		# more than 1.5x the larger of its two neighbouring steps (a key
		# interval lost at the loop, a lock snapping). Meshy's own fastest
		# swing rises and falls over several frames (the boy's left foot:
		# 6.1 cm per frame, about 2.5x the median, on the clip itself), so
		# every fast step must also be Meshy's: at most 5 mm longer than the
		# clip's own ankle step in that frame (a dragged or whipped foot is not).
		var per_side := {}
		var clip_side := {}
		var steps: Array = []
		for side: String in ["L", "R"]:
			var seq: Array = []
			var own: Array = []
			for k in range(1, sel.size()):
				seq.append(Vector3(sel[k]["s" + side]).distance_to(sel[k - 1]["s" + side]))
				var has_clip: bool = sel[k].has("a" + side) and sel[k - 1].has("a" + side)
				own.append(Vector3(sel[k]["a" + side]).distance_to(sel[k - 1]["a" + side]) if has_clip else 0.0)
			per_side[side] = seq
			clip_side[side] = own
			steps.append_array(seq)
		steps.sort()
		var median := float(steps[steps.size() / 2]) if not steps.is_empty() else 0.0
		var jumps := 0
		var fast := 0
		var beyond_clip := 0
		for side: String in per_side:
			var seq: Array = per_side[side]
			for k in seq.size():
				var s: float = seq[k]
				if s <= median * 2.5 or s <= 0.03:
					continue
				fast += 1
				if s > float(clip_side[side][k]) + 0.005:
					beyond_clip += 1
				var before: float = seq[k - 1] if k > 0 else 0.0
				var after: float = seq[k + 1] if k + 1 < seq.size() else 0.0
				if s > 1.5 * maxf(before, after):
					jumps += 1
		m.ankle_step_median_m = snappedf(median, 0.0001)
		m.ankle_step_max_m = snappedf(float(steps[-1]) if not steps.is_empty() else 0.0, 0.0001)
		m.fast_steps = fast
		m.fast_steps_beyond_clip = beyond_clip
		m.ankle_jumps = jumps
		out[tag] = m
	return out
