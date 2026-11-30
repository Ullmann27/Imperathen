extends SceneTree
## Real Valdora collision, original Marcus and unopened acquaintance state.
## The raised initial body is a controlled gravity regression fixture.
const World := preload("res://scripts/world/game_world.gd")
const Model := preload("res://scripts/domain/world_model.gd")
const Story := preload("res://scripts/story/companion_story.gd")
const Person := preload("res://scripts/visuals/village_person.gd")
const SkinMeasurement := preload("res://tests/motion_skin_measurement.gd")
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)


func _freeze(node: Node) -> void:
	node.set_process(false)
	node.set_physics_process(false)
	for child: Node in node.get_children():
		_freeze(child)


func _run() -> void:
	var model := Model.new()
	model.new_game("italia", true, true, false, true)
	var world := World.new()
	root.add_child(world)
	world.setup(model.data)
	_freeze(world)
	world._active = true
	var body: CharacterBody3D = world._companion
	var figure: Person = body.get_node("Figure")
	figure._reload(0)
	figure._check_lod = 10000.0
	_check(not Story.available(model.data, "marcus") and Story.member(model.data, "marcus").is_empty(), "Fixture starts before Marcus acquaintance/party membership")
	_check(body.is_visible_in_tree() and Person.MarcusModel.owns(figure.active_model_path), "Real Marcus is visible at the original village lane")
	var initial := body.global_position
	body.global_position += Vector3.UP * 0.25
	var raised := body.global_position.y
	var maximum_step := 0.0
	for frame in 60:
		await physics_frame
		var before := body.global_position
		world._story_companions.advance(1.0 / 60.0)
		figure._process(1.0 / 60.0)
		maximum_step = maxf(maximum_step, body.global_position.distance_to(before))
	_check(body.is_on_floor() and body.global_position.y < raised - 0.20, "Unmet child settles on actual Valdora ground through the existing collision controller")
	_check(Vector2(body.global_position.x - initial.x, body.global_position.z - initial.z).length() < 0.16, "Child retains the authored lane station")
	_check(maximum_step < 0.08, "Gravity settles continuously without a root teleport")
	_check(not Story.available(model.data, "marcus") and Story.member(model.data, "marcus").is_empty(), "Physical presence never unlocks acquaintance or party membership")
	var shape: CollisionShape3D = body.get_node("PersonalSpace")
	var bottom := shape.global_position.y - (shape.shape as CapsuleShape3D).height * 0.5
	var ray := PhysicsRayQueryParameters3D.create(body.global_position + Vector3.UP * 1.5, body.global_position - Vector3.UP, 1, [body.get_rid()])
	var hit: Dictionary = body.get_world_3d().direct_space_state.intersect_ray(ray)
	_check(not hit.is_empty() and absf(bottom - float(hit.position.y)) < 0.02, "Actual capsule rests at the measured ground surface")
	var skin := SkinMeasurement.new()
	skin.bind(figure.body)
	var observed := skin.sample()
	_check(bool(observed.finite) and not hit.is_empty() and absf(float(observed.lowest_sole_m) - float(hit.position.y)) < 0.02, "Rendered skinned soles follow the grounded body instead of hanging at the airborne spawn contact")
	print("UNMET_COMPANION_RESULT ", JSON.stringify({"checks": checks, "failures": failures, "model": figure.active_model_path,
		"position": str(body.global_position), "max_physics_step_m": maximum_step, "capsule_bottom_y": bottom,
		"ground_y": hit.get("position", Vector3.INF).y, "skin_lowest_y": observed.lowest_sole_m,
		"visual_quality_approved": false, "android_device_test": false}))
	world.free()
	quit(0 if failures.is_empty() else 1)
