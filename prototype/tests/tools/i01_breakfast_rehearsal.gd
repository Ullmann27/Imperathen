extends SceneTree
## Private I-01 rehearsal using the shipped room, furniture, cups and film director.
## This test never configures the story cast or writes a save. Parent GLBs are local inputs.
const House := preload("res://scripts/world/village/architecture/valdora_house_family.gd")
const Kit := preload("res://scripts/world/village/interior_kit.gd")
const Props := preload("res://scripts/world/village/i01_props.gd")
const I01 := preload("res://scripts/story/i01_three_cups.gd")
const Director := preload("res://scripts/cinematic/opening_director.gd")
const Face := preload("res://scripts/audio/face_driver.gd")
const Voice := preload("res://scripts/audio/voice_lines.gd")
const SoleObserver := preload("res://tests/valdora_gait_sole_observer.gd")
const HandProbe := preload("res://tests/tools/i01_breakfast_hand_probe.gd")
const YOUTH := "res://assets/characters/hero_meshy_italia_civil_0.glb"
const SEAT_TOP := 0.455
const PARENTS := ["julia", "silvanus"]
const SIT_CLIPS := ["Breakfast_StandToSeat", "BreakfastSit", "Breakfast_Seated"]
const REACH_CLIPS := ["Breakfast_Reach", "BreakfastReach"]

class ActorView extends Node3D:
	var rig: Skeleton3D
	var motion: AnimationPlayer
	var seated_clip: String = ""
	var use_seated_head_reaction := false
	var _head_delta := Quaternion.IDENTITY
	var _head_gaze_yaw := 0.0
	func gaze_anchor() -> Vector3:
		var head := rig.find_bone("Head")
		return rig.to_global(rig.get_bone_global_pose(head).origin) + Vector3.UP * 0.10
	func sample_pose(clip: String, phase: float) -> void:
		if clip != "talk" or seated_clip.is_empty() or not is_finite(phase):
			return
		var talking := "Breakfast_Talk"
		if motion.has_animation(talking):
			motion.play(talking)
			motion.seek(motion.get_animation(talking).length * clampf(phase, 0.0, 1.0), true)
			motion.pause()
		elif use_seated_head_reaction:
			_sample_seated_head(phase)
	func _sample_seated_head(phase: float) -> void:
		var head := rig.find_bone("Head")
		if head < 0 or not motion.has_animation("Breakfast_Seated"):
			return
		var source := motion.get_animation("Breakfast_Seated")
		if source.length <= 0.0:
			return
		for track in source.get_track_count():
			if source.track_get_type(track) != Animation.TYPE_ROTATION_3D or not source.track_is_enabled(track):
				continue
			var path := source.track_get_path(track)
			if path.get_subname_count() == 0 or path.get_subname(path.get_subname_count() - 1) != "Head":
				continue
			var initial := source.rotation_track_interpolate(track, 0.0).normalized()
			var sampled := source.rotation_track_interpolate(track, clampf(phase, 0.0, 1.0) * source.length).normalized()
			if not initial.is_finite() or not sampled.is_finite():
				return
			var relative := (initial.inverse() * sampled).normalized()
			# Remove our previous additive layer. Preserve the seated pose and any
			# gaze already applied; do not sample the clip's hand or body tracks.
			var base := rig.get_bone_pose_rotation(head) * _head_delta.inverse()
			rig.set_bone_pose_rotation(head, (base * relative).normalized())
			_head_delta = relative
			return
	func aim_head_at(point: Vector3) -> float:
		var head := rig.find_bone("Head")
		var target := point - gaze_anchor()
		target.y = 0.0
		if head < 0 or target.length_squared() < .0001:
			return 0.0
		var forward := global_basis.z
		forward.y = 0.0
		var yaw := clampf(forward.normalized().signed_angle_to(target.normalized(), Vector3.UP), -.52, .52)
		var pose := rig.get_bone_global_pose(head)
		# Apply the change from the previous gaze; repeated samples must
		# not rotate the head beyond the intended limit or disturb its pose.
		var up := (rig.global_basis.inverse() * Vector3.UP).normalized()
		pose.basis = Basis(up, yaw - _head_gaze_yaw) * pose.basis
		rig.set_bone_global_pose(head, pose)
		_head_gaze_yaw = yaw
		return rad_to_deg(yaw)
	func reset_motion() -> void:
		_head_delta = Quaternion.IDENTITY
		_head_gaze_yaw = 0.0
		if not seated_clip.is_empty():
			rig.reset_bone_poses()
			motion.play(seated_clip)
			motion.seek(maxf(0.0, motion.get_animation(seated_clip).length - .001), true)
			motion.pause()

class FamilyStage extends Node3D:
	var figures: Dictionary = {}
	func get_cinematic_figure(id: String) -> Node3D:
		return figures.get(id) as Node3D
	func get_cinematic_anchor(id: String) -> Vector3:
		return to_global(Props.anchor(id))

var _count := 0
var _failures: Array[String] = []
var _rows: Dictionary = {}
var _args: Dictionary = {}
var _world := FamilyStage.new()
var _cups: Dictionary = {}
var _seats: Dictionary = {}

func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and "=" in arg:
			_args[arg.get_slice("=", 0).trim_prefix("--")] = arg.substr(arg.find("=") + 1)
	_run.call_deferred()

func _check(ok: bool, label: String) -> bool:
	_count += 1
	if not ok:
		_failures.append(label)
		printerr("I01_BREAKFAST_FAIL ", label)
	return ok

func _load_model(path: String, target: Node3D, at: Vector3 = Vector3.ZERO) -> Node3D:
	var scene := load(path) as PackedScene if not path.is_empty() and ResourceLoader.exists(path, "PackedScene") else null
	if scene == null:
		return null
	var result := scene.instantiate() as Node3D
	result.position = at
	target.add_child(result)
	return result

func _cast(id: String, path: String, at: Vector3, yaw: float) -> ActorView:
	var pin := str(_args.get(id + "-sha256", ""))
	if not _check(path.begins_with("res://") and path.ends_with(".glb") and not ".." in path and pin.length() == 64 and FileAccess.get_sha256(path) == pin,
		id + " candidate source bytes match the explicit GLB pin"):
		return null
	var actor := ActorView.new()
	actor.name = id.capitalize()
	actor.use_seated_head_reaction = id == "julia"
	# Match live VillagePerson's .90 m scene-graph anchor, without moving
	# imported skin relative to the authored floor or seat.
	actor.position = at + Vector3.UP * .90
	actor.rotation.y = yaw
	_world.add_child(actor)
	var gltf := GLTFDocument.new()
	var input := GLTFState.new()
	var model: Node3D
	# Private figures are not vendored and are not assumed to have an editor
	# cache. Parse their SHA-bound bytes with the same native glTF engine.
	if gltf.append_from_file(path, input) == OK:
		model = gltf.generate_scene(input, 30, false, false) as Node3D
	if not _check(model != null, id + " exact native GLB scene available"):
		actor.queue_free()
		return null
	model.name = "Model"
	model.position.y -= .90
	actor.add_child(model)
	_rows[id + "_asset_sha256"] = pin
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if not _check(rigs.size() == 1 and players.size() == 1, id + " one skin rig and one animation player"):
		actor.queue_free()
		return null
	actor.rig = rigs[0] as Skeleton3D
	actor.motion = players[0] as AnimationPlayer
	if not _check(actor.rig.find_bone("Head") >= 0, id + " native head binding"):
		actor.queue_free()
		return null
	_world.figures[id] = actor
	return actor

func _spot(id: String) -> Vector3:
	var at: Vector2 = I01.POINTS[id + "_table"]
	return Vector3(at.x, Props.FLOOR, at.y)

func _set_dressing() -> bool:
	var house_path := House.ASSET_DIR + House.variant_for("baker_home") + ".glb"
	if not _check(ResourceLoader.exists(house_path, "PackedScene"), "Exact Valdora family house imported"):
		return false
	var home := House.instantiate({"id":"baker_home", "tint":"eadcc2"}, "low")
	home.position = Vector3(Props.ROOM.x, 0.0, Props.ROOM.z)
	_world.add_child(home)
	House.build_collision(home)
	_check(home.find_child("Fixture_Table", true, false) != null, "Original table is part of the authored room")
	var camera := Camera3D.new()
	camera.name = "WorldCamera"
	camera.current = true
	camera.position = Props.ROOM + Vector3(1.0, 1.5, 1.85)
	_world.add_child(camera)
	var bread := _load_model("res://assets/operation_prima/table_bread.glb", _world, Props.world_point(Vector3(-1.15, 0.865, -0.40)))
	_check(bread != null, "Original breakfast bread imported")
	var jug := _load_model("res://assets/legio/water_pitcher.glb", _world, Props.world_point(Props.JUG_TABLE))
	_check(jug != null, "Original family jug at its existing table mark")
	for id in ["julia", "silvanus", "player"]:
		var cup := _load_model("res://assets/legio/cup_%s.glb" % id, _world, Props.world_point(Props.TABLE_SLOTS[id]))
		if _check(cup != null, "Original cup at unchanged table slot " + id):
			_cups[id] = cup
	Kit.ensure()
	if not _check(Kit.meshes.has("stool_three"), "Actual three-legged stool geometry available"):
		return false
	for id: String in PARENTS:
		var stool := MeshInstance3D.new()
		stool.name = "Seat" + id.capitalize()
		stool.mesh = Kit.meshes.stool_three
		stool.position = _spot(id)
		for i in stool.mesh.get_surface_count():
			var material := Kit.material_for(stool.mesh.surface_get_material(i))
			if material != null:
				stool.set_surface_override_material(i,material)
		_world.add_child(stool)
		_seats[id] = stool
		var mesh_top := stool.get_aabb().end.y
		_rows[id + "_stool_top_m"] = mesh_top
		_check(absf(mesh_top - SEAT_TOP) < .02, id + " seat actual top matches furniture contract")
	return true

func _first_clip(actor: ActorView, names: Array) -> String:
	for name: String in names:
		if actor.motion.has_animation(name):
			return name
	return ""

func _bone(actor: ActorView, name: String) -> Vector3:
	var idx := actor.rig.find_bone(name)
	return actor.rig.to_global(actor.rig.get_bone_global_pose(idx).origin) if idx >= 0 else Vector3.INF

func _measure_soles(id: String, actor: ActorView) -> void:
	var probe := SoleObserver.new()
	if not _check(probe.bind(actor.get_node("Model")), id + " weighted left and right soles bound"):
		return
	var heights: Array[float] = []
	for side in 2:
		var low := INF
		for sample: Dictionary in probe._feet[side]:
			var point := Vector3.ZERO
			for k in sample.bones.size():
				point += (actor.rig.get_bone_global_pose(sample.bones[k]) * Vector3(sample.local[k])) * float(sample.weights[k])
			low = minf(low, actor.rig.to_global(point).y - Props.FLOOR)
		heights.append(low)
		_check(is_finite(low) and absf(low) <= .02, id + " actual skinned sole sits within 2 cm of the family floor")
	_rows[id + "_sole_gap_m"] = heights

func _pose_candidate(id: String, actor: ActorView) -> bool:
	var clip := _first_clip(actor, SIT_CLIPS)
	if not _check(not clip.is_empty(), id + " has authored native sit/take-seat clip"):
		return false
	for bone: String in ["Pelvis", "Spine", "Head", "Hand_R", "Thigh_L", "Shin_L", "Foot_L", "Thigh_R", "Shin_R", "Foot_R"]:
		_check(actor.rig.find_bone(bone) >= 0, id + " canonical bone " + bone)
	actor.seated_clip = clip
	var duration := actor.motion.get_animation(clip).length
	actor.motion.play(clip)
	actor.motion.seek(maxf(0.0, duration - .001), true)
	actor.motion.pause()
	var hips := _bone(actor, "Pelvis")
	var seat := _seats[id] as Node3D
	# Private previews may bind an authored rest-offset to the same floor mark.
	# Only the stool moves along the seated rig, never the canonical actor point.
	var seat_offset := float(_args.get(id + "-seat-offset-z", "0.0"))
	if _check(is_finite(seat_offset) and absf(seat_offset) <= .18, id + " measured stool offset is local to story mark"):
		seat.global_position = _spot(id) + actor.global_basis.z * seat_offset
	var seat_origin := seat.global_position + Vector3.UP * SEAT_TOP
	var feet := [_bone(actor,"Foot_L"), _bone(actor,"Foot_R")]
	var horizontal := Vector2(hips.x - seat_origin.x, hips.z - seat_origin.z).length()
	var height := hips.y - seat_origin.y
	_rows[id + "_seat"] = {"clip":clip,"pelvis_above_stool_m":height,"horizontal_pelvis_gap_m":horizontal,"feet_above_room_floor_m":[feet[0].y - Props.FLOOR, feet[1].y - Props.FLOOR]}
	_check(hips.is_finite() and height >= .035 and height <= .22 and horizontal <= .17, id + " seated pelvis relative to actual stool")
	for foot: Vector3 in feet:
		_check(foot.is_finite() and foot.y >= Props.FLOOR - .01 and foot.y - Props.FLOOR < .20, id + " seated ankle is on room floor range")
	_measure_soles(id,actor)
	var reach := _first_clip(actor, REACH_CLIPS)
	var contact := INF
	var skin_contact := INF
	var max_contact_vertices := 0
	var longest_contact := 0
	var consecutive_contact := 0
	var probe := HandProbe.new()
	var use_rehearsal_reach := str(_args.get("reach-ik","0")) == "1"
	var solved := 0
	var min_exterior := INF
	if _cups.has(id) and (not reach.is_empty() or use_rehearsal_reach):
		var cup: Node3D = _cups[id]
		var samples := 32
		var probe_ready := probe.bind(actor.rig, actor.get_node("Model"), cup)
		_check(probe_ready, id + " actual right-hand mesh samples bound to cup")
		if probe_ready and use_rehearsal_reach:
			var seated_clearance := probe.exterior_clearance_m()
			_check(is_finite(seated_clearance) and seated_clearance >= .002,
				id + " known seated hand remains outside ceramic and mouth")
			_rows[id+"_seated_cup_clearance_m"] = seated_clearance if is_finite(seated_clearance) else null

		for i in samples + 1:
			var t := float(i) / float(samples)
			if use_rehearsal_reach:
				actor.reset_motion()
				var strength := clampf(float(_args.get("julia-reach-strength", "1.0")), .5, 1.0) if id == "julia" else 1.0
				var lean := clampf(float(_args.get("julia-lean", "13.0")), .0, 18.0) if id == "julia" else 0.0
				if probe_ready and probe.solve_right_reach(cup, smoothstep(.08,.38,t) * (1.0 - smoothstep(.67,.96,t)) * strength, lean):
					solved += 1
				else:
					actor.reset_motion()
			else:
				actor.motion.play(reach)
				actor.motion.seek(actor.motion.get_animation(reach).length * t, true)
			if use_rehearsal_reach and probe_ready:
				var clearance := probe.exterior_clearance_m()
				min_exterior = minf(min_exterior,clearance)
			var wrist := _bone(actor,"Hand_R")
			if wrist.is_finite():
				contact = minf(contact, wrist.distance_to(cup.global_position + Vector3.UP * .09))
			if probe_ready and wrist.distance_to(cup.global_position + Vector3.UP * .09) < .24:
				var sample := probe.measure()
				skin_contact = minf(skin_contact, float(sample.minimum_sample_distance_m))
				max_contact_vertices = maxi(max_contact_vertices, int(sample.near_vertices))
				consecutive_contact = consecutive_contact + 1 if int(sample.near_vertices) >= 3 else 0
				longest_contact = maxi(longest_contact, consecutive_contact)
			else:
				consecutive_contact = 0
		if probe_ready and use_rehearsal_reach and id == "silvanus" and reach == "Breakfast_Reach":
			# Interim safe partial reach demonstration, not a way to pass grasp.
			actor.motion.play(reach)
			actor.motion.advance(0.0)
			var safe_min := INF
			for i in range(151):
				actor.motion.seek(.38 * float(i) / 150.0, true)
				safe_min = minf(safe_min,probe.exterior_clearance_m())
			_rows["silvanus_partial_reach"] = {
				"authored_clip":reach,"clip_limit_s":.38,"samples":151,
				"minimum_outer_plane_clearance_m":safe_min if is_finite(safe_min) else null,
				"grasp_proved":false
			}
			_check(is_finite(safe_min) and safe_min >= .002, "Silvanus partial native reach keeps clear of the cup")
		actor.motion.play(clip)
		actor.motion.seek(maxf(0.0, duration - .001), true)
		actor.motion.pause()
	_rows[id + "_reach"] = {"clip":reach,"minimum_wrist_to_cup_centre_m":contact if is_finite(contact) else null, "minimum_surface_sample_distance_m":skin_contact if is_finite(skin_contact) else null, "peak_near_skin_vertices":max_contact_vertices,"consecutive_3_vertex_contact_samples":longest_contact,"finger_grasp_proved":false,"rehearsal_reach_ik":use_rehearsal_reach,"solved_samples":solved}
	_check(longest_contact >= 4, id + " sustained actual hand proximity against cup, not a wrist-only match")
	if use_rehearsal_reach:
		_rows[id+"_reach"]["minimum_outer_plane_clearance_m"] = min_exterior if is_finite(min_exterior) else null
		_rows[id+"_reach"]["sampled_exterior_separation_certified"] = is_finite(min_exterior) and min_exterior >= .002
		_check(bool(_rows[id+"_reach"]["sampled_exterior_separation_certified"]),
			id + " no certified exterior separation at every sampled pose; do not approve this cup contact")
	return true

func _julia_seated_reaction_contract(actor: ActorView) -> void:
	var rig := actor.rig
	var head := rig.find_bone("Head")
	var start := rig.get_bone_pose_rotation(head)
	var anchored: Dictionary = {}
	for bone: String in ["Pelvis", "Hand_R", "Foot_L", "Foot_R"]:
		var joint := rig.find_bone(bone)
		if joint >= 0:
			anchored[joint] = rig.get_bone_global_pose(joint)
	var peak := 0.0
	var max_anchor_error := 0.0
	for phase: float in [0.0, .25, .50, .75, .25, 1.0]:
		actor.sample_pose("talk", phase)
		peak = maxf(peak, rad_to_deg(start.angle_to(rig.get_bone_pose_rotation(head))))
		for joint: int in anchored:
			var before: Transform3D = anchored[joint]
			var after := rig.get_bone_global_pose(joint)
			max_anchor_error = maxf(max_anchor_error, before.origin.distance_to(after.origin))
			max_anchor_error = maxf(max_anchor_error, before.basis.get_rotation_quaternion().angle_to(after.basis.get_rotation_quaternion()))
	var seam := rad_to_deg(start.angle_to(rig.get_bone_pose_rotation(head)))
	_rows["julia_seated_reaction"] = {"peak_head_delta_deg":peak, "loop_closure_deg":seam, "max_anchor_error":max_anchor_error}
	_check(peak >= 1.0 and peak <= 8.15, "Julia rehearsal uses her bounded authored head reaction")
	_check(anchored.size() == 4 and max_anchor_error < .001, "Julia head reaction keeps hand, pelvis and both feet anchored")
	_check(seam < .1, "Julia head reaction returns to the seated pose without drift")
	actor.reset_motion()

func _silvanus_gaze_contract(actor: ActorView) -> void:
	var rig := actor.rig
	var head := rig.find_bone("Head")
	var initial := rig.get_bone_global_pose(head).basis.get_rotation_quaternion()
	var origin := actor.gaze_anchor()
	var forward := actor.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var target := origin + forward.rotated(Vector3.UP, deg_to_rad(20.0))
	var first_angle := actor.aim_head_at(target)
	var first := rig.get_bone_global_pose(head).basis.get_rotation_quaternion()
	for i in 8:
		actor.aim_head_at(target)
	var last := rig.get_bone_global_pose(head).basis.get_rotation_quaternion()
	actor.aim_head_at(origin + forward)
	var return_pose := rig.get_bone_global_pose(head).basis.get_rotation_quaternion()
	var drift := rad_to_deg(first.angle_to(last))
	var return_error := rad_to_deg(initial.angle_to(return_pose))
	_rows["silvanus_repeated_gaze"] = {"yaw_deg":first_angle,"drift_deg":drift,"return_error_deg":return_error}
	_check(absf(first_angle - 20.0) < .1 and rad_to_deg(initial.angle_to(first)) > 1.0,
		"Silvanus turns the original head toward a scene target")
	_check(drift < .1 and return_error < .1, "Silvanus repeated gaze does not accumulate or carry over")
	actor.reset_motion()

func _voice_contract(id: String, actor: ActorView, line_id: String) -> void:
	var face := Face.new()
	_world.add_child(face)
	face.set_process(false)
	face.blink_enabled = false
	var binding: Dictionary = face.bind(actor)
	var line := Voice.find_line_id(line_id)
	var stream := Voice.stream_for(line)
	var track := Voice.viseme_track(line)
	var own_recording := not line.is_empty() and str(line.get("speaker_id", "")) == id and stream != null and not track.is_empty()
	var max_jaw := 0.0
	var max_mouth := 0.0
	if own_recording and bool(binding.mouth_output_bound):
		face.set_track(track, Callable())
		var jaw := actor.rig.find_bone("Jaw")
		var jaw_rest := actor.rig.get_bone_pose_rotation(jaw) if jaw >= 0 else Quaternion.IDENTITY
		for step in 90:
			face.sample(stream.get_length() * float(step) / 90.0)
			face._apply()
			if jaw >= 0:
				max_jaw = maxf(max_jaw, jaw_rest.angle_to(actor.rig.get_bone_pose_rotation(jaw)))
			for part: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
				var mesh := part.mesh as ArrayMesh
				if mesh != null:
					for shape in mesh.get_blend_shape_count():
						if face._is_mouth_shape(str(mesh.get_blend_shape_name(shape))):
							max_mouth = maxf(max_mouth, part.get_blend_shape_value(shape))
		face.clear()
	_rows[id + "_voice"] = {"line_id":line_id,"exact_speaker_recording":own_recording,"mouth_output_bound":bool(binding.mouth_output_bound),"max_mouth_shape_weight":max_mouth,"max_jaw_delta_deg":rad_to_deg(max_jaw)}
	_check(own_recording, id + " verified real breakfast recording and native viseme data")
	_check(bool(binding.mouth_output_bound) and (max_mouth > .10 or max_jaw > .025), id + " exact line drives native jaw or mouth shapes")
	face.queue_free()

func _run() -> void:
	root.add_child(_world)
	var furnished := _set_dressing()
	if str(_args.get("scene-only", "0")) == "1" or not furnished:
		_finish("set_only")
		return
	for id: String in PARENTS:
		var yaw := atan2(Props.anchor("i01_table").x - _spot(id).x, Props.anchor("i01_table").z - _spot(id).z)
		var actor := _cast(id, str(_args.get(id,"")), _spot(id), yaw)
		if actor != null and _pose_candidate(id, actor):
			if id == "julia":
				_julia_seated_reaction_contract(actor)
			else:
				_silvanus_gaze_contract(actor)
			_voice_contract(id,actor,"I01_B_JULIA_FULL" if id == "julia" else "I01_B_SEXTUS")
	var boy := _cast("player", str(_args.get("youth", YOUTH)), Props.anchor("i01_player_table"), PI)
	if boy != null and boy.motion.has_animation("idle"):
		boy.motion.play("idle")
		boy.motion.seek(0.10, true)
		boy.motion.pause()
	if _world.figures.has("julia") and _world.figures.has("silvanus"):
		var director := Director.new()
		_world.add_child(director)
		if _check(director.setup(_world), "Original I-01 film director bound to rehearsal room"):
			await physics_frame
			var shot := str(_args.get("shot", "i01_table_wide"))
			if shot not in ["i01_table_wide", "i01_two_shot", "i01_cups_insert"]:
				shot = "i01_table_wide"
			director.begin_beat("", "i01_b_table")
			_check(director.play(shot, 7.2, false, 0.0), "Original breakfast shot sampled: " + shot)
			await process_frame
			for id: String in PARENTS:
				var participant := _world.figures[id] as ActorView
				_rows[id + "_head_in_frame"] = director.camera.is_position_in_frustum(participant.gaze_anchor())
			if boy != null:
				for id: String in PARENTS:
					var parent := _world.figures[id] as ActorView
					_rows[id + "_head_turn_deg"] = parent.aim_head_at(boy.gaze_anchor())
				_rows["boy_in_wide_camera"] = director.camera.is_position_in_frustum(boy.gaze_anchor())
				_check(bool(_rows.boy_in_wide_camera), "Youth head stays in the opening wide shot")
			else:
				_check(false, "Youth visibility and parental gaze require the verified civilian youth")
			if _args.has("frame") and DisplayServer.get_name() != "headless":
				if str(_args.get("frame-reach", "0")) == "1":
					for id: String in PARENTS:
						var parent := _world.figures[id] as ActorView
						var probe := HandProbe.new()
						parent.reset_motion()
						if probe.bind(parent.rig,parent.get_node("Model"),_cups[id]):
							probe.solve_right_reach(_cups[id],1.0,13.0 if id == "julia" else 0.0)
				await RenderingServer.frame_post_draw
				var picture := root.get_texture().get_image()
				_check(not picture.is_empty() and picture.save_png(str(_args.frame)) == OK, "Real Godot breakfast preview frame saved")
			director.finish()
	_finish("parent_rehearsal")

func _finish(scope: String) -> void:
	var receipt := {"scope":scope,"checks":_count,"failures":_failures,"observations":_rows,"campaign_approved":false,"finger_contact_approved":false,"device_approved":false}
	if _args.has("output"):
		var file := FileAccess.open(str(_args.output),FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(receipt,"\t") + "\n")
	print("I01_BREAKFAST_REHEARSAL ",JSON.stringify(receipt))
	quit(0 if _failures.is_empty() else 1)
