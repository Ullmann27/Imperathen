extends SceneTree
## With the private Meshy bodies and booked clip pack installed, exercise the
## same moving figures, walking clock and skeletal model as the played village.
const World := preload("res://scripts/world/game_world.gd")
const WorldModel := preload("res://scripts/domain/world_model.gd")
const Style := preload("res://scripts/visuals/resident_walk_style.gd")
const Person := preload("res://scripts/visuals/village_person.gd")
const Cast := preload("res://scripts/visuals/adult_cast.gd")
const Layout := preload("res://scripts/world/village/village_layout.gd")
const SOURCES := {"julia":"walking_woman", "gaius":"casual_walk", "felix":"quick_walk"}
const TICK := 1.0 / 60.0
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", label)

func _run() -> void:
	var model := WorldModel.new()
	model.new_game("italia", true, true, false, true)
	var world := World.new()
	root.add_child(world)
	world.setup(model.data)
	world.set_active(true)
	world.set_physics_process(false)
	world.village_life_world.set_physics_process(false)
	await physics_frame
	await physics_frame
	for id: String in SOURCES:
		var actors: Dictionary = world.village_life_world.actors if id == "julia" else world.population.actors
		var actor := actors.get(id) as CharacterBody3D
		var figure := actor.get_node_or_null("Figure") as Person if is_instance_valid(actor) else null
		_check(is_instance_valid(figure), id + " is the real live resident")
		if not is_instance_valid(figure):
			continue
		figure.set_process(false)
		figure._reload(0)
		figure._check_lod = 100000.0
		_check(Cast.accepts(id, figure.active_model_path) and is_instance_valid(figure._motion.skeleton), id + " own rig, near tier")
		if not is_instance_valid(figure._motion.skeleton):
			continue
		var rig: Skeleton3D = figure._motion.skeleton
		var angular_change := 0.0
		var max_non_arm_angle := 0.0
		var max_position_change := 0.0
		for pose: float in [0.02, 0.19, 0.33, 0.51, 0.70, 0.83, 0.97]:
			figure.sample_pose("march", pose)
			var old: Array[Quaternion] = []
			var positions: Array[Vector3] = []
			for joint in rig.get_bone_count():
				old.append(rig.get_bone_pose_rotation(joint).normalized())
				positions.append(rig.get_bone_pose_position(joint))
			var style := Style.new()
			style.apply(figure.animator, rig, figure.meshy_asset_id, pose, 1.05)
			_check(style.sampled_clip == SOURCES[id], id + " actually sampled " + SOURCES[id])
			for joint in rig.get_bone_count():
				var angle := old[joint].angle_to(rig.get_bone_pose_rotation(joint).normalized())
				if String(rig.get_bone_name(joint)) in Style.BONES:
					angular_change = maxf(angular_change, angle)
				else:
					max_non_arm_angle = maxf(max_non_arm_angle, angle)
				max_position_change = maxf(max_position_change, positions[joint].distance_to(rig.get_bone_pose_position(joint)))
		_check(rad_to_deg(angular_change) >= 3.0 and rad_to_deg(angular_change) <= Style.MAX_DEGREES + .06, id + " visible, bounded arm variation")
		_check(max_non_arm_angle <= .002 and max_position_change < .000001, id + " never changes non-arm joints, foot poses or root travel")
		figure.reset_motion()
		figure.drive(1.05)
		for tick in 36:
			figure._process(TICK)
		_check(figure.clip == "march" and figure._resident_walk_style.sampled_clip == SOURCES[id], id + " native march actually uses original booked accent")
		figure.set_resident_prop("basket")
		figure._process(TICK)
		_check(figure._resident_walk_style.sampled_clip.is_empty(), id + " the carry grip has authority")
		figure.set_resident_prop("")
		figure.drive(0.0)
		figure._process(TICK)
		_check(figure._resident_walk_style.sampled_clip.is_empty(), id + " stand without walking accent")
		print("VALDORA_STYLE ", id, " source=", SOURCES[id], " max_arm_degrees=", rad_to_deg(angular_change), " other_joint_degrees=", rad_to_deg(max_non_arm_angle), " position_delta_m=", max_position_change)
		if id != "julia":
			await _walk_real_route(world, model.data, actor, figure, id)
	world.free()
	print("VALDORA_RESIDENT_WALK_STYLE_PASS" if failures == 0 else "VALDORA_RESIDENT_WALK_STYLE_FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)

func _walk_real_route(world: World, data: Dictionary, actor: CharacterBody3D, figure: Person, id: String) -> void:
	for person: Dictionary in data.village.behavior.people.values():
		person.activity = "rest"
		person.reason = "tired"
	data.village.behavior.people[id].activity = "patrol"
	data.village.behavior.people[id].reason = "daily_work"
	world.population.sync_behavior(data)
	# Re-enter the actual trade route at its authored starting point. The
	# production population chooses its direction and performs every sweep.
	actor.position = Layout.resident(id).at
	world.population._route_distances[id] = 0.0
	actor.set_meta("walking_velocity", Vector3.ZERO)
	var start := actor.position
	var sampled := 0
	var peak := 0.0
	for tick in 100:
		await physics_frame
		world.population.advance_to(world.population.seconds + TICK)
		figure._process(TICK)
		if figure._resident_walk_style.sampled_clip == SOURCES[id]:
			sampled += 1
		peak = maxf(peak, figure.speed)
	var walked := start.distance_to(actor.position)
	_check(walked >= 0.45 and sampled >= 12 and peak < 1.50, id + " physically sweeps on his own in-game route at walking pace")
	print("VALDORA_STYLE_ROUTE ", id, " travelled_m=", walked, " peak_m_s=", peak, " accent_ticks=", sampled)
