extends SceneTree
## Open through the original menu and run in a disposable XDG user directory.

var failures := 0
var checks := 0


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _frames() -> void:
	for i in 4:
		await process_frame


func _run() -> void:
	if "--profile-only" in OS.get_cmdline_user_args():
		_check(not ResourceLoader.exists("res://scripts/ui/historical_motion_preview.gd"), "rejected Caesar viewer is not a loadable resource")
		_test_concern(load("res://scripts/visuals/motion18_profile.gd"))
		print("MOTION18_PROFILE ", checks - failures, "/", checks)
		quit(1 if failures else 0)
		return
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	await _frames()
	game.ui.handle_back()
	await _frames()
	var before: Dictionary = game.model.data.duplicate(true)
	for button: Button in game.ui._screen.find_children("*", "Button", true, false):
		if button.text == "Extras":
			button.pressed.emit()
			break
	await _frames()
	var entry: Button
	for button: Button in game.ui._screen.find_children("*", "Button", true, false):
		if button.text == "Figuren":
			entry = button
	_check(entry != null, "original menu exposes Figuren")
	if entry:
		entry.pressed.emit()
	await _frames()
	var gallery: Control = game.ui._screen.find_child("FigureGallery", true, false)
	var section: OptionButton = gallery.find_child("PortraitCategory", true, false) if gallery else null
	_check(section != null, "Existing catalogue remains accessible without the rejected Caesar viewer")
	if section:
		for group in section.item_count:
			section.select(group)
			section.item_selected.emit(group)
			var picker: OptionButton = gallery.find_child("PortraitChoice", true, false)
			for index in picker.item_count:
				picker.select(index)
				picker.item_selected.emit(index)
				_check(gallery.current_id != "hist:caesar" and not gallery._title.text.contains("Caesar"), "No substitute Caesar is reachable in the normal catalogue")
				_check(_only_assigned_geometry(gallery), "Every native mesh belongs to the selected original: " + gallery.current_id)
	_check(gallery.find_child("HistoricalMotionPreview", true, false) == null, "No hidden or active native substitute viewer")
	_check(not ResourceLoader.exists("res://scripts/ui/historical_motion_preview.gd"), "Rejected figure viewer cannot be loaded")
	var registry: GDScript = load("res://scripts/visuals/motion18_profile.gd")
	if registry:
		_check(registry.select_clip("Brutus_RestrainedWalk", "hist:caesar").is_empty(), "Brutus walk cannot bind Caesar")
		_check(registry.select_clip("Brutus_Guilt", "hist:caesar").is_empty(), "Brutus guilt cannot bind Caesar")
		_check(registry.select_clip("Caesar_BetrayalShock", "hist:caesar").is_empty(), "unassigned shock isn't admitted")
		_check(registry.select_clip("Brutus_Guilt", "").is_empty(), "Brutus cannot bind a generic resident")
		_test_concern(registry)
		var gait: Dictionary = registry.select_clip("Caesar_ProudWalk", "hist:caesar")
		var guilt: Dictionary = registry.select_clip("Brutus_Guilt", "hist:brutus")
		var walk: Dictionary = registry.select_clip("Brutus_RestrainedWalk", "hist:brutus")
		_check(not gait.is_empty() and not walk.is_empty() and not guilt.is_empty(), "Historical movement source is retained without any actor cast")
		_check(registry.select_clip("Caesar_ProudWalk", "npc:adult").is_empty(), "The source Caesar profile cannot bind a generic civilian")
		if not gait.is_empty():
			var elbow: Quaternion = registry.rotation_at(gait, "Forearm_L", 0.61)
			_check(rad_to_deg(elbow.get_angle()) > 10.0, "Source Caesar stylistic motion remains measurable without rendering a figure")
			_check(registry.rotation_at(gait, "Forearm_L", 0.61 + float(gait.duration)).angle_to(elbow) < 0.002, "Source Caesar walk wraps smoothly")
		if not walk.is_empty() and not guilt.is_empty():
			var start: Quaternion = registry.rotation_at(guilt, "Head", 0.0)
			var marked: Quaternion = registry.rotation_at(guilt, "Head", 1.55)
			var walk_delta: Quaternion = registry.rotation_at(walk, "Shin_L", 0.62)
			print("MOTION18_BRUTUS head_deg=", rad_to_deg(start.angle_to(marked)), " walk_shin_deg=", rad_to_deg(walk_delta.get_angle()))
			_check(start.angle_to(marked) > 0.15 and walk_delta.get_angle() > 0.15, "native Brutus clip sampling preserves distinct authored movement")
			_check(registry.rotation_at(walk, "Shin_L", 0.62 + float(walk.duration)).angle_to(walk_delta) < 0.002, "walk wraps at source duration")
			_test_unskinned_target(registry)
	else:
		_check(false, "real rotation profile loader")
	_check(game.model.data == before and game.screen == "menu", "campaign and saved state untouched")
	print("MOTION18_GALLERY ", checks - failures, "/", checks)
	quit(1 if failures else 0)


# Bone-only QA target. It is not a character, not shown to players and not a
# substitute rig for Brutus. Test arbitrary rest roll without admitting a mesh.
func _test_unskinned_target(registry: GDScript) -> void:
	var skeleton := Skeleton3D.new()
	root.add_child(skeleton)
	skeleton.add_bone("Pelvis")
	for bone: String in registry.UPPER + registry.LEGS:
		var parent := skeleton.find_bone(registry.PARENTS[bone])
		skeleton.add_bone(bone)
		var joint := skeleton.find_bone(bone)
		skeleton.set_bone_parent(joint, parent)
		skeleton.set_bone_rest(joint, Transform3D(Basis(Vector3(0.31, 0.55, 0.77).normalized(), 0.31 * joint), Vector3(0, 0.2, 0)))
	var layer: RefCounted = registry.new()
	_check(not layer.bind(skeleton, "Brutus_Guilt", "hist:caesar"), "wrong identity cannot attach to any skeleton")
	_check(layer.bind(skeleton, "Brutus_Guilt", "hist:brutus") and layer.apply(1.55, 1.0) == 8, "Brutus guilt binds to canonical bone-only fixture")
	var head := skeleton.find_bone("Head")
	var before := skeleton.get_bone_pose_rotation(head)
	_check(before.get_angle() > 0.15, "guilt computes native articulated rotation")
	layer.restore()
	_check(skeleton.get_bone_pose_rotation(head).get_angle() < 0.002, "native bones restored")
	_check(layer.bind(skeleton, "Brutus_RestrainedWalk", "hist:brutus", false) and layer.apply(0.62, 1.0) == 14, "Brutus walk binds upper body and legs on fixture")
	_check(skeleton.get_bone_pose_rotation(skeleton.find_bone("Shin_L")).get_angle() > 0.15, "walk drives distinct joint motion")
	skeleton.queue_free()


func _test_concern(registry: GDScript) -> void:
	var profile: Dictionary = registry.select_clip("NPC_ListenConcern", "npc:adult")
	_check(not profile.is_empty(), "delivered listen-concern profile is readable for ordinary adults")
	_check(registry.select_clip("NPC_ListenConcern", "hist:brutus").is_empty(), "concern cannot bind a historical figure")
	if profile.is_empty():
		return
	_check(profile.mode == "once" and profile.frames == 63 and profile.rotation_model_deltas.size() == 8, "one-shot has 63 source keys and eight adult upper-body tracks")
	var head := Quaternion.IDENTITY
	var angle := 0.0
	for frame in int(profile.frames):
		head = registry.rotation_at(profile, "Head", float(frame) / 24.0)
		angle = maxf(angle, rad_to_deg(head.get_angle()))
	var ended: Quaternion = registry.rotation_at(profile, "Head", float(profile.duration) + 1.0)
	_check(angle > 4.0, "source concern has a distinct head movement")
	_check(absf(ended.dot(head)) > 0.999999, "one-shot stays on final authored pose without wrapping")
	print("MOTION18_NPC_CONCERN head_deg=", angle)


func _only_assigned_geometry(gallery: Control) -> bool:
	var view: Control = gallery._model_view
	var viewports := gallery.find_children("*", "SubViewport", true, false)
	if viewports.size() != 1 or viewports[0].get_parent() != view:
		return false
	var meshes := viewports[0].find_children("*", "MeshInstance3D", true, false)
	var expected := _expected_original(str(gallery.current_id))
	if expected.is_empty():
		return meshes.is_empty() and not is_instance_valid(view.model)
	if not ResourceLoader.exists(expected, "PackedScene"):
		return meshes.is_empty() and not is_instance_valid(view.model)
	if not is_instance_valid(view.model) or view.model.scene_file_path != expected or meshes.is_empty():
		return false
	for mesh: MeshInstance3D in meshes:
		if not view.model.is_ancestor_of(mesh) and view.model != mesh:
			return false
	return true


## The LOD0 file a gallery entry stands for, derived from the cast tables and
## not from the gallery: named residents, combat roles ("combat:"), children
## ("youth:") and Meshy items ("gear:"). Illustrations have none.
func _expected_original(id: String) -> String:
	var registry := preload("res://scripts/visuals/meshy_character_registry.gd")
	if id.begins_with("combat:"):
		var role := id.trim_prefix("combat:")
		return registry.PATH % [registry.COMBAT_CAST[role], 0] if registry.COMBAT_CAST.has(role) else ""
	if id.begins_with("youth:"):
		return registry.PATH % [id.trim_prefix("youth:"), 0]
	if id.begins_with("gear:"):
		return preload("res://scripts/visuals/meshy_equipment.gd").PATH % [id.trim_prefix("gear:"), 0]
	return registry.PATH % [registry.OWNER_STORY[id], 0] if registry.OWNER_STORY.has(id) else ""
