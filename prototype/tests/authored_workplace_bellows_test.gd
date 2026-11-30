extends SceneTree
## Focused native proof of the placed original R4 bellows projection.
## Real imported scenes are required; this is not a full-world/render/device gate.

const Workplaces = preload("res://scripts/world/village/authored_workplaces.gd")
const Catalog = preload("res://scripts/world/village/authored_workplace_catalog.gd")
var _checks: int = 0
var _failures: Array[String] = []
var _metrics: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures.append(message)
		printerr("AUTHORED_WORKPLACE_BELLOWS_FAIL ", message)
	return condition


func _run() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("Live bellows acceptance requires IMPERATHEN_ISOLATED_TEST=1")
		quit(2)
		return
	if not _check(Catalog.site("valdora_fabrica_01").get("source_sha256", "") == Workplaces.FABRICA_R4_SHA256, "Actual R4 catalog is required"):
		_finish()
		return
	var world: Node3D = Node3D.new()
	root.add_child(world)
	var workplaces: Workplaces = Workplaces.new()
	world.add_child(workplaces)
	if not _check(workplaces.build(), "Actual baked workplace scenes build with the live projection"):
		world.free()
		_finish()
		return
	var fabrica: Node3D = workplaces.site_node("valdora_fabrica_01")
	var original: Node3D = fabrica.get_node("OriginalVisuals").find_child(Workplaces.BELLOWS_ROOT, true, false) as Node3D
	var live: Node3D = fabrica.get_node_or_null("AnimatedBellows") as Node3D
	if not _check(original != null and live != null and fabrica.get_meta("bellows_status", "") == "animated_r4", "One visible replacement is attached to the actual Fabrica"):
		world.free()
		_finish()
		return
	var source_root: Node3D = live.find_child(Workplaces.BELLOWS_ROOT, true, false) as Node3D
	var players: Array[Node] = live.find_children("*", "AnimationPlayer", true, false)
	if not _check(source_root != null and players.size() == 1, "Original hierarchy and single animation owner remain present"):
		world.free()
		_finish()
		return
	var player: AnimationPlayer = players[0] as AnimationPlayer
	if not _check(player.has_animation(Workplaces.BELLOWS_CLIP), "The actual imported pump clip is available"):
		world.free()
		_finish()
		return
	var clip: Animation = player.get_animation(Workplaces.BELLOWS_CLIP)
	var loop_before: int = clip.loop_mode
	var root_before: Transform3D = source_root.global_transform
	var original_transforms: Dictionary = {}
	var visible_meshes: int = 0
	for child: Node in fabrica.get_node("OriginalVisuals").find_children("*", "MeshInstance3D", true, false):
		original_transforms[child.get_path()] = (child as Node3D).transform
	for child: Node in fabrica.find_children("*", "MeshInstance3D", true, false):
		if (child as MeshInstance3D).is_visible_in_tree():
			visible_meshes += 1
	_check(not original.visible and source_root.is_visible_in_tree(), "Only the matching original bellows subtree is hidden")
	_check(visible_meshes == int(Catalog.site("valdora_fabrica_01")["meshes"]), "No duplicate visible bellows geometry or missing building mesh")
	_check(source_root.global_transform.is_equal_approx(original.global_transform), "Original embedded and animated roots share the exact placed transform")
	_check(live.find_children("*", "CollisionObject3D", true, false).is_empty(), "Animated projection adds no physics bodies or areas")
	_check(player.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL, "Only the workplace presentation advances the original player")
	var collision: CollisionShape3D = fabrica.get_node("BuildingCollision/CollisionShape3D") as CollisionShape3D
	var shape_before: ConcavePolygonShape3D = collision.shape as ConcavePolygonShape3D
	var faces_before: PackedVector3Array = shape_before.get_faces()
	var body_before: StaticBody3D = collision.get_parent() as StaticBody3D
	var body_id: int = body_before.get_instance_id()
	var body_transform: Transform3D = body_before.global_transform
	var layer_before: int = body_before.collision_layer
	var mask_before: int = body_before.collision_mask
	await _check_activation(world, workplaces, player)
	_check_cycles(workplaces, source_root, player, root_before)
	_check(clip.loop_mode == loop_before, "Original shared animation resource is not rewritten")
	_check(collision.shape == shape_before and shape_before.get_faces() == faces_before, "Every original static collision vertex and resource remains unchanged")
	_check(body_before.get_instance_id() == body_id and body_before.global_transform == body_transform and body_before.collision_layer == layer_before and body_before.collision_mask == mask_before, "Body identity, transform and collision authority remain unchanged")
	_check(fabrica.find_children("*", "StaticBody3D", true, false).size() == 1, "The placed Fabrica retains exactly its existing collision body")
	for path: NodePath in original_transforms:
		_check((root.get_node(path) as Node3D).transform == original_transforms[path], "Original source transform retained: " + String(path))
	_check_collision_provenance(fabrica, faces_before)
	var site_id: int = fabrica.get_instance_id()
	var live_id: int = live.get_instance_id()
	_check(workplaces.build() and workplaces.site_node("valdora_fabrica_01").get_instance_id() == site_id and fabrica.get_node("AnimatedBellows").get_instance_id() == live_id, "Repeated build retains the same site and animated instance")
	_check_negative_fixtures()
	var live_weak: WeakRef = weakref(live)
	var player_weak: WeakRef = weakref(player)
	var workplaces_weak: WeakRef = weakref(workplaces)
	workplaces.set_active(false)
	world.free()
	await process_frame
	_check(live_weak.get_ref() == null and player_weak.get_ref() == null and workplaces_weak.get_ref() == null, "Scene teardown frees the original animation owner and replacement")
	_finish()


func _check_activation(world: Node3D, workplaces: Workplaces, player: AnimationPlayer) -> void:
	workplaces.set_active(false)
	var before: float = player.current_animation_position
	await create_timer(0.08).timeout
	_check(is_equal_approx(player.current_animation_position, before), "Inactive regional presentation does not advance")
	workplaces.set_active(true)
	await create_timer(0.18).timeout
	_check(absf(player.current_animation_position - before) > 0.02, "Actual SceneTree processing advances the placed original animation")
	workplaces.set_active(false)
	before = player.current_animation_position
	await create_timer(0.08).timeout
	_check(is_equal_approx(player.current_animation_position, before), "Deactivation preserves the exact current pose")
	workplaces.set_active(true)
	world.hide()
	before = player.current_animation_position
	await create_timer(0.08).timeout
	_check(is_equal_approx(player.current_animation_position, before), "A hidden regional subtree does not animate")
	world.show()
	await create_timer(0.08).timeout
	_check(absf(player.current_animation_position - before) > 0.01, "Showing the region resumes the same animation owner")
	paused = true
	before = player.current_animation_position
	await create_timer(0.08, true).timeout
	_check(is_equal_approx(player.current_animation_position, before), "SceneTree pause suspends the projection")
	paused = false
	workplaces.set_active(false)


func _check_cycles(workplaces: Workplaces, source_root: Node3D, player: AnimationPlayer, root_before: Transform3D) -> void:
	var grips: Array[Node3D] = []
	var hinges: Array[Node3D] = []
	var leathers: Array[MeshInstance3D] = []
	var grip_rest: Array[Transform3D] = []
	for index: int in range(2):
		var grip_name: String = "Handle_Grip" if index == 0 else "Secondary_Grip"
		var grip: Node3D = source_root.find_child(grip_name, true, false) as Node3D
		var hinge: Node3D = source_root.find_child("fabrica01_bellows_%d_hinge" % index, true, false) as Node3D
		var leather: MeshInstance3D = source_root.find_child("fabrica01_bellows_%d_leather" % index, true, false) as MeshInstance3D
		if not _check(grip != null and hinge != null and leather != null and leather.get_blend_shape_count() == 1, "Actual moving grip, hinge and leather exist for chamber " + str(index)):
			return
		grips.append(grip)
		hinges.append(hinge)
		leathers.append(leather)
		grip_rest.append(grip.transform)
	var profiles: Dictionary = {}
	for profile: String in ["low", "balanced", "high", "very_high"]:
		workplaces.set_quality(profile)
		workplaces.set_active(true)
		# Deterministic sampling still drives the actual placed native player.
		# The timer checks above independently prove real SceneTree activation.
		workplaces.set_process(false)
		player.seek(0.0, true)
		player.advance(0.0)
		var minimum: Array[float] = [INF, INF]
		var maximum: Array[float] = [-INF, -INF]
		var grip_min: Array[float] = [INF, INF]
		var grip_max: Array[float] = [-INF, -INF]
		var attachment_error: float = 0.0
		var root_error: float = 0.0
		var length: float = player.get_animation(Workplaces.BELLOWS_CLIP).length
		for sample: int in range(49):
			if sample > 0:
				workplaces._process(length / 48.0)
			root_error = maxf(root_error, source_root.global_position.distance_to(root_before.origin))
			for index: int in range(2):
				var weight: float = leathers[index].get_blend_shape_value(0)
				minimum[index] = minf(minimum[index], weight)
				maximum[index] = maxf(maximum[index], weight)
				grip_min[index] = minf(grip_min[index], grips[index].global_position.y)
				grip_max[index] = maxf(grip_max[index], grips[index].global_position.y)
				attachment_error = maxf(attachment_error, grips[index].global_position.distance_to((hinges[index].global_transform * grip_rest[index]).origin))
				_check(grips[index].get_parent() == hinges[index] and grips[index].transform.is_equal_approx(grip_rest[index]), "Authored grip remains attached during " + profile + " sample " + str(sample))
		_check(root_error <= 0.000001 and source_root.global_transform.is_equal_approx(root_before), "Animated assembly never drifts from original placement at " + profile)
		_check(attachment_error <= 0.00001, "Original grip follows its authored hinge within 10 micrometres at " + profile)
		for index: int in range(2):
			_check(maximum[index] - minimum[index] > 0.9 and minimum[index] >= -0.0001 and maximum[index] <= 1.0001, "Native leather deformation spans its original envelope at " + profile + " chamber " + str(index))
			_check(grip_max[index] - grip_min[index] > 0.1, "Native hinge really moves the original grip at " + profile + " chamber " + str(index))
		for child: Node in source_root.find_children("*", "MeshInstance3D", true, false):
			var expected_shadow: int = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if profile == "low" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_check((child as MeshInstance3D).cast_shadow == expected_shadow, "Existing shadow profile applies to the original animated mesh")
		profiles[profile] = {"samples": 49, "morph_minimum": minimum, "morph_maximum": maximum, "grip_y_minimum": grip_min, "grip_y_maximum": grip_max, "maximum_attachment_error_m": attachment_error, "maximum_root_drift_m": root_error}
	workplaces.set_active(false)
	_metrics["profiles"] = profiles


func _check_collision_provenance(fabrica: Node3D, actual: PackedVector3Array) -> void:
	var expected: PackedVector3Array = PackedVector3Array()
	for child: Node in fabrica.get_node("OriginalVisuals").find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = child as MeshInstance3D
		var transform: Transform3D = fabrica.global_transform.affine_inverse() * mesh.global_transform
		for point: Vector3 in mesh.mesh.get_faces():
			expected.append(transform * point)
	var worst: float = 0.0
	if _check(expected.size() == actual.size() and actual.size() == int(Catalog.site("valdora_fabrica_01")["triangles"]) * 3, "Every original source triangle remains the exact collision reference"):
		for index: int in range(actual.size()):
			worst = maxf(worst, actual[index].distance_to(expected[index]))
	_check(worst <= 0.00005, "Full original collision matches after live animation within 50 micrometres")
	_metrics["collision_triangles"] = actual.size() / 3
	_metrics["maximum_collision_error_m"] = worst


func _check_negative_fixtures() -> void:
	var orphans_before: int = Node.get_orphan_node_ids().size()
	var harness: Workplaces = Workplaces.new()
	var legacy: Node3D = Node3D.new()
	legacy.set_meta("source_sha256", Workplaces.FABRICA_R3_SHA256)
	_check(harness._prepare_bellows(legacy, "res://missing_r4_for_legacy_fixture.glb") and legacy.get_meta("bellows_status", "") == "static_r3" and legacy.get_child_count() == 0 and harness.build_errors.is_empty(), "Known R3 fixture explicitly stays static without requiring R4 resources")
	legacy.free()
	var packed: PackedScene = load(Catalog.scene_path("valdora_fabrica_01")) as PackedScene
	for mode: String in ["missing_resource", "changed_geometry", "missing_grip", "unknown_revision"]:
		var instance: Node3D = packed.instantiate() as Node3D
		var original: Node3D = instance.get_node("OriginalVisuals").find_child(Workplaces.BELLOWS_ROOT, true, false) as Node3D
		harness.build_errors.clear()
		var path: String = Workplaces.BELLOWS_SCENE
		if mode == "missing_resource":
			path = "res://missing_r4_bellows_fixture.glb"
		elif mode == "changed_geometry":
			(original.find_child("fabrica01_bellows_0_top", true, false) as Node3D).position.x += 0.25
		elif mode == "missing_grip":
			original.find_child("fabrica01_bellows_0_hinge__Handle_Grip", true, false).name = "MissingGripFixture"
		else:
			instance.set_meta("source_sha256", "unknown_revision")
		_check(not harness._prepare_bellows(instance, path) and not harness.build_errors.is_empty(), "Invalid R4 input is rejected: " + mode)
		_check(original.visible and instance.get_node_or_null("AnimatedBellows") == null, "Failed replacement never masks original geometry: " + mode)
		instance.free()
	var empty_player: AnimationPlayer = AnimationPlayer.new()
	var empty_root: Node3D = Node3D.new()
	empty_root.add_child(empty_player)
	_check(not harness._bellows_animation_matches(empty_player, empty_root), "Missing original pump clip is rejected")
	empty_root.free()
	_check_invalid_root_fixtures(harness, packed)
	harness.free()
	_check(Node.get_orphan_node_ids().size() == orphans_before, "All rejected resources and negative fixtures free their actual imported nodes")


func _check_invalid_root_fixtures(harness: Workplaces, building: PackedScene) -> void:
	var source: PackedScene = load(Workplaces.BELLOWS_SCENE) as PackedScene
	for kind: String in ["collision", "non_spatial"]:
		var imported: Node3D = source.instantiate() as Node3D
		var fixture_root: Node = StaticBody3D.new() if kind == "collision" else Node.new()
		fixture_root.name = "UnexpectedRootFixture"
		fixture_root.add_child(imported)
		# Preserve the imported scene's internal ownership. Reassigning every
		# descendant would flatten an instanced scene into conflicting owners.
		imported.owner = fixture_root
		var packed: PackedScene = PackedScene.new()
		var path: String = "user://bellows_%s_root_fixture.tscn" % kind
		if _check(packed.pack(fixture_root) == OK and ResourceSaver.save(packed, path) == OK, "Invalid-root fixture preserves the actual original imported subtree: " + kind):
			var instance: Node3D = building.instantiate() as Node3D
			var original: Node3D = instance.get_node("OriginalVisuals").find_child(Workplaces.BELLOWS_ROOT, true, false) as Node3D
			harness.build_errors.clear()
			_check(not harness._prepare_bellows(instance, path) and not harness.build_errors.is_empty() and original.visible and instance.get_node_or_null("AnimatedBellows") == null, "Invalid imported root is rejected without hiding the original: " + kind)
			instance.free()
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		fixture_root.free()


func _finish() -> void:
	var report: Dictionary = {"schema_version": 1, "scope": "fabrica_r4_placed_original_bellows",
		"passed": _failures.is_empty(), "checks": _checks, "failures": _failures, "metrics": _metrics,
		"engine_version": Engine.get_version_info()["string"], "render_accepted": false,
		"full_world_accepted": false, "android_accepted": false, "release_approved": false}
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if arguments.size() == 2 and arguments[0] == "--report":
		var output: FileAccess = FileAccess.open(arguments[1], FileAccess.WRITE)
		if output == null:
			printerr("Cannot write live bellows report")
			quit(2)
			return
		output.store_string(JSON.stringify(report, "\t", true, true) + "\n")
		output.close()
	print("AUTHORED_WORKPLACE_BELLOWS ", "PASS" if _failures.is_empty() else "FAIL", " checks=", _checks)
	quit(0 if _failures.is_empty() else 1)
