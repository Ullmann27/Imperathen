extends SceneTree
## Focused native check of the existing workplace projection after the R4 bake.
## This does not substitute the full production-world, render or device gates.

const Catalog = preload("res://scripts/world/village/authored_workplace_catalog.gd")
const Workplaces = preload("res://scripts/world/village/authored_workplaces.gd")
const FABRICA_MANIFEST: String = Catalog.DIRECTORY + "fabrica_r4_manifest.json"
var _checks: int = 0
var _failures: Array[String] = []
var _metrics: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _check(value: bool, message: String) -> void:
	_checks += 1
	if not value:
		_failures.append(message)
		printerr("FABRICA_R4_RUNTIME_FAIL ", message)


func _run() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		printerr("Fabrica R4 runtime probe requires IMPERATHEN_ISOLATED_TEST=1")
		quit(2)
		return
	var world: Node3D = Node3D.new()
	root.add_child(world)
	var workplaces: Workplaces = Workplaces.new()
	world.add_child(workplaces)
	_check(workplaces.build(), "Production workplace projection builds both actual baked scenes")
	if workplaces.build_succeeded:
		await physics_frame
		await physics_frame
		for site: Dictionary in Catalog.SITES:
			var instance: Node3D = workplaces.site_node(String(site["id"]))
			_check(instance != null, "Production instance: " + String(site["id"]))
			if instance == null:
				continue
			_check(instance.position == site["at"], "Existing world placement: " + String(site["id"]))
			_check(instance.get_meta("source_sha256") == site["source_sha256"], "R4/Taberna exact source binding")
			_check_geometry(instance, site)
		var fabrica: Dictionary = Catalog.site("valdora_fabrica_01")
		var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
		var wall: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			Catalog.world_point(fabrica, fabrica["wall_from"] + Vector3.UP),
			Catalog.world_point(fabrica, fabrica["wall_to"] + Vector3.UP), 1)
		_check(not space.intersect_ray(wall).is_empty(), "Actual R4 wall blocks the unchanged wall route")
		var door: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			Catalog.world_point(fabrica, fabrica["entry"] + Vector3.UP),
			Catalog.world_point(fabrica, fabrica["interior"] + Vector3.UP), 1)
		_check(space.intersect_ray(door).is_empty(), "Actual R4 front entrance remains open")
		var identities: Array[int] = []
		for site: Dictionary in Catalog.SITES:
			identities.append(workplaces.site_node(String(site["id"])).get_instance_id())
		for profile: String in ["low", "balanced", "high", "very_high"]:
			workplaces.set_quality(profile)
			_check(workplaces.build(), "Idempotent workplace projection at " + profile)
			for index: int in range(Catalog.SITES.size()):
				_check(workplaces.site_node(String(Catalog.SITES[index]["id"])).get_instance_id() == identities[index], "Quality profile preserves original instance")
	await _check_bellows(world)
	world.free()
	await process_frame
	var report: Dictionary = {"schema_version": 1, "scope": "fabrica_r4_native_workplace_projection",
		"passed": _failures.is_empty(), "checks": _checks, "failures": _failures, "metrics": _metrics,
		"engine_version": Engine.get_version_info()["string"], "manifest_sha256": FileAccess.get_sha256(FABRICA_MANIFEST),
		"render_accepted": false, "full_world_accepted": false, "android_accepted": false, "release_approved": false}
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if arguments.size() == 2 and arguments[0] == "--report":
		var output: FileAccess = FileAccess.open(arguments[1], FileAccess.WRITE)
		if output == null:
			printerr("Cannot write native R4 report")
			quit(2)
			return
		output.store_string(JSON.stringify(report, "\t", true, true) + "\n")
		output.close()
	print("FABRICA_R4_RUNTIME ", "PASS" if _failures.is_empty() else "FAIL", " checks=", _checks)
	quit(0 if _failures.is_empty() else 1)


func _check_geometry(instance: Node3D, site: Dictionary) -> void:
	var collision: CollisionShape3D = instance.get_node("BuildingCollision/CollisionShape3D") as CollisionShape3D
	var actual: PackedVector3Array = (collision.shape as ConcavePolygonShape3D).get_faces()
	var expected: PackedVector3Array = PackedVector3Array()
	for child: Node in instance.get_node("OriginalVisuals").find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = child as MeshInstance3D
		var transform: Transform3D = instance.global_transform.affine_inverse() * mesh.global_transform
		for point: Vector3 in mesh.mesh.get_faces():
			expected.append(transform * point)
	_check(actual.size() == int(site["triangles"]) * 3 and expected.size() == actual.size(), "All original building collision triangles remain present")
	var worst: float = 0.0
	if actual.size() == expected.size():
		for index: int in range(actual.size()):
			worst = maxf(worst, actual[index].distance_to(expected[index]))
	_check(worst <= 0.00005, "Every collision vertex matches the production visual within 50 micrometres")
	_metrics[String(site["id"])] = {"triangles": actual.size() / 3, "max_collision_error_m": worst}


func _check_bellows(world: Node3D) -> void:
	var source: String = Catalog.DIRECTORY + "fabrica_r4/fabrica01_double_bellows.glb"
	var packed: PackedScene = load(source) as PackedScene
	_check(packed != null, "Original double bellows imports as PackedScene")
	if packed == null:
		return
	var bellows: Node3D = packed.instantiate() as Node3D
	world.add_child(bellows)
	var players: Array[Node] = bellows.find_children("*", "AnimationPlayer", true, false)
	_check(players.size() == 1, "Exactly one imported bellows animation owner")
	if players.size() != 1:
		bellows.free()
		return
	var player: AnimationPlayer = players[0] as AnimationPlayer
	var clip: String = "Fabrica01_Bellows_Pump"
	_check(player.has_animation(clip), "Original authored pump clip survives native import")
	if not player.has_animation(clip):
		bellows.free()
		return
	var deformers: Array[MeshInstance3D] = []
	for child: Node in bellows.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = child as MeshInstance3D
		if mesh.get_blend_shape_count() > 0:
			deformers.append(mesh)
	_check(deformers.size() == 2, "Both original leather chambers retain their morph targets")
	var minimum: Array[float] = []
	var maximum: Array[float] = []
	for mesh: MeshInstance3D in deformers:
		minimum.append(INF)
		maximum.append(-INF)
	player.play(clip)
	var length: float = player.get_animation(clip).length
	for sample: int in range(9):
		player.seek(length * float(sample) / 8.0, true)
		player.advance(0.0)
		for index: int in range(deformers.size()):
			var value: float = deformers[index].get_blend_shape_value(0)
			minimum[index] = minf(minimum[index], value)
			maximum[index] = maxf(maximum[index], value)
	var ranges: Array[float] = []
	for index: int in range(deformers.size()):
		var variation: float = maximum[index] - minimum[index]
		ranges.append(variation)
		_check(variation > 0.1, "Native pump animation really deforms leather chamber " + str(index))
	_metrics["bellows"] = {"clip_seconds": length, "sample_count": 9, "morph_weight_ranges": ranges}
	bellows.free()
