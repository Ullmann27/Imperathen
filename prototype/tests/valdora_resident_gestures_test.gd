extends SceneTree
## Original residents, real interaction UI and a fresh isolated childhood.
const Entry := preload("res://main.tscn")
const Person := preload("res://scripts/visuals/village_person.gd")
const Model := preload("res://scripts/domain/world_model.gd")
const Childhood := preload("res://scripts/story/village_childhood.gd")
const Life := preload("res://scripts/story/village_life.gd")
const Documents := preload("res://scripts/story/mission_documents.gd")
const I03Support := preload("res://tests/i03_support.gd")
const EXAMPLES := {
	"flavia": ["NPC_GreetWarm", 2.0833],
	"livia": ["NPC_ExplainMarket", 3.0833],
	"sextus": ["NPC_ForgeRest", 2.75],
	"aurelia": ["NPC_ListenConcern", 2.5833]
}
var game
var failures: Array[String] = []
var checks := 0
var result := {}
var report_path := ""
var capture_dir := ""
var cutaway: Camera3D


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--report="):
			report_path = argument.trim_prefix("--report=")
		if argument.begins_with("--capture-dir=") and DisplayServer.get_name() != "headless":
			capture_dir = argument.trim_prefix("--capture-dir=")
			DirAccess.make_dir_recursive_absolute(capture_dir)
			RenderingServer.render_loop_enabled = false
	_run.call_deferred()


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("RESIDENT_GESTURE_FAIL ", label)
	return ok


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _run() -> void:
	root.content_scale_size = Vector2i.ZERO
	if not capture_dir.is_empty():
		root.size = Vector2i(832, 468)
	game = Entry.instantiate()
	root.add_child(game)
	await _frames(4)
	game.set_process(false)
	game.set_physics_process(false)
	game.world.set_physics_process(false)
	game.ui._finish_intro()
	game._start_new_game()
	await _frames(4)
	game._opening_skip()
	game._opening_next()
	game._opening_skip()
	# I-01 VID-A v4 hands over by itself; the boy then takes the yard way.
	game._command("village_childhood_action", {"action_id":"i01_yard"})
	await _frames(4)
	if _check(game.screen == "playing" and game.model.data.player.age == 12, "Family opening releases the playable boy in Valdora"):
		_check(game.world._companion != game.world._player and game.world._figure == game.world._player.get_node("Figure"), "Separate companion and player boy")
		var warm: Person = game.world.population.actors.flavia.get_node("Figure")
		game.world.action_requested.emit("frontier_talk", {"npc_id":"flavia"})
		_check(game.screen == "playing" and warm.motion18_receipt().is_empty(), "Distant dialogue dispatch starts no gesture")
		if not capture_dir.is_empty():
			cutaway = Camera3D.new()
			root.add_child(cutaway)
			cutaway.fov = 36.0
			# A short review lens clips unseen terrain behind the speaking pair.
			cutaway.far = 18.0
			root.msaa_3d = Viewport.MSAA_DISABLED
		for id: String in EXAMPLES:
			if id == "aurelia" and not await _reach_healer():
				continue
			await _encounter(id)
			if game.screen != "playing":
				game._resume()
	var summary := {"checks":checks, "failures":failures, "gestures":result, "physics_hz":Engine.physics_ticks_per_second}
	if not report_path.is_empty():
		var file := FileAccess.open(report_path, FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify(summary,"  "))
			file.close()
		else:
			_check(false,"Writable native result path")
	print("VALDORA_RESIDENT_GESTURES ", JSON.stringify(summary))
	game.free()
	quit(0 if failures.is_empty() else 1)


func _encounter(id: String) -> void:
	var smith := id == "sextus"
	var story_resident := id in ["sextus", "aurelia"]
	var capture_this := is_instance_valid(cutaway) and id != "aurelia"
	var population = game.world.village_life_world if story_resident else game.world.population
	var actor: Node3D = population.actors[id]
	var figure := actor.get_node("Figure") as Person
	# Fixture placement precedes the normal proximity, selection and UI path.
	# Avoid teleporting a speaker, swapping a rig or setting a motion sample.
	var offset := Vector3(-0.85, 0, -0.65) if id == "flavia" else Vector3(0, 0, 1.15)
	var target := actor.global_position + offset + Vector3.UP
	game.world._player.global_position = target
	game.world._player.velocity = Vector3.ZERO
	game.model.set_player_position(target)
	game._refresh()
	await _frames(14)
	var resources_before: Dictionary = game.model.data.resources.duplicate(true)
	var was_working := figure.clip == "work"
	if smith:
		_check(was_working, "Sextus was working before the player interrupts")
	game.ui.action_requested.emit("interact", {})
	await _frames(2)
	var screen_id: String = game.village_npc if story_resident else game.frontier_npc
	if not _check(screen_id == id and game.screen == ("village_dialog" if story_resident else "frontier_dialog"), "Physical Interact selected " + id + " (screen=" + str(game.screen) + ", speaker=" + screen_id + ")"):
		return
	var before: Dictionary = game.model.data.duplicate(true)
	_check(game.model.data.resources == resources_before, id + " dialogue entry changes no currency, stock or goods")
	# Exercise the real dialogue camera transition and its near LOD selection.
	var distance_tier := figure.detail
	var distance_receipt := figure.motion18_receipt()
	game.world._update_camera(1.0)
	figure.refresh_lod(game.world._camera)
	await _frames(1)
	_check(figure.detail == 0, id + " binds the original near model")
	_check(float(figure.motion18_receipt().get("elapsed", -1.0)) >= float(distance_receipt.get("elapsed", 0.0)), id + " retains elapsed time as the dialogue camera approaches")
	var rig := figure.body.find_child("Skeleton3D", true, false) as Skeleton3D
	var clip_id: String = EXAMPLES[id][0]
	if not _check(is_instance_valid(rig) and figure.motion18_receipt().get("id","") == clip_id, "Gameplay trigger bound " + clip_id + " to " + figure.active_model_path):
		return
	var origin := actor.global_position
	var max_arm_delta := 0.0
	var max_root_drift := 0.0
	var max_bones := 0
	var max_weight := 0.0
	var no_leg_overrides := true
	var last_elapsed := 0.0
	var before_overlay: Array = []
	var after_overlay: Array = []
	var frame_files: Array[String] = []
	var duration: float = EXAMPLES[id][1]
	var completed_at := -1
	if capture_this:
		var face := (target - origin).slide(Vector3.UP).normalized()
		cutaway.global_position = origin + face * 3.5 + face.cross(Vector3.UP) * 1.8 + Vector3.UP * 1.62
		cutaway.look_at(origin + Vector3.UP * 1.02)
		cutaway.make_current()
		game.ui.hide()
	for frame in ceili((duration + 0.4) * 60):
		await process_frame
		var receipt := figure.motion18_receipt()
		if not receipt.is_empty():
			max_bones = maxi(max_bones, int(receipt.bones))
			max_weight = maxf(max_weight, float(receipt.weight))
			last_elapsed = float(receipt.elapsed)
			for bone in ["Arm_L","Arm_R","Forearm_L","Forearm_R"]:
				var index := rig.find_bone(bone)
				var upstream: Variant = figure._motion18._prior.get(index)
				if upstream is Quaternion:
					var current := rig.get_bone_pose_rotation(index)
					var diff := (upstream as Quaternion).angle_to(current)
					if diff > max_arm_delta:
						max_arm_delta = diff
						before_overlay = [bone, last_elapsed, upstream.x, upstream.y, upstream.z, upstream.w]
						after_overlay = [bone, last_elapsed, current.x, current.y, current.z, current.w]
			for bone in ["Pelvis","Thigh_L","Thigh_R","Foot_L","Foot_R"]:
				no_leg_overrides = no_leg_overrides and not figure._motion18._prior.has(rig.find_bone(bone))
		elif completed_at < 0:
			completed_at = frame
		max_root_drift = maxf(max_root_drift, actor.global_position.distance_to(origin))
		if frame == 33:
			if story_resident:
				game.world.focus_village_npc(id)
			else:
				game.world.focus_frontier_npc(id)
			_check(float(figure.motion18_receipt().get("elapsed",0.0)) >= last_elapsed - 0.001, "Same-speaker refresh preserves " + id + " playhead")
		if capture_this and frame % 6 == 0:
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			var name := "%s-%04d.png" % [id, frame]
			if image != null and image.save_png(capture_dir.path_join(name)) == OK:
				frame_files.append(name)
			else:
				_check(false, "Native framebuffer " + name)
			RenderingServer.render_loop_enabled = false
	_check(completed_at > 0 and last_elapsed > duration - 0.09 and figure.motion18_receipt().is_empty(), id + " finishes once in the open dialogue")
	_check(max_weight > 0.60 and max_bones == 8 and max_arm_delta > 0.02, id + " changes actual target-arm joint angles over its base pose")
	_check(max_root_drift < 0.001 and no_leg_overrides, id + " leaves root and feet to the game")
	_check(game.model.data == before, id + " animation creates no transaction, quest, XP or save mutation")
	result[id] = {"clip":clip_id,"model":figure.active_model_path,"model_sha256":FileAccess.get_sha256(figure.active_model_path),"peak_arm_delta_rad":max_arm_delta,
		"root_drift_m":max_root_drift,"upper_bones":max_bones,"weight":max_weight,"pre_dialogue_lod":distance_tier,"last_elapsed_s":last_elapsed,"first_done_frame":completed_at,
		"interact_position":[target.x,target.y,target.z],"upstream_at_peak":before_overlay,"rendered_at_peak":after_overlay,"frames":frame_files}
	if capture_this:
		game.world._camera.make_current()
		game.ui.show()
	game._resume()
	await _frames(18)
	if smith:
		_check(figure.clip == "work","Interrupted Sextus resumes his real work cycle on leaving dialogue")
	game.ui.action_requested.emit("interact", {})
	await _frames(26)
	var again := figure.motion18_receipt()
	_check(again.get("id","") == clip_id and float(again.get("weight",0.0)) > 0.55, id + " re-entry can start a fresh performance")
	if id == "aurelia":
		_check(not Documents.held(game.model.data).has("medicine_parcel"), "Listening to a concern has not awarded the medicine")
		var question: Button
		for candidate: Button in game.ui._screen.find_children("*","Button",true,false):
			if candidate.get_meta("village_command","") == "village_childhood_action" and candidate.get_meta("village_args",{}).get("action_id","") == "healer_request":
				question = candidate
				break
		if _check(is_instance_valid(question) and question.is_visible_in_tree() and not question.disabled, "Aurelia's real I-07 choice button is available"):
			question.pressed.emit()
		await _frames(16)
		_check(Childhood.current_step(game.model.data).get("id") == "deliver_medicine" and Documents.held(game.model.data).has("medicine_parcel"), "The player's explicit I-07 choice issues exactly its authored medicine parcel")
		_check(figure.motion18_receipt().is_empty(), "Aurelia releases her gesture when its mission step ends inside the open conversation")
	game._resume()
	await _frames(16)
	_check(figure.motion18_receipt().is_empty() and game.screen == "playing", id + " leaves the active gesture on returning to play")

# Prepare a reproducible campaign through ordinary WorldModel commands. The
# actor, interaction, dialogue choices and mission completion then run in Main.
func _reach_healer() -> bool:
	var ordinary: Node3D = game.world.village_life_world.actors.aurelia
	var spot := ordinary.global_position + Vector3(0, 1, 1.15)
	game.world._player.global_position = spot
	game.model.set_player_position(spot)
	game._refresh()
	game.ui.action_requested.emit("interact", {})
	await _frames(12)
	_check(game.screen == "village_dialog" and game.village_npc == "aurelia" and ordinary.get_node("Figure").motion18_receipt().is_empty(), "Aurelia has no illness gesture during an unrelated childhood greeting")
	game._resume()
	var campaign := Model.new()
	campaign.new_game("italia",true,true,false,true)
	for _attempt in Childhood.STEPS.size() + 40:
		var step := Childhood.view(campaign.data)
		var stage := str(step.get("stage",""))
		if stage == "healer_request":
			var saved: Dictionary = campaign.save_game(game.SAVE_PATH)
			if not _check(saved.get("ok",false), "Existing I-07 step saves through WorldModel"):
				return false
			game._show_menu()
			game.ui.action_requested.emit("continue",{})
			await _frames(4)
			return _check(game.screen == "playing" and Childhood.current_step(game.model.data).get("id") == stage, "Continue restores the actual sick-watchman question in I-07")
		if stage.begins_with("i03_"):
			if not _check(I03Support.play_stage(campaign).get("ok",false), "Existing I-03 route: "+stage):
				return false
			continue
		var point: Vector2 = step.point
		campaign.set_player_position(Vector3(point.x, 1, point.y))
		var npc: String = step.get("target_npc","")
		if not npc.is_empty() and not Life.relationship(campaign.data,npc).get("met",false):
			if not _check(campaign.execute("village_talk", {"npc_id":npc,"choice":"meet"}).get("ok",false), "Reach I-07 through meeting "+npc):
				return false
		var actions: Array = step.actions
		if not _check(not actions.is_empty(), "Available mission choice at "+stage):
			return false
		var option: Dictionary = actions[0]
		var action: Dictionary = campaign.execute("village_childhood_action", option.payload)
		if not _check(action.get("ok",false), "Authoritative mission progression "+stage+" "+str(action.get("message",""))):
			return false
		var seconds: float = float(Childhood.current_step(campaign.data).get("seconds", 0.0))
		if seconds > 0.0:
			campaign.advance(seconds)
	return _check(false, "I-07 reached within the authored campaign length")
