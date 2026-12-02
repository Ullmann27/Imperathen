extends SceneTree
## Uses the actual Main entry, screenplay, director, and filmed officer rigs.

const Entry := preload("res://main.tscn")
const Story := preload("res://scripts/story/opening_story.gd")
const MixerTeardown := preload("res://tests/audio_mixer_teardown.gd")
const BONES := ["Hand_L", "Hand_R", "Head", "Foot_L", "Foot_R"]

var failures: PackedStringArray


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	var game = Entry.instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.ui._finish_intro()
	game.ui.action_requested.emit("new_game", {})
	var state := JSON.stringify(game.model.data)
	game._begin_opening(Story.historical_prologue(), 2)
	_expect(game.opening_sequence.beats[game.opening_index].id == "i00_caesar", "Reached the original Caesar orders beat")
	_expect(game.opening_voice.is_active() and game.opening_voice.current.get("line_id") == "I-00.i00_caesar", "Only the existing verified Caesar recording plays")
	var director: Node = game.opening_director
	var stage: Node = director.get("_i00_stage")
	var caesar: Node3D = stage.speaker("caesar")
	var labienus: Node3D = stage.speaker("labienus")
	var original := caesar.global_transform
	var t := 1.02
	game._opening_process(t)
	var orders := _pose(caesar)
	if _present(orders):
		game._opening_process(0.0)
		_expect(_same(orders, _pose(caesar)), "The same cinematic timestamp may not accumulate a gesture")
		game._opening_set_paused(true)
		game._opening_process(1.0)
		_expect(_same(orders, _pose(caesar)), "Pause freezes the real gesturing skeleton")
		game._opening_set_paused(false)
		caesar.sample_pose("talk", fposmod(t / 1.7, 1.0))
		var neutral := _pose(caesar)
		var command_m := _hand_delta(orders, neutral, "Hand_R")
		print("I00_ACTING orders_right_m=", command_m)
		_expect(command_m > 0.075 and command_m < 0.40, "Caesar's command needs a bounded right-hand accent beyond the generic talk clip")
		_expect(_hand_delta(orders, neutral, "Hand_L") < 0.035, "The non-leading hand is not pulled in by the command")
		_expect(_feet_match(orders, neutral), "The command changes no foot placement")
	game._opening_next()
	_expect(game.opening_sequence.beats[game.opening_index].id == "i00_labienus", "Real sequence advances to Labienus")
	var beat_duration := maxf(float(game.opening_sequence.beats[game.opening_index].duration), float(game.opening_voice_duration))
	game._opening_process(beat_duration * 0.80)
	var waiting := _pose(caesar)
	_expect(director.shot_id == "caesar_orders" and labienus.clip == "talk" and caesar.clip == "idle", "The reverse shot keeps Labienus speaking and Caesar silently listening")
	var wall_time: float = stage.get("_legion_clock")
	caesar.sample_pose("idle", fposmod(wall_time * 0.5, 1.0))
	var seated_line := _pose(caesar)
	if _present(waiting) and _present(seated_line):
		var from: Transform3D = seated_line.Head
		var to: Transform3D = waiting.Head
		var listening_angle := from.basis.get_rotation_quaternion().angle_to(to.basis.get_rotation_quaternion())
		print("I00_ACTING listening_deg=", rad_to_deg(listening_angle))
		_expect(listening_angle > 0.065 and listening_angle < 0.22, "The listener gives a distinct, closed-mouth head response")
		_expect(_feet_match(waiting, seated_line), "The reaction changes no foot placement")
	game._opening_next()
	_expect(game.opening_sequence.beats[game.opening_index].id == "i00_departure", "Real sequence advances to the original Caesar departure line")
	_expect(game.opening_voice.is_active() and game.opening_voice.current.get("line_id") == "I-00.i00_departure", "Departure retains its own existing Caesar recording")
	game._opening_process(t)
	var departure := _pose(caesar)
	if _present(departure) and _present(orders):
		var departure_m := _hand_delta(departure, orders, "Hand_L")
		print("I00_ACTING departure_left_m=", departure_m)
		_expect(departure_m > 0.09 and departure_m < 0.40, "The departure cue uses a recognizably different left-hand sweep")
		_expect(_feet_match(departure, orders) and caesar.global_transform.is_equal_approx(original), "Root and feet stay with the authored shot")
	game._opening_process(maxf(float(game.opening_sequence.beats[game.opening_index].duration), float(game.opening_voice_duration)) * 0.5 - t)
	_expect(director.shot_id == "legions_depart" and caesar.clip == "talk", "The established Caesar line still owns the speaking pose in the departure wide shot")
	_expect(JSON.stringify(game.model.data) == state, "Playing or re-sampling the gestures changes no saved campaign data")
	game._show_menu()
	game.free()
	await process_frame
	await MixerTeardown.drain(self)
	for failure: String in failures:
		printerr("FAIL: ", failure)
	print("I00_COMMAND_ACTING_RESULT failures=", failures.size())
	quit(0 if failures.is_empty() else 1)


func _pose(figure: Node3D) -> Dictionary:
	var rig: Skeleton3D = figure._motion.skeleton
	var pose := {}
	if rig == null:
		return pose
	rig.force_update_all_bone_transforms()
	for bone: String in BONES:
		var index := rig.find_bone(bone)
		if index >= 0:
			pose[bone] = rig.get_bone_global_pose(index)
	return pose


func _present(pose: Dictionary) -> bool:
	var present := pose.size() == BONES.size()
	_expect(present, "The scene must provide both original officer-rig hands, head and feet")
	return present


func _same(a: Dictionary, b: Dictionary) -> bool:
	for key: String in BONES:
		if not Transform3D(a[key]).is_equal_approx(b[key]):
			return false
	return true


func _hand_delta(a: Dictionary, b: Dictionary, hand: String) -> float:
	return Vector3(Transform3D(a[hand]).origin).distance_to(Transform3D(b[hand]).origin)


func _feet_match(a: Dictionary, b: Dictionary) -> bool:
	return Transform3D(a.Foot_L).is_equal_approx(b.Foot_L) and Transform3D(a.Foot_R).is_equal_approx(b.Foot_R)


func _expect(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
