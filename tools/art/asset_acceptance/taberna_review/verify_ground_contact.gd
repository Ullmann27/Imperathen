extends SceneTree
## Compare three equal-height approach fixtures without changing CharacterCore.

const CHARACTER: PackedScene = preload("res://scenes/character_core/imperathen_character.tscn")


func _initialize() -> void:
	call_deferred("_run")


func _frames(count: int) -> void:
	for frame: int in range(count):
		await physics_frame
		await process_frame


func _run() -> void:
	var cases: Array[Dictionary] = []
	var passed: bool = true
	for kind: String in ["box", "triangle_plane", "world_boundary"]:
		var world: Node3D = Node3D.new()
		root.add_child(world)
		var body: StaticBody3D = StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		world.add_child(body)
		var collider: CollisionShape3D = CollisionShape3D.new()
		if kind == "box":
			var box: BoxShape3D = BoxShape3D.new()
			box.size = Vector3(18, 0.2, 18)
			collider.shape = box
			collider.position.y = -0.1
		elif kind == "triangle_plane":
			var plane: PlaneMesh = PlaneMesh.new()
			plane.size = Vector2(18, 18)
			collider.shape = plane.create_trimesh_shape()
		else:
			collider.shape = WorldBoundaryShape3D.new()
		body.add_child(collider)
		var actor: CharacterCore = CHARACTER.instantiate() as CharacterCore
		actor.position = Vector3(-3.555, 0.35, -5)
		world.add_child(actor)
		await _frames(45)
		var ready: bool = actor.is_character_ready() and actor.is_on_floor()
		var minimum: float = actor.global_position.y
		actor.request_motion(Vector3.BACK, 1.0, CharacterCore.Gait.WALK)
		for frame: int in range(180):
			await _frames(1)
			minimum = minf(minimum, actor.global_position.y)
		var penetration: float = maxf(0.0, -minimum)
		var case_passed: bool = ready and actor.is_on_floor() and (kind == "box" or penetration <= 0.002)
		passed = passed and case_passed
		cases.append({"ground": kind, "passed": case_passed, "ready": ready, "minimum_feet_y": minimum,
			"maximum_below_surface": penetration, "box_is_diagnostic_comparator": kind == "box"})
		world.free()
		await _frames(2)
	var report: Dictionary = {"status": "passed" if passed else "failed", "engine": Engine.get_version_info(),
		"physics_engine_setting": ProjectSettings.get_setting("physics/3d/physics_engine", "DEFAULT"), "cases": cases,
		"scope": "Equal y=0 fixtures; finite triangle ground and world boundary must stay within 2 mm; box records comparator behavior"}
	var file: FileAccess = FileAccess.open("res://ground_contact_report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	print("TABERNA_GROUND_PASS" if passed else "TABERNA_GROUND_FAIL")
	quit(0 if passed else 1)
