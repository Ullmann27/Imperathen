extends SceneTree
## The named adults pace their own short routes on the actual school's floor,
## retaining their imported gait and leaving their hands free for dialogue.
const Scene := preload("res://scripts/world/capua_ludus_scene.gd")
const Story := preload("res://scripts/domain/capua_ludus.gd")
const SkinProbe := preload("res://tests/motion_skin_measurement.gd")
const DT := 1.0/60.0
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ",label)

func _run() -> void:
	var district := Scene.new()
	root.add_child(district)
	district.build("capua")
	district.set_physics_process(false)
	await physics_frame
	await physics_frame
	for id: String in ["rutilus","malchio"]:
		var figure := district.speaker_by_id(id)
		_check(is_instance_valid(figure), id + " actual rig is installed")
		if not is_instance_valid(figure):
			continue
		figure.set_process(false)
		var place := figure.get_parent() as CharacterBody3D
		var origin := place.position
		var observer := SkinProbe.new()
		observer.bind(figure.body)
		var measure := observer.sample()
		_check(observer.errors.is_empty() and absf(float(measure.get("lowest_sole_m", INF))) < .045,id + " original planted stand")
		# Begin the already-authored round, no change to position or clip.
		district._rounds[id].rest = 0.0
		var walked := 0.0
		var peak := 0.0
		var poses := 0
		var stance := INF
		var stored_phase := -1.0
		var phase_changed := false
		for tick in 130:
			await physics_frame
			var before := place.position
			district._physics_process(DT)
			figure._process(DT)
			walked += place.position.distance_to(before)
			peak = maxf(peak,figure.speed)
			if figure.clip == "march" and figure.animator.current_animation == "march" and tick%4 == 0:
				poses += 1
				if stored_phase >= 0.0 and absf(figure.phase-stored_phase) > .005:
					phase_changed = true
				stored_phase = figure.phase
				stance = minf(stance,float(observer.sample().get("lowest_sole_m",INF)))
		_check(walked >= .68 and walked <= 1.10 and peak > .70 and peak < 1.0,id + " moves along the real short home routine")
		_check(poses >= 5 and phase_changed and stance >= -.025,id + " actual walk pose advances without more than 25 mm of peak toe penetration")
		_check(absf(place.position.y-origin.y) < .002,id + " stays on the courtyard floor")
		figure.set_conversation_focus(true)
		district._rounds[id].rest = 0.0
		var spoken := place.position
		for tick in 30:
			district._physics_process(DT)
			figure._process(DT)
		_check(place.position.is_equal_approx(spoken),id + " stops the round when the player starts a conversation")
		print("CAPUA_ROUND ",id," travel_m=",walked," peak_m_s=",peak," sampled_march=",poses," min_sole_m=",stance," stride_m=",figure.locomotion_stride("march"))
		figure.set_conversation_focus(false)
	district.free()
	print("CAPUA_ROUNDS_RESULT checks=",checks," failures=",failures)
	quit(0 if failures == 0 else 1)
