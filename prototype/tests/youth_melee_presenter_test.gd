extends SceneTree
## Actual original youth presenters must bind and sample every measured move
## without changing the domain clock, fighter or damage. Compare real bones
## to a separately sampled original actor, not a string or mock presenter.
const Person := preload("res://scripts/visuals/village_person.gd")
const Presenter := preload("res://scripts/visuals/melee_presenter.gd")
const Core := preload("res://scripts/domain/melee/melee_core.gd")
const Tracks := preload("res://scripts/domain/melee/melee_tracks.gd")
var checks := 0
var failures: Array[String] = []
var records: Array[Dictionary] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)


func _actor(outfit: String) -> Person:
	var actor := Person.new()
	root.add_child(actor)
	actor.position.y = 0.9
	actor.configure("player", "italia", 12)
	_check(actor.configure_meshy_youth(true, outfit), "Original presenter rig is installed: " + outfit)
	actor.set_process(false)
	actor.set_physics_process(false)
	actor.set_ambient_gaze(false)
	return actor


func _run() -> void:
	for outfit: String in ["civil", "armoured"]:
		var kit := "youth_" + outfit
		var actor := _actor(outfit)
		var reference := _actor(outfit)
		var presenter := Presenter.new()
		var bound := presenter.bind_person(actor, kit, "player")
		_check(bound and presenter.pose.available, "Real melee presenter accepts the original " + kit)
		if not bound:
			actor.free()
			reference.free()
			continue
		var state := Core.new_state(71231)
		_check(Core.add_fighter(state, "player", kit).is_empty(), "The authoritative melee domain accepts the same rig family")
		for level in 4:
			actor._reload(level)
			reference._reload(level)
			var maximum := 0.0
			var samples := 0
			for move: String in Tracks.moves_of(kit):
				var timing := Tracks.timing(kit, move)
				actor.cancel_action()
				reference.cancel_action()
				var fighter: Dictionary = state.fighters.player
				fighter.action = "attack"
				fighter.move = move
				for frame: int in [0, int(timing.start), int(timing.peak), int(timing.end), int(timing.frames) - 1]:
					fighter.t = float(frame) / 60.0
					var before := JSON.stringify(state)
					presenter.apply(state)
					reference.sample_combat(move, float(fighter.t) / float(timing.duration))
					_check(JSON.stringify(state) == before, "Presenter never advances or mutates authoritative combat")
					_check(actor._combat_id == move, "Original move reaches VillagePerson rather than an armed pose adapter")
					var rig: Skeleton3D = actor._motion.skeleton
					var control: Skeleton3D = reference._motion.skeleton
					for bone in rig.get_bone_count():
						var a := rig.get_bone_global_pose(bone)
						var b := control.get_bone_global_pose(bone)
						maximum = maxf(maximum, a.origin.distance_to(b.origin))
						maximum = maxf(maximum, (a.basis.x - b.basis.x).length())
						maximum = maxf(maximum, (a.basis.y - b.basis.y).length())
						maximum = maxf(maximum, (a.basis.z - b.basis.z).length())
					samples += 1
			_check(samples == 60 and maximum < 0.0001, "All twelve original moves match the independently sampled rig at LOD%d: %.8f" % [level, maximum])
			_check(presenter.model == actor.body and presenter.pose.skeleton == actor._motion.skeleton, "LOD replacement rebinds the actual live original skeleton")
			records.append({"outfit": outfit, "lod": level, "samples": samples, "maximum_pose_difference": maximum})
		actor.free()
		reference.free()
	var report := {"checks": checks, "failures": failures, "measurements": records, "visual_quality_approved": false, "android_device_test": false}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			var file := FileAccess.open(arg.trim_prefix("--output="), FileAccess.WRITE)
			if file == null:
				_check(false, "Cannot write the native presenter receipt")
			else:
				file.store_string(JSON.stringify(report, "\t") + "\n")
	print("YOUTH_MELEE_PRESENTER_RESULT ", JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
