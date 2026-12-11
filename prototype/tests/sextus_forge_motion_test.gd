extends SceneTree
## Real village actor on a known flat floor. The owner GLB is required, not optional.
const Model := preload("res://scripts/domain/world_model.gd")
const Village := preload("res://scripts/world/village_life_world.gd")
const Person := preload("res://scripts/visuals/village_person.gd")
const Registry := preload("res://scripts/visuals/meshy_character_registry.gd")
const Behavior := preload("res://scripts/domain/npc_behavior.gd")
const OWNER := "unit_legacy_blacksmith"

var failures: int = 0


func _initialize() -> void:
	if OS.get_environment("IMPERATHEN_ISOLATED_TEST") != "1":
		quit(2)
		return
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + label)


func _bone(rig: Skeleton3D, name: String) -> Vector3:
	return rig.global_transform * rig.get_bone_global_pose(rig.find_bone(name)).origin


func _run() -> void:
	var model := Model.new()
	model.new_game("italia", true, true, false, true)
	var unchanged: Dictionary = model.data.duplicate(true)
	var floor := StaticBody3D.new()
	var geometry := BoxShape3D.new()
	geometry.size = Vector3(12.0, 0.2, 12.0)
	var collision := CollisionShape3D.new()
	collision.shape = geometry
	floor.add_child(collision)
	floor.position = Vector3(33.0, -0.1, -25.0)
	root.add_child(floor)
	var camera := Camera3D.new()
	camera.position = Vector3(32.8, 1.65, -22.0)
	root.add_child(camera)
	camera.make_current()
	var village := Village.new()
	root.add_child(village)
	village.sync_state(model.data, "balanced")
	village.set_active(true)
	var actor := village.get_node_or_null("Resident_sextus") as CharacterBody3D
	var figure := village.get_node_or_null("Resident_sextus/Figure") as Person
	if actor == null or figure == null or figure.active_model_path != Registry.PATH % [OWNER, 0]:
		_check(false, "The normal village spawn loads the real Sextus LOD0")
		quit(1)
		return
	var rig := figure.body.find_child("Skeleton3D", true, false) as Skeleton3D
	if rig == null or rig.find_bone("Foot_L") < 0 or rig.find_bone("Foot_R") < 0 or rig.find_bone("Hand_R") < 0:
		_check(false, "The imported Sextus body has both foot bones and the right hand")
		quit(1)
		return
	for frame: int in range(20):
		await process_frame
	var origin: Vector3 = actor.global_position
	var old_heading: float = actor.rotation.y
	village.focus("sextus", origin + Vector3(2.0, 0.0, 0.0))
	await process_frame
	await process_frame
	var left_floor: float = _bone(rig, "Foot_L").y
	var right_floor: float = _bone(rig, "Foot_R").y
	var left_lift: float = 0.0
	var right_lift: float = 0.0
	var single_support_frames: int = 0
	for frame: int in range(75):
		await process_frame
		left_lift = maxf(left_lift, _bone(rig, "Foot_L").y - left_floor)
		right_lift = maxf(right_lift, _bone(rig, "Foot_R").y - right_floor)
		if figure.world_foot_supported("L") != figure.world_foot_supported("R"):
			single_support_frames += 1
	var yaw: float = absf(angle_difference(old_heading, actor.rotation.y))
	var drift: float = actor.global_position.distance_to(origin)
	print("SEXTUS_TURN degrees=%.2f root_drift_m=%.4f left_lift_m=%.4f right_lift_m=%.4f single_support_frames=%d" % [rad_to_deg(yaw), drift, left_lift, right_lift, single_support_frames])
	_check(figure.clip == "talk" and yaw > deg_to_rad(85.0) and drift < 0.005, "The real dialogue path turns Sextus 90 degrees without moving his body")
	_check(left_lift > 0.035 and right_lift > 0.035 and single_support_frames > 20, "The grounded owner alternates lifted steps instead of swiveling both boots on the floor")
	actor.position.y += 0.4
	await physics_frame
	await process_frame
	await process_frame
	_check(not figure.world_foot_supported("L") and not figure.world_foot_supported("R"), "No contact is invented when the village body is above real floor support")
	actor.global_position = origin
	village.clear_focus()
	_check(Behavior.view(model.data, "sextus").get("activity") == "work", "The real village state requests an ordinary work period")
	for frame: int in range(15):
		await process_frame
	var hand_start: Vector3 = _bone(rig, "Hand_R")
	var hand_excursion: float = 0.0
	for frame: int in range(80):
		await process_frame
		hand_excursion = maxf(hand_excursion, _bone(rig, "Hand_R").distance_to(hand_start))
	print("SEXTUS_WORK clip=%s hand_excursion_m=%.4f" % [figure.clip, hand_excursion])
	_check(figure.clip == "work" and hand_excursion > 0.08, "The real work clip resumes and moves Sextus' hand after conversation")
	# The village does not provide free-roaming AI for this fixed story actor.
	# Exercise its real capsule and animation using a controlled flat-floor walk.
	village.set_active(false)
	var walk_start: Vector3 = actor.global_position
	var left_start: Vector3 = _bone(rig, "Foot_L") - walk_start
	var walk_excursion: float = 0.0
	for frame: int in range(60):
		await physics_frame
		actor.velocity = Vector3(1.30, -0.30, 0.0)
		var prior: Vector3 = actor.global_position
		actor.move_and_slide()
		figure.drive(Vector2(actor.position.x - prior.x, actor.position.z - prior.z).length() * Engine.physics_ticks_per_second)
		await process_frame
		walk_excursion = maxf(walk_excursion, (_bone(rig, "Foot_L") - actor.global_position).distance_to(left_start))
	var walk_distance: float = actor.global_position.x - walk_start.x
	print("SEXTUS_WALK clip=%s distance_m=%.4f ankle_excursion_m=%.4f" % [figure.clip, walk_distance, walk_excursion])
	_check(figure.clip == "march" and walk_distance > 1.15 and walk_excursion > 0.12, "Measured motion on the actual owner actor drives an animated walk")
	figure.drive(0.0)
	for frame: int in range(20):
		await process_frame
	_check(figure.clip == "idle" and model.data == unchanged, "Stops in idle without changing any saved state")
	print("SEXTUS_FORGE_MOTION_RESULT failures=", failures)
	village.free()
	floor.free()
	camera.free()
	quit(0 if failures == 0 else 1)
