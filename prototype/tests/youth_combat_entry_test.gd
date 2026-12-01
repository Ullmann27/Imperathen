extends SceneTree
## A real collision body must brake and finish its visual entry before the
## existing combat transaction starts. Every original strike is then sampled
## against both an independent stationary actor and the measured skin capsule.
const Person := preload("res://scripts/visuals/village_person.gd")
const World := preload("res://scripts/world/game_world.gd")
const City := preload("res://scripts/world/city_exploration.gd")
const Model := preload("res://scripts/domain/world_model.gd")
const Combat := preload("res://scripts/domain/combat_actions.gd")
const Tracks := preload("res://scripts/domain/melee/melee_tracks.gd")
const Probe := preload("res://tests/melee_rig_probe.gd")
const DT := 1.0 / 60.0

class EntryWorld extends World:
	func _ready() -> void:
		set_physics_process(false)
		_create_player()
		_training_label = Label3D.new()
		add_child(_training_label)
		# Builder-owned helpers must be owned and freed in this small fixture.
		for helper: Node3D in [population, regional, grove, scenery, look, opening_props, crops]:
			if helper.get_parent() == null:
				add_child(helper)
			helper.set_process(false)
			helper.set_physics_process(false)

class ResetWorld extends EntryWorld:
	var state_projections := 0

	func _ready() -> void:
		super._ready()
		# Keep the real setup/input/action owners while omitting map decoration
		# and absent companions from this collision fixture.
		_built = true
		_preview = Node3D.new()
		add_child(_preview)
		regional.current_origin = "italia"
		_story_companions.controllers.clear()

	func sync_state(state: Dictionary) -> void:
		_state = state
		_actions.sync(state)
		state_projections += 1

class EntryCity extends City:
	var camera_ticks := 0

	func _ready() -> void:
		# Only scenery/UI projection is reduced. Training, character import,
		# collision, pending admission and the mounted controller stay real.
		set_process(false)
		set_physics_process(false)
		persist = false
		campaign = Model.new()
		campaign.new_game("italia", true, true, true)
		_build_player()
		figure.set_process(false)
		figure.set_physics_process(false)
		figure.set_ambient_gaze(false)
		training.avatar_origin = figure.home
		training.avatar_age = figure.age
		training.avatar_childhood = true
		add_child(training)
		add_child(camera)
		add_child(crowd)
		add_child(market)
		add_child(_hud)
		_hud.add_child(_safe)
		_safe.add_child(_status)
		_safe.add_child(_pause_panel)
		_safe.add_child(street_chart)
		street_chart.set_process(false)
		_techniques = OptionButton.new()
		_safe.add_child(_techniques)
		add_child(_tablet_dialog)

	func _place_camera(_delta: float) -> void:
		camera_ticks += 1

	func _update_status() -> void:
		_status.text = _catalog_status

var checks := 0
var failures: Array[String] = []
var records: Array[Dictionary] = []
var command_count := 0
var entry_world: EntryWorld
var entry_model


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)


func _actor(outfit: String) -> Person:
	var actor := Person.new()
	root.add_child(actor)
	actor.position.y = 0.9
	actor.configure("player", "italia", 12)
	_check(actor.configure_meshy_youth(true, outfit), "Actual original youth is installed: " + outfit)
	actor.set_process(false)
	actor.set_physics_process(false)
	actor.set_ambient_gaze(false)
	actor._check_lod = 10000.0
	return actor


func _strike(actor: Person, move: String) -> Dictionary:
	if move.ends_with("kick"):
		return Probe.skin_strike(actor.body, "Foot_R", Vector3.ZERO)
	if move.begins_with("elbow"):
		var side := "L" if move.ends_with("left") else "R"
		return Probe.skin_joint_strike(actor.body, "Forearm_" + side, "Hand_" + side)
	if move == "headbutt":
		var rig: Skeleton3D = actor._motion.skeleton
		var axis := rig.get_bone_global_rest(rig.find_bone("Head")).basis.inverse() * Vector3.BACK
		return Probe.skin_strike(actor.body, "Head", axis)
	return Probe.skin_strike(actor.body, "Hand_L" if move.ends_with("left") else "Hand_R", Vector3.ZERO, "HandGrip")


func _segment(actor: Person, strike: Dictionary) -> Array[Vector3]:
	var xf := Probe.bone_in(actor, actor._motion.skeleton, str(strike.bone))
	return [Probe.to_ground(xf * Vector3(strike.base), 0.9), Probe.to_ground(xf * Vector3(strike.tip), 0.9)]


func _motion_entries() -> void:
	for outfit: String in ["civil", "armoured"]:
		var actor := _actor(outfit)
		var reference := _actor(outfit)
		var kit := "youth_" + outfit
		for move: String in Tracks.moves_of(kit):
			var strike := _strike(actor, move)
			_check(not strike.is_empty(), "Skin-derived contact primitive exists: " + move)
			if strike.is_empty():
				continue
			var timing := Tracks.timing(kit, move)
			for incoming: String in ["idle", "march", "run"]:
				actor.cancel_action()
				reference.cancel_action()
				actor.sample_pose(incoming, 0.37)
				actor.drive(0.0 if incoming == "idle" else (1.45 if incoming == "march" else 3.8), 0.0)
				var rig: Skeleton3D = actor._motion.skeleton
				var before: Array[Vector3] = []
				for bone in rig.get_bone_count():
					before.append(rig.get_bone_global_pose(bone).origin)
				_check(actor.prepare_combat(move), "Measured strike accepts a visual entry from " + incoming)
				var entry_jump := 0.0
				for bone in rig.get_bone_count():
					entry_jump = maxf(entry_jump, before[bone].distance_to(rig.get_bone_global_pose(bone).origin))
				_check(entry_jump < 0.0001 and not actor.combat_preparation_ready(move), "Entry begins at the actual incoming pose, without an active attack or limb teleport")
				_check(actor._combat_id.is_empty() and not actor._combat_external, "Preparation does not claim an authoritative attack")
				for tick in 8:
					actor._process(DT)
				_check(actor.combat_preparation_ready(move), "The complete entry transition settles before command admission")
				var max_entry_error := 0.0
				var max_track_error := 0.0
				var active_blend := false
				for frame in int(timing.frames):
					var progress := float(frame) / 60.0 / float(timing.duration)
					actor.sample_combat(move, progress)
					reference.sample_combat(move, progress)
					var measured := _segment(actor, strike)
					var control := _segment(reference, strike)
					var recorded := Tracks.segment(kit, move, frame)
					for point in 2:
						max_entry_error = maxf(max_entry_error, measured[point].distance_to(control[point]))
						max_track_error = maxf(max_track_error, measured[point].distance_to(recorded[point]))
					if frame >= int(timing.start) and frame <= int(timing.end):
						active_blend = active_blend or actor._motion._transition_remaining > 0.0
				_check(max_entry_error < 0.0001, "Incoming locomotion cannot move the contact capsule: %s %s %.8f" % [outfit, move, max_entry_error])
				_check(max_track_error <= 0.002, "Every actual skin-contact frame retains the strict 2 mm bake agreement: %s %s %.8f" % [outfit, move, max_track_error])
				_check(not active_blend, "No entry blend survives into the authoritative active contact window")
				records.append({"outfit": outfit, "move": move, "incoming": incoming, "frames": int(timing.frames), "entry_jump_m": entry_jump, "entry_capsule_error_m": max_entry_error, "recorded_capsule_error_m": max_track_error})
		actor.free()
		reference.free()


func _command(action: String, args: Dictionary) -> void:
	if action != "village_unarmed_attack":
		return
	command_count += 1
	entry_model.set_player_position(entry_world._player.position)
	var result: Dictionary = entry_model.execute(action, args)
	_check(bool(result.get("ok", false)), "Existing WorldModel accepts the single settled attack command")
	entry_world._actions.sync(entry_model.data)


func _collision_entry() -> void:
	entry_world = EntryWorld.new()
	root.add_child(entry_world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30, 0.2, 30)
	shape.shape = box
	ground.position.y = -0.1
	ground.add_child(shape)
	entry_world.add_child(ground)
	entry_world._figure.set_process(false)
	entry_world._figure.set_physics_process(false)
	entry_world._figure._check_lod = 10000.0
	entry_world.action_requested.connect(_command)
	await physics_frame
	for incoming_speed: float in [0.0, 1.45, 3.8]:
		entry_model = Model.new()
		entry_model.new_game("italia", true, true, true)
		entry_world._state = entry_model.data
		entry_world._actions.state = entry_model.data
		entry_world._actions.selected = "jab_right"
		entry_world._active = true
		entry_world._mode = "person"
		entry_world._figure.reset_motion()
		_check(entry_world._figure.configure_meshy_youth(true, "civil"), "Collision fixture uses the actual civil original")
		entry_world._player.position = Vector3(0, 0.91, 0)
		entry_world._player.velocity = Vector3.ZERO
		for tick in 6:
			entry_world._move_player(DT)
		entry_world._player.velocity.x = incoming_speed
		command_count = 0
		entry_world.perform_attack("jab_right")
		_check(command_count == 0 and entry_model.data.village.unarmed.stamina == 100.0 and str(entry_model.data.village.unarmed.technique).is_empty(), "Attack input books neither stamina nor a hit during braking/preparation")
		var previous_speed := incoming_speed
		var entry_ticks := 0
		for tick in 90:
			entry_world._move_player(DT)
			entry_world._animate_figure()
			entry_world._figure._process(DT)
			entry_world._advance_pending_attack()
			entry_ticks += 1
			var actual_speed := Vector2(entry_world._player.velocity.x, entry_world._player.velocity.z).length()
			_check(actual_speed <= previous_speed + 0.0001, "Existing collision owner brakes without acceleration or teleport")
			previous_speed = actual_speed
			if command_count > 0:
				break
			_check(entry_model.data.village.unarmed.stamina == 100.0 and entry_model.data.village.unarmed.resolved_hits == 0, "Waiting visual input cannot spend or award combat resources")
		_check(command_count == 1 and previous_speed <= 0.01 and entry_ticks >= 7, "Exactly one command starts only after actual braking and the full visual transition")
		_check(entry_model.data.village.unarmed.stamina == 92.0 and entry_model.data.village.unarmed.elapsed == 0.0, "The unchanged domain charges the jab once and starts its own clock at zero")
		_check(Combat.validate(entry_model.data).is_empty(), "Existing version-one combat/save contract remains valid")
		entry_world._advance_pending_attack()
		_check(command_count == 1, "Pending input cannot replay on the next physics tick")
		records.append({"collision_entry_speed_m_s": incoming_speed, "entry_ticks": entry_ticks, "commands": command_count, "speed_at_command_m_s": previous_speed})
		Combat.start(entry_model.data)
		entry_world._actions.reset()
		entry_world._player.velocity.x = 2.0
		entry_world.perform_attack("jab_right")
		entry_world._cancel_pending_attack()
		entry_world._player.velocity = Vector3.ZERO
		entry_world._figure._process(0.5)
		entry_world._advance_pending_attack()
		_check(command_count == 1 and entry_world._pending_attack.is_empty() and entry_world._figure._combat_preparing.is_empty(), "Interrupted pending input leaves no delayed attack")
		_check(entry_model.data.village.unarmed.stamina == 100.0, "Cancellation never charges an attack")
	entry_world.free()


func _world_setup_cancellation() -> void:
	var world := ResetWorld.new()
	root.add_child(world)
	world._figure.set_process(false)
	world._figure.set_physics_process(false)
	world._figure.set_ambient_gaze(false)
	world._figure._check_lod = 10000.0
	var previous := Model.new()
	previous.new_game("italia", true, true, true)
	world._state = previous.data
	world._actions.state = previous.data
	world._active = true
	_check(world._figure.configure_meshy_youth(true, "civil"), "Setup cancellation uses the actual civil original")
	var commands: Array[String] = []
	world.action_requested.connect(func(action: String, _args: Dictionary) -> void: commands.append(action))
	City._box_collision(world, Vector3(30.0, 0.2, 30.0), Vector3(0.0, -0.1, 0.0))
	world._player.position = Vector3(0.0, 0.925, 0.0)
	world._player.velocity = Vector3.ZERO
	await physics_frame
	for tick in 8:
		world._move_player(DT)
	world.perform_attack("jab_right")
	_check(world._player.is_on_floor() and world._pending_attack == "jab_right" and world._figure._combat_preparing == "jab_right", "Previous world owns a queued command and a real grounded visual preparation")
	var replacement := Model.new()
	replacement.new_game("italia", true, true, true)
	replacement.set_player_position(Vector3(3.0, 0.925, 4.0))
	var old_combat := JSON.stringify(previous.data.village.unarmed)
	var new_combat := JSON.stringify(replacement.data.village.unarmed)
	world.setup(replacement.data)
	_check(world.state_projections == 1 and world._player.position.is_equal_approx(Vector3(3.0, 0.925, 4.0)), "Actual setup reaches the replacement-state projection and its saved position")
	_check(world._pending_attack.is_empty() and world._figure._combat_preparing.is_empty(), "Setup cancels both the previous pending command and its visual entry")
	world._figure._process(0.5)
	world._advance_pending_attack()
	_check(not commands.has("village_unarmed_attack"), "A previous world cannot issue an attack after setup")
	_check(JSON.stringify(previous.data.village.unarmed) == old_combat and JSON.stringify(replacement.data.village.unarmed) == new_combat, "Setup cancellation changes neither world's authoritative combat resources")
	records.append({"cancellation": "world_setup", "state_projections": world.state_projections, "attack_commands": commands.count("village_unarmed_attack"), "pending_cleared": world._pending_attack.is_empty()})
	world.free()


func _city_ticks(city: EntryCity, count: int) -> void:
	for tick in count:
		await physics_frame
		city._physics_process(DT)
		if not city._horse_mounted():
			city.figure._process(DT)


func _queue_city_attack(city: EntryCity, label: String) -> void:
	city.perform_action("attack")
	_check(city.player.is_on_floor() and city._pending_training_attack == "jab_right" and city.figure._combat_preparing == "jab_right", label + ": a grounded real actor enters preparation before the command")
	_check(city.training.model.data.village.unarmed.stamina == 100.0 and str(city.training.model.data.village.unarmed.technique).is_empty(), label + ": preparation has no domain attack or stamina charge")


func _city_cancellation_receipt(city: EntryCity, label: String) -> void:
	var combat: Dictionary = city.training.model.data.village.unarmed
	_check(city._pending_training_attack.is_empty() and city.figure._combat_preparing.is_empty() and str(combat.technique).is_empty(), label + ": no command or preparation survives cancellation")
	_check(float(combat.stamina) == 100.0 and int(combat.resolved_hits) == 0 and int(combat.practice_hits) == 0, label + ": no delayed charge, hit or practice award")
	_check(Combat.validate(city.training.model.data).is_empty(), label + ": original domain contract stays valid")
	records.append({"cancellation": label, "stamina": float(combat.stamina), "resolved_hits": int(combat.resolved_hits), "practice_hits": int(combat.practice_hits), "pending_cleared": city._pending_training_attack.is_empty()})


func _city_reset_and_mount_cancellation() -> void:
	var city := EntryCity.new()
	root.add_child(city)
	City._box_collision(city, Vector3(30.0, 0.2, 30.0), Vector3(0.0, -0.1, 0.0))
	_check(city.youth_available and city.figure.needs_combat_preparation("jab_right") and city.training.available, "City fixture loads the original youth and original training dummy")
	if not city.youth_available or not city.training.available:
		city.free()
		return
	city.teleport(Vector3(-3.0, 0.925, 2.0))
	await _city_ticks(city, 8)
	_queue_city_attack(city, "city_teleport")
	var previous_position := city.player.position
	city.teleport(Vector3.INF)
	_check(city.player.position.is_equal_approx(previous_position) and city._pending_training_attack == "jab_right", "Rejected nonfinite teleport preserves the current valid intent")
	var destination := Vector3(3.0, 0.925, 2.0)
	city.teleport(destination)
	_check(city.player.position.is_equal_approx(destination) and city._pending_training_attack.is_empty() and city.figure._combat_preparing.is_empty(), "Accepted teleport cancels intent and pose at the actual relocation boundary")
	await _city_ticks(city, 20)
	_city_cancellation_receipt(city, "city_teleport")
	var trial := City.RidingTrial.new()
	city.add_child(trial)
	var installed := trial.install(city.player, city.figure, Vector3(0.0, 0.002, 0.0), 0.0)
	_check(installed, "Mount cancellation uses the actual horse rig, saddle and collision controller")
	if not installed:
		city.free()
		return
	city.riding_trial = trial
	await physics_frame
	for entry: String in ["city_interact", "controller_early_return"]:
		var boarding_point := trial.controller._side_point(-1.0)
		boarding_point.y = 0.925
		city.teleport(boarding_point)
		await _city_ticks(city, 8)
		_queue_city_attack(city, entry)
		_check(trial.controller.interaction_label() == "Aufsteigen", entry + ": real horse is in boarding range")
		if entry == "city_interact":
			city._interact()
			_check(city._pending_training_attack.is_empty() and city.figure._combat_preparing.is_empty(), "Scene input cancels preparation before the mounted pose takes ownership")
		else:
			_check(trial.controller.request_interact(), "Direct controller input enters its existing real queue")
		await _city_ticks(city, 1)
		_check(trial.controller.is_mounted() and city._pending_training_attack.is_empty(), entry + ": the actual riding early return leaves no pending attack")
		if not trial.controller.is_mounted():
			city.free()
			return
		var rig: Skeleton3D = city.figure._motion.skeleton
		var pelvis := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Pelvis")).origin)
		var seat_error := pelvis.distance_to(trial.controller._saddle.global_position)
		_check(seat_error < 0.001 and not city.figure.is_processing() and not city.figure.is_physics_processing(), entry + ": cancellation retains the real seated pelvis and sole mounted pose owner")
		city._interact()
		await _city_ticks(city, 1)
		_check(not trial.controller.is_mounted(), entry + ": actual swept dismount succeeds")
		await _city_ticks(city, 20)
		_city_cancellation_receipt(city, entry)
		records.append({"mount_entry": entry, "seated_pelvis_error_m": seat_error, "dismounted": not trial.controller.is_mounted()})
	_check(city.camera_ticks > 0, "Real city physics completes its owner callback through the projection boundary")
	city.free()


func _run() -> void:
	_motion_entries()
	await _collision_entry()
	await _world_setup_cancellation()
	await _city_reset_and_mount_cancellation()
	var report := {"checks": checks, "failures": failures, "measurements": records, "visual_quality_approved": false, "android_device_test": false}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			var file := FileAccess.open(arg.trim_prefix("--output="), FileAccess.WRITE)
			if file == null:
				_check(false, "Cannot write the native entry receipt")
			else:
				file.store_string(JSON.stringify(report, "\t") + "\n")
	print("YOUTH_COMBAT_ENTRY_RESULT ", JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
