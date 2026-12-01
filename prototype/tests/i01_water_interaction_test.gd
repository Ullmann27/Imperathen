extends SceneTree
## The actual GameWorld movement authority, imported civil youth and imported
## well. This is measured engine evidence; it does not claim visual acceptance.
const Props = preload("res://scripts/world/village/i01_props.gd")
const Water = preload("res://scripts/world/village/i01_water_motion.gd")
const STEP := 1.0/60.0

class MovementFixture:
	extends "res://scripts/world/game_world.gd"
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)
		set_process_unhandled_input(false)

var checks := 0
var failures: Array[String] = []
var metrics := {}

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("I01_WATER_INTERACTION_FAIL: "+label)

func _run() -> void:
	var world := MovementFixture.new()
	root.add_child(world)
	# Own the regular controller's lazily allocated presentation nodes even
	# though this isolated scene only builds the real well and player.
	for node: Node in [world.regional,world.population,world.grove,world.scenery,world.look,world.opening_props,world.crops]:
		world.add_child(node)
		node.set_process(false)
		node.set_physics_process(false)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12,1,12)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.position.y = -.5
	world.add_child(floor_body)
	world.regional.water_well = load("res://assets/architecture/village_well.glb").instantiate()
	world.regional.add_child(world.regional.water_well)
	Water.configure_operating_geometry(world.regional.water_well)
	Water.configure_ring_collision(world.regional.water_well)
	world._create_player()
	world._player.position = Vector3(-1.65,.91,-.6)
	world._figure.configure_meshy_youth(true,"civil")
	world._figure.set_process(false)
	world._figure.set_physics_process(false)
	world._figure.set_jug_carry(true)
	world._figure._check_lod = 10000.0
	_check(world._figure.active_model_path == "res://assets/characters/hero_meshy_italia_civil_0.glb", "The original civil youth is really loaded")
	world._state = {"player":{"age":12}}
	world._active = true
	var props := Props.new()
	var outcomes: Array[Dictionary] = []
	props.jug_action_finished.connect(func(action: String, completed: bool) -> void:
		outcomes.append({"action":action, "completed":completed}))
	world.i01_props = props
	world.add_child(props)
	props._build()
	props._carrier = world._figure
	props._holding_jug = true
	props._full_jug = true
	props._family_carry = true
	props._jug_mode = "hand"
	props._jug_action = "i01_well"
	props._jug_duration = Props.WELL_DURATION
	props._ensure_hands()
	world._figure.sample_pose("idle",0.0)
	props._sync_hands()
	props._jug_from = props._jug_goal
	props.set_process(false)
	var phases := {}
	var max_contact := Vector2.ZERO
	var max_root_step := 0.0
	var worst_right := {}
	var min_ring_distance := INF
	var max_sole_overlay := 0.0
	var max_segment_change := 0.0
	var max_phase_wrist_step := 0.0
	var last_wrists := {}
	var last_phase := ""
	var paused_once := false
	var elapsed := 0.0
	var previous := world._player.global_position
	for frame in 2400:
		await physics_frame
		world._move_player(STEP)
		var here := world._player.global_position
		var planar := Vector2(here.x-previous.x,here.z-previous.z).length()
		max_root_step = maxf(max_root_step,planar)
		min_ring_distance = minf(min_ring_distance,Vector2(here.x,here.z).length())
		previous = here
		world._figure.drive(planar/STEP,world._turn_rate)
		world._figure._process(STEP)
		var feet := _feet(world._figure._motion.skeleton)
		var lengths := _lengths(world._figure._motion.skeleton)
		props._process(STEP)
		var after := _feet(world._figure._motion.skeleton)
		var after_lengths := _lengths(world._figure._motion.skeleton)
		for bone: int in lengths:
			max_segment_change = maxf(max_segment_change,absf(float(lengths[bone])-float(after_lengths[bone])))
		for side: String in feet:
			max_sole_overlay = maxf(max_sole_overlay,Vector3(feet[side]).distance_to(after[side]))
		elapsed += STEP
		if props.has_meta("well_phase"):
			var phase := str(props.get_meta("well_phase"))
			phases[phase] = true
			var wrists := _wrists(world._figure._motion.skeleton)
			if not last_phase.is_empty() and phase != last_phase:
				for side: String in wrists:
					max_phase_wrist_step = maxf(max_phase_wrist_step,Vector3(wrists[side]).distance_to(last_wrists[side]))
			last_phase = phase
			last_wrists = wrists
			var contacts: Dictionary = props.get_meta("well_contact_targets",{})
			var error: Vector2 = world._figure.get_meta("water_wrist_residual_m",Vector2.ZERO)
			if not contacts.is_empty() and props._well_ready:
				if contacts.weights.x>=.999:
					max_contact.x = maxf(max_contact.x,error.x)
				if contacts.weights.y>=.999:
					if error.y > max_contact.y:
						worst_right = {"phase":phase,"clock":props._jug_clock,"body":str(here),"target":str(contacts.right)}
					max_contact.y = maxf(max_contact.y,error.y)
			if phase=="fill_bucket" and not paused_once:
				var clock_before := props._jug_clock
				var bucket_before: Transform3D = props._water_motion.parts[0].node.global_transform
				props.set_world_active(false)
				for pause_frame in 30:
					world._figure._process(STEP)
					props._process(STEP)
				_check(is_equal_approx(props._jug_clock,clock_before), "A paused world freezes the water timeline")
				_check(props._water_motion.parts[0].node.global_transform.is_equal_approx(bucket_before), "Pause preserves the actual bucket pose")
				_check(props.water_approach_motion(here,STEP).is_empty(), "Pause emits no movement request")
				props.set_world_active(true)
				paused_once = true
		if not props.jug_animating():
			break
	_check(not props.jug_animating(), "The complete interaction terminates through the real player controller")
	_check(str(props.get_meta("well_approach_failure","" )).is_empty(), "The operator stations were reached without timeout/cancellation")
	_check(paused_once, "The full bucket-fill phase actually ran")
	_check(max_root_step <= .026, "Approach uses bounded physical displacement, never a body teleport: "+str(max_root_step))
	_check(min_ring_distance > .82, "The character capsule stays outside the calibrated stone ring: "+str(min_ring_distance))
	_check(max_sole_overlay < .00002, "The water overlay does not move either supporting sole: "+str(max_sole_overlay))
	_check(max_segment_change < .00002, "The overlay preserves every imported bone segment length: "+str(max_segment_change))
	_check(max_phase_wrist_step < .04, "Phase boundaries do not snap either wrist by more than 40 mm at 60 Hz: "+str(max_phase_wrist_step))
	_check(max_contact.x < .012 and max_contact.y < .012, "Full-weight hand contacts stay within 12 mm: "+str(max_contact))
	for phase: String in ["place_jug","lower_bucket","fill_bucket","raise_bucket","recover_bucket","pour_into_jug","return_bucket","secure_bucket","lift_full_jug"]:
		_check(phases.has(phase),"Production timeline includes "+phase)
	_check(props.full_jug_carried(), "The same full jug returns to carry")
	_check(not props._water_motion.rope.visible and props._water_motion.hanging.visible, "End restores the imported rope and clears temporary geometry")
	_check(outcomes == [{"action":"i01_well", "completed":true}], "The complete physical timeline reports exactly one successful action")
	metrics = {"elapsed_seconds":elapsed,"max_wrist_residual_m":[max_contact.x,max_contact.y],
		"max_root_step_m":max_root_step,"min_ring_distance_m":min_ring_distance,"max_sole_overlay_m":max_sole_overlay,"phases":phases.keys(),"worst_right":worst_right,"max_segment_change_m":max_segment_change,"max_phase_wrist_step_m":max_phase_wrist_step}
	_test_lod(props,world)
	_test_cancel_and_reentry(props,world,outcomes)
	world.free()
	print("I01_WATER_INTERACTION_"+("PASS" if failures.is_empty() else "FAILED")+" checks=%d failures=%d " % [checks,failures.size()]+JSON.stringify(metrics))
	quit(0 if failures.is_empty() else 1)

func _feet(skeleton: Skeleton3D) -> Dictionary:
	var result := {}
	for side: String in ["L","R"]:
		result[side] = skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Foot_"+side)).origin)
	return result

func _lengths(skeleton: Skeleton3D) -> Dictionary:
	var result := {}
	for bone in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(bone)
		if parent >= 0:
			result[bone] = skeleton.get_bone_global_pose(bone).origin.distance_to(skeleton.get_bone_global_pose(parent).origin)
	return result

func _wrists(skeleton: Skeleton3D) -> Dictionary:
	var result := {}
	for side: String in ["L","R"]:
		result[side] = skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Hand_"+side)).origin)
	return result

func _test_lod(props: Node3D, world: Node3D) -> void:
	var same_jug: Node3D = props.jug_node()
	props._jug_action = "i01_well"
	props._jug_clock = 8.5
	for level in 4:
		world._figure._reload(level)
		world._figure.sample_pose("idle",.25)
		props._ensure_hands()
		props._sample_well(8.5)
		var error: Vector2 = world._figure.get_meta("water_wrist_residual_m",Vector2(INF,INF))
		_check(props._skeleton == world._figure._motion.skeleton and props.jug_node() == same_jug, "LOD %d rebinds the real rig without replacing the jug" % level)
		_check(error.x < .012 and error.y < .012, "LOD %d maintains both real pouring contacts: %s" % [level,error])

func _test_cancel_and_reentry(props: Node3D, world: Node3D, outcomes: Array[Dictionary]) -> void:
	var before := outcomes.size()
	props._jug_action = "i01_well"
	props._jug_clock = 4.0
	props._well_started = true
	props._well_ready = true
	world._figure.sample_pose("idle",.25)
	props._sample_well(4.0)
	props.cancel_water_presentation()
	_check(not props.water_interaction_active() and not props.jug_animating(), "Scene/load cancellation releases the movement lock")
	_check(not props._water_motion.rope.visible and props._water_motion.hanging.visible, "Cancellation restores the original assembly")
	_check(not props._well_started and not props._well_ready, "Cancellation discards the old route and choreography state")
	_check(outcomes.size() == before + 1 and not outcomes.back().completed, "Scene/load cancellation reports failure, never water success")
	props._jug_action = "i01_well"
	props._jug_clock = 0.0
	props._well_approach_clock = Props.WELL_APPROACH_TIMEOUT-.01
	props.water_approach_motion(Vector3(-2,.9,0),STEP)
	_check(not props.jug_animating() and props.get_meta("well_approach_failure")=="blocked_operator_station", "A blocked route releases control with a recorded failure")
	_check(outcomes.size() == before + 2 and not outcomes.back().completed, "The timed-out physical approach reports cancellation exactly once")
	# Remove the actual imported assembly at the final sampling boundary.
	# A failed binding must not fall through to a success notification at t=1.
	world.regional.water_well.free()
	world.regional.water_well = null
	props._jug_action = "i01_well"
	props._jug_clock = props._jug_duration
	props._sample_water_action()
	_check(not props.jug_animating() and not props.get_meta("well_visual_bound",true), "A missing imported well cancels even at the last animation sample")
	_check(outcomes.size() == before + 3 and not outcomes.back().completed, "Last-frame cancellation cannot also emit successful completion")
