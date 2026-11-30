extends SceneTree
## Negative control: intentionally omit physical walls in this disposable scene.
## The query-only full-detail reference must detect the resulting wall crossing.

const CHARACTER: PackedScene = preload("res://scenes/character_core/imperathen_character.tscn")
const REFERENCE_LAYER: int = 1 << 19


func _initialize() -> void:
	call_deferred("_run")


func _frames(count: int) -> void:
	for frame: int in range(count):
		await physics_frame
		await process_frame


func _run() -> void:
	var world: Node3D = Node3D.new()
	root.add_child(world)
	var reference: ConcavePolygonShape3D = load("res://assets/taberna_reference_collision.res") as ConcavePolygonShape3D
	if reference == null or reference.get_faces().size() != 75818 * 3:
		push_error("Reference guard requires the complete original collision")
		world.free()
		quit(1)
		return
	var reference_body: StaticBody3D = StaticBody3D.new()
	reference_body.collision_layer = REFERENCE_LAYER
	reference_body.collision_mask = 0
	world.add_child(reference_body)
	var reference_shape: CollisionShape3D = CollisionShape3D.new()
	reference_shape.shape = reference
	reference_body.add_child(reference_shape)
	var ground: StaticBody3D = StaticBody3D.new()
	ground.collision_layer = 1
	ground.collision_mask = 0
	ground.position.y = 0.08
	world.add_child(ground)
	var ground_mesh: PlaneMesh = PlaneMesh.new()
	ground_mesh.size = Vector2(18, 18)
	var ground_shape: CollisionShape3D = CollisionShape3D.new()
	ground_shape.shape = ground_mesh.create_trimesh_shape()
	ground.add_child(ground_shape)
	var actor: CharacterCore = CHARACTER.instantiate() as CharacterCore
	actor.position = Vector3(1.45, 0.35, 4.95)
	world.add_child(actor)
	await _frames(45)
	var collider: CollisionShape3D = actor.get_node("CollisionShape3D") as CollisionShape3D
	var capsule: CapsuleShape3D = collider.shape.duplicate() as CapsuleShape3D
	capsule.radius -= 0.002
	capsule.height -= 0.004
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.margin = 0.0
	query.collision_mask = REFERENCE_LAYER
	query.collide_with_areas = false
	query.exclude = [actor.get_rid()]
	query.transform = collider.global_transform
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var initial_clear: bool = space.intersect_shape(query, 1).is_empty()
	var ready: bool = actor.is_character_ready() and actor.is_on_floor()
	actor.request_motion(Vector3.FORWARD, 1.0, CharacterCore.Gait.WALK)
	var detections: int = 0
	for frame: int in range(120):
		await _frames(1)
		query.transform = collider.global_transform
		if not space.intersect_shape(query, 1).is_empty():
			detections += 1
	var crossed: bool = actor.global_position.z < 3.65
	var passed: bool = ready and initial_clear and crossed and detections > 0
	var report: Dictionary = {"status": "passed" if passed else "failed", "engine": Engine.get_version_info(),
		"initial_clear": initial_clear, "character_ready": ready, "deliberately_missing_physical_wall_crossed": crossed,
		"reference_overlap_samples": detections, "final_z": actor.global_position.z,
		"scope": "Negative control proves the reference layer detects omitted physical obstacles and does not block actor motion"}
	var file: FileAccess = FileAccess.open("res://reference_guard_report.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	world.free()
	print("TABERNA_REFERENCE_GUARD_PASS" if passed else "TABERNA_REFERENCE_GUARD_FAIL")
	quit(0 if passed else 1)
