extends RefCounted
## Actual recovered CharacterCore fixtures, driven solely by the public API.
const Sources = preload("res://tests/motion_core_sources.gd")
const Observer = preload("res://tests/motion_core_observer.gd")
const SkinMeasurement = preload("res://tests/motion_skin_measurement.gd")
const DT := 1.0/60.0


func _advance(tree: SceneTree, actor: CharacterCore, observer: RefCounted = null, skin: RefCounted = null) -> bool:
	await tree.physics_frame
	if not actor.advance_external_tick(DT):
		return false
	var rig := actor.get_character_skeleton()
	# advance() defers native modifiers. Read at the final-pose signal, while
	# the modified pose is still live, exactly as FootPlacement does itself.
	await rig.skeleton_updated
	if observer != null:
		observer.sample(actor,skin)
	return actor.is_character_ready()


func _local_pose(actor: CharacterCore) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	var rig := actor.get_character_skeleton()
	if rig != null:
		for bone in rig.get_bone_count():
			result.append(rig.get_bone_global_pose(bone))
	return result


func measure(tree: SceneTree, path: String) -> Dictionary:
	var result := {"clips":[],"observations":[],"lod_poses":[],"bones":0,"errors":[],"source_binding":{}}
	var actor := Sources.instantiate(path)
	if actor == null:
		result.errors.append("Existing CharacterCore adapter rejected source: " + path)
		return result
	var stage := Node3D.new()
	tree.root.add_child(stage)
	Sources.add_floor(stage)
	actor.position.y = .05
	stage.add_child(actor)
	actor.set_physics_process(false)
	if not actor.is_character_ready() or String(actor.get_meta("meshy_core_path","")) != "res://"+path:
		result.errors.append("Exact imported CharacterCore did not bind: " + path)
		stage.free()
		return result
	var model := actor.get_node("RigRoot/OriginalRig") as Node3D
	if model == null or model.scene_file_path != "res://"+path:
		result.errors.append("CharacterCore contains a different original model: " + path)
		stage.free()
		return result
	var rig := actor.get_character_skeleton()
	result.bones = rig.get_bone_count()
	result.source_binding = {"loaded_source":model.scene_file_path,"adapter":Sources.FACTORY_PATH,
		"runtime_script":actor.get_script().resource_path,
		"source_sha256":FileAccess.get_sha256("res://"+path),"lod":actor.get_meta("meshy_core_lod"),
		"native_graph":actor.get_animation_tree().active,"upper_filter_tracks":actor.get_upper_filter_paths().size()}
	var skin := SkinMeasurement.new()
	skin.bind(model)
	result.errors.append_array(skin.errors)
	var previous: Array[Transform3D] = []
	var earlier: Array[Transform3D] = []
	var frame_history: Vector2i = Vector2i(-1,-1)
	for warmup in 90:
		if not await _advance(tree,actor):
			result.errors.append("CharacterCore rejected its external physics clock")
			stage.free()
			return result
		earlier = previous
		previous = _local_pose(actor)
		frame_history = Vector2i(frame_history.y,Engine.get_physics_frames())
	var commands := [
		{"name":"idle","scenario":"idle_talk"},
		{"name":"talk","scenario":"idle_talk"},
		{"name":"march","scenario":"walk_run_stop"},
		{"name":"run","scenario":"walk_run_stop"},
		{"name":"stop","scenario":"walk_run_stop"},
		{"name":"work","scenario":"work_interact"},
		{"name":"block","scenario":"attack_guard_reaction"},
		{"name":"attack","scenario":"attack_guard_reaction"},
		{"name":"hit","scenario":"attack_guard_reaction"}]
	var previous_root := actor.global_transform
	var previous_contacts := {}
	for command: Dictionary in commands:
		var name: String = command.name
		if not Sources.command(actor,name):
			result.errors.append("CharacterCore rejected actual command: " + name)
			continue
		var observer := Observer.new()
		observer.seed_previous(previous,previous_root,previous_contacts,earlier,frame_history)
		# Cover at least two seconds and finish every observed graph wrap.
		# Missing real wrap data remains an explicit error after this bound.
		for frame in 183:
			if not await _advance(tree,actor,observer,skin):
				observer.errors.append("CharacterCore lost its native runtime during " + name)
				break
			if observer.count>=121 and observer.loops.complete():
				break
		previous = observer.last_pose()
		earlier = observer.previous_pose()
		frame_history = observer.pose_frame_history()
		previous_root = actor.global_transform
		previous_contacts = observer.contact_anchors()
		var clip := observer.result("core:"+name)
		clip["core_command"] = name
		clip["upper_body_only"] = name in ["talk","work","block","attack","hit"]
		result.clips.append(clip)
		for scenario: String in [String(command.scenario),"contact_and_weight","skin_deformation"]:
			var metrics: Dictionary = clip.surface_metrics.duplicate() if scenario != "skin_deformation" else {"skin_edge_violations":clip.surface_metrics.skin_edge_violations}
			if scenario == String(command.scenario):
				metrics.merge(clip.transition_metrics)
			result.observations.append({"scenario":scenario,"count":clip.sample_count,"finite":clip.finite,"metrics":metrics})
		if name in ["idle","march","run","block"]:
			result.lod_poses.append_array(observer.world_poses.slice(0,121))
	await tree.process_frame
	stage.free()
	return result
