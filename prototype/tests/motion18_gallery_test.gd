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
		_test_concern(load("res://scripts/visuals/motion18_profile.gd"))
		print("MOTION18_PROFILE ", checks - failures, "/", checks)
		quit(1 if failures else 0)
		return
	if "--capture-gallery-only" in OS.get_cmdline_user_args():
		await _capture_gallery_only()
		return
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	await _frames()
	game.ui.handle_back()
	await _frames()
	var before: Dictionary = game.model.data.duplicate(true)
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
	var index := -1
	if section:
		for i in section.item_count:
			if section.get_item_text(i) == "Historische Bewegungsprobe":
				index = i
	_check(index >= 0, "native historical motion panel reachable from normal gallery")
	if index >= 0:
		section.select(index)
		section.item_selected.emit(index)
		await _frames()
		var preview: SubViewportContainer = gallery.find_child("HistoricalMotionPreview", true, false)
		_check(preview != null and preview.is_visible_in_tree() and preview.is_bound(), "live original Caesar placeholder rig")
		if is_instance_valid(preview) and preview.is_bound():
			var actor: Node3D = preview.actor
			_check(actor.active_model_path == "res://assets/characters/frontier_officer_0.glb", "exact I-00 model and LOD0")
			var rig: Skeleton3D = actor._motion.skeleton
			var identity := actor.global_transform
			preview.auto_animate = false
			preview.sample_at(0.61, false)
			var base_positions: Array[Vector3] = []
			var base_rotations: Array[Quaternion] = []
			var foot_positions := {}
			rig.force_update_all_bone_transforms()
			for bone in rig.get_bone_count():
				base_positions.append(rig.get_bone_pose_position(bone))
				base_rotations.append(rig.get_bone_pose_rotation(bone).normalized())
				if rig.get_bone_name(bone).begins_with("Foot"):
					foot_positions[bone] = rig.get_bone_global_pose(bone).origin
			preview.sample_at(0.61, true)
			_check(preview.applied_bones == 8, "eight authored upper-body tracks on the actual officer")
			rig.force_update_all_bone_transforms()
			var difference := 0.0
			var posed_rotations: Array[Quaternion] = []
			for bone in rig.get_bone_count():
				var q := rig.get_bone_pose_rotation(bone).normalized()
				posed_rotations.append(q)
				_check(rig.get_bone_pose_position(bone).is_equal_approx(base_positions[bone]), "no imported position for " + rig.get_bone_name(bone))
				var angle := rad_to_deg(q.angle_to(base_rotations[bone]))
				if foot_positions.has(bone):
					_check(angle < 0.12 and rig.get_bone_global_pose(bone).origin.distance_to(foot_positions[bone]) < 0.0001, "gallery retains native feet")
				difference = maxf(difference, angle)
			_check(difference >= 4.0, "native rig visibly varies from phase-matched baseline")
			preview.sample_at(0.61, true)
			for bone in rig.get_bone_count():
				var repeated := rig.get_bone_pose_rotation(bone).normalized()
				_check(absf(repeated.dot(posed_rotations[bone])) >= 0.999999, "no accumulating layer on resample " + rig.get_bone_name(bone))
			_check(actor.global_transform.is_equal_approx(identity), "scene actor has no root motion")
			print("MOTION18_CAESAR max_native_angle_delta_deg=", difference)
			var toggle: CheckButton = gallery.find_child("HistoricalMotionUseAuthored", true, false)
			toggle.set_pressed(false)
			_check(not preview.authored, "gallery can compare against the original gait")
			toggle.set_pressed(true)
			_check(preview.authored, "gallery can restore the authored gait layer")
			var output := OS.get_environment("IMPERATHEN_MOTION18_CAPTURE")
			if not output.is_empty():
				await _capture(preview, output)
		var registry: GDScript = load("res://scripts/visuals/motion18_profile.gd")
		if registry:
			_check(registry.select_clip("Brutus_RestrainedWalk", "hist:caesar").is_empty(), "Brutus walk cannot bind Caesar")
			_check(registry.select_clip("Brutus_Guilt", "hist:caesar").is_empty(), "Brutus guilt cannot bind Caesar")
			_check(registry.select_clip("Caesar_BetrayalShock", "hist:caesar").is_empty(), "unassigned shock isn't admitted")
			_test_concern(registry)
			_check(registry.select_clip("Brutus_Guilt", "").is_empty(), "Brutus cannot bind a generic resident")
			var guilt: Dictionary = registry.select_clip("Brutus_Guilt", "hist:brutus")
			var walk: Dictionary = registry.select_clip("Brutus_RestrainedWalk", "hist:brutus")
			_check(not walk.is_empty() and not guilt.is_empty(), "two separate usable Brutus profiles")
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


func _capture(preview: SubViewportContainer, output: String) -> void:
	var frames := int(OS.get_environment("IMPERATHEN_MOTION18_FRAMES"))
	for i in maxi(1, frames):
		var time := 0.61 if frames <= 1 else float(i) / 24.0
		for take in [false, true]:
			preview.sample_at(time, take)
			await RenderingServer.frame_post_draw
			var viewport: SubViewport = preview.get_child(0)
			var image := viewport.get_texture().get_image()
			var path := "%s/%s-%02d.png" % [output, "authored" if take else "baseline", i]
			_check(not image.is_empty() and image.save_png(path) == OK, "native viewport image " + path.get_file())


# Graphic-only mode avoids initializing inactive campaign terrain and uses
# the identical gallery UI, node hierarchy and compare sampler under Xvfb.
func _capture_gallery_only() -> void:
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(960, 540)
	var gallery: Control = load("res://scripts/ui/figure_gallery.gd").new()
	root.add_child(gallery)
	await _frames()
	var section: OptionButton = gallery.find_child("PortraitCategory", true, false)
	section.item_selected.emit(2)
	await _frames()
	var preview: SubViewportContainer = gallery.find_child("HistoricalMotionPreview", true, false)
	_check(is_instance_valid(preview) and preview.is_bound(), "native graphic Caesar rig")
	var output := OS.get_environment("IMPERATHEN_MOTION18_CAPTURE")
	if failures == 0 and not output.is_empty():
		preview.auto_animate = false
		await _capture(preview, output)
	print("MOTION18_GALLERY_CAPTURE ", checks - failures, "/", checks)
	quit(1 if failures or output.is_empty() else 0)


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
